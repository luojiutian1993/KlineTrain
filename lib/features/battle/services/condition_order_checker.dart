// 条件单监控引擎（核心）
//
// [REQ-054] AC-CO-010/011/012/013/014/015/016/017/028
// 关键设计：
// 1. **纯函数式**：checkAll 是核心入口，不持有状态
// 2. **失败容错**：空卖/资金不足时跳过该档、记录失败、**不抛错误不卡死**
// 3. **状态机**：pending → triggered / failed，档位一旦处理即不再重复检查
// 4. **同日不重复**：档位状态更新到 DB 后，下一次 checkAll 不会重复处理
// 5. **零侵入**：触发执行复用 BattleTradingService.buy/sell，
//    返回值中已含 TradePoint；K线图渲染不修改 _drawTradePoints
//
// 流程：
// ```
// 1. 查询该 session 所有 active 网格条件单
// 2. 对每条条件单：
//    a. 解析 levels（GridJsonCodec.decodeLevels）
//    b. 遍历 levels：
//       - pending → checkLevel() → shouldTrigger?
//       - yes → checkResource() → 资源 OK?
//       - yes → executeTrade() → 成功?
//       - yes → level.markTriggered() + 加入 executions
//       - no  → level.markFailed() + 加入 failedCount
//       - no (不触发) → level 保持 pending
//    c. 持久化条件单（gridFilled + parameters + status）
// 3. 返回 GridExecutionSummary
// ```
//
// 调用方：
// - BattleProvider._checkConditionalOrders() 在 nextDay 末尾调用
// - 单元测试

// ignore_for_file: avoid_print
// 遗留调试日志：与项目约定保持一致

import 'package:drift/drift.dart' show Value;
import 'package:intl/intl.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/grid_execution_result.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/providers/battle_trading_service.dart';
import 'package:kline_trainer/features/battle/services/grid_json_codec.dart';
import 'package:kline_trainer/shared/constants/app_strings.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

/// 网格交易手续费倍数（含买入手续费）
/// 1.0003 与现有 manual 买卖 1.0003 保持一致
const double _kGridFeeRate = 1.0003;

/// 条件单检查结果（单档）
enum _LevelCheckResult {
  /// 价格未触达档位
  notTriggered,

  /// 已触达，可执行
  shouldTrigger,

  /// 已触达但回落/反弹未达成，继续等待
  shouldWait,
}

/// 资源检查结果
class _ResourceCheck {
  final bool ok;
  final String? failureReason;

  const _ResourceCheck.ok()
      : ok = true,
        failureReason = null;

  const _ResourceCheck.fail(this.failureReason) : ok = false;
}

/// 条件单监控引擎
class ConditionOrderChecker {
  final BattleTradingService _tradingService;
  final AppDatabase _db;
  final int _userId;

  ConditionOrderChecker({
    required BattleTradingService tradingService,
    required AppDatabase db,
    required int userId,
  })  : _tradingService = tradingService,
        _db = db,
        _userId = userId;

  /// 监控执行入口
  ///
  /// [stateGetter] 当前 BattleState getter
  /// [stateSetter] 状态更新回调，将计算后的新 state 写入 BattleProvider
  /// [newKline] 当日 K线数据
  /// [currentDayIndex] 当日索引
  ///
  /// 返回值供上层显示 Toast、刷新列表。
  Future<GridExecutionSummary> checkAll({
    required BattleState Function() stateGetter,
    required void Function(BattleState) stateSetter,
    required KlineData newKline,
    required int currentDayIndex,
  }) async {
    final state = stateGetter();
    if (state.isReplayMode) return GridExecutionSummary.empty;
    if (state.isFinalized) return GridExecutionSummary.empty;
    if (newKline.high <= 0 || newKline.low <= 0) {
      return GridExecutionSummary.empty;
    }

    final orders = await _db.tradeDao.getUserOrders(
      _userId,
      status: 'active',
    );

    // 过滤当前 session + type='grid' 的条件单
    final activeGridOrders = orders
        .where((o) => o.sessionId == state.currentSessionId && o.type == 'grid')
        .toList();

    if (activeGridOrders.isEmpty) return GridExecutionSummary.empty;

    var summary = GridExecutionSummary.empty;

    for (final order in activeGridOrders) {
      try {
        final orderSummary = await _checkSingleOrder(
          order: order,
          stateGetter: stateGetter,
          stateSetter: stateSetter,
          newKline: newKline,
          currentDayIndex: currentDayIndex,
        );
        summary = summary.merge(orderSummary);
      } catch (e) {
        // 防御性：单条条件单异常不影响其他条件单
        logService.debug('🔴 [ConditionOrderChecker] 条件单 ${order.id} 异常: $e');
        continue;
      }
    }

    return summary;
  }

  /// 处理单条条件单的所有档位
  ///
  /// [stateGetter] 获取当前 BattleState（每次调用都返回最新值）
  /// [stateSetter] 将更新后的 state 写入 BattleProvider
  Future<GridExecutionSummary> _checkSingleOrder({
    required ConditionalOrder order,
    required BattleState Function() stateGetter,
    required void Function(BattleState) stateSetter,
    required KlineData newKline,
    required int currentDayIndex,
  }) async {
    final levelsJson = order.parameters;
    if (levelsJson == null || levelsJson.isEmpty) {
      return GridExecutionSummary.empty;
    }

    List<GridLevel> levels;
    try {
      levels = GridJsonCodec.decodeLevels(levelsJson);
    } catch (e) {
      logService.debug(
          '🔴 [ConditionOrderChecker] parameters JSON 解析失败 orderId=${order.id}');
      return GridExecutionSummary.empty;
    }

    if (levels.isEmpty) return GridExecutionSummary.empty;

    final updatedLevels = <GridLevel>[];
    final executions = <TradeExecution>[];
    int successCount = 0;
    int failedCount = 0;

    for (final level in levels) {
      // 已处理的档位直接保留
      if (level.state != GridLevelState.pending) {
        updatedLevels.add(level);
        continue;
      }

      // 每次检查都用最新 state（支持多档顺序累积）
      final currentState = stateGetter();
      final checkResult = _checkLevel(
        level: level,
        kline: newKline,
        state: currentState,
      );

      if (checkResult == _LevelCheckResult.notTriggered ||
          checkResult == _LevelCheckResult.shouldWait) {
        updatedLevels.add(level);
        continue;
      }

      // 触达 → 资源检查
      final resource = _checkResource(level: level, state: currentState);
      if (!resource.ok) {
        updatedLevels.add(level.markFailed(
          reason: resource.failureReason!,
          atDayIndex: currentDayIndex,
        ));
        failedCount++;
        continue;
      }

      // 执行交易（state 在 _executeTrade 内部已通过 stateSetter 更新）
      final execution = _executeTrade(
        level: level,
        state: currentState,
        stateGetter: stateGetter,
        stateSetter: stateSetter,
        orderId: order.id,
        currentDayIndex: currentDayIndex,
      );

      if (execution == null || execution.tradePoint == null) {
        updatedLevels.add(level.markFailed(
          reason: GridFailureReason.cancelled,
          atDayIndex: currentDayIndex,
        ));
        failedCount++;
        continue;
      }

      updatedLevels.add(level.markTriggered());
      executions.add(execution);
      successCount++;
    }

    // 持久化条件单
    final newGridFilled =
        updatedLevels.where((l) => l.state == GridLevelState.triggered).length;
    final allProcessed =
        updatedLevels.every((l) => l.state != GridLevelState.pending);
    final newStatus = allProcessed ? 'triggered' : 'active';

    await _db.tradeDao.updateConditionalOrder(
      order.id,
      ConditionalOrdersCompanion(
        gridFilled: Value(newGridFilled),
        parameters: Value(GridJsonCodec.encodeLevels(updatedLevels)),
        status: Value(newStatus),
        updatedAt: Value(DateTime.now()),
      ),
    );

    // 写入 trades 表（triggerSource='grid'）
    final currentState = stateGetter();
    for (final exec in executions) {
      try {
        await _db.tradeDao.attachedDatabase.into(_db.tradeDao.trades).insert(
              TradesCompanion.insert(
                sessionId: order.sessionId,
                userId: _userId,
                symbol: currentState.currentSymbol,
                marketCode: currentState.currentMarketCode,
                type: exec.side == GridTradeSide.buy
                    ? AppStrings.tradeBuy
                    : AppStrings.tradeSell,
                orderType: const Value('limit'),
                price: exec.price,
                quantity: exec.quantity,
                amount: exec.price * exec.quantity,
                tradeDate: DateFormat('yyyy-MM-dd').format(newKline.date),
                triggerSource: const Value('grid'),
                createdAt: Value(DateTime.now()),
              ),
            );
      } catch (e) {
        logService.debug('🔴 [ConditionOrderChecker] 写入 trades 失败: $e');
        // 继续：不影响其他档位
      }
    }

    return GridExecutionSummary(
      successCount: successCount,
      failedCount: failedCount,
      executions: executions,
    );
  }

  /// 单档检查
  ///
  /// - 上涨卖出：当日 high ≥ 档位价 → 触达
  ///   - 回落卖出开启：检查 (high - close) / high ≥ pullbackValue
  /// - 下跌买入：当日 low ≤ 档位价 → 触达
  ///   - 反弹买入开启：检查 (close - low) / low ≥ bounceValue
  _LevelCheckResult _checkLevel({
    required GridLevel level,
    required KlineData kline,
    required BattleState state,
  }) {
    // 回落/反弹参数占位（详见 _isPullbackEnabled 注释）
    final pullbackEnabled = _isPullbackEnabled(level, state);
    final bounceEnabled = _isBounceEnabled(level, state);
    final pullbackValue = _getPullbackValue(level, state);
    final bounceValue = _getBounceValue(level, state);

    if (level.side == GridSide.sell) {
      if (kline.high >= level.price) {
        if (pullbackEnabled) {
          final pullback =
              kline.high > 0 ? (kline.high - kline.close) / kline.high : 0.0;
          if (pullback < pullbackValue) {
            return _LevelCheckResult.shouldWait;
          }
        }
        return _LevelCheckResult.shouldTrigger;
      }
      return _LevelCheckResult.notTriggered;
    }

    // buy
    if (kline.low <= level.price) {
      if (bounceEnabled) {
        final bounce =
            kline.low > 0 ? (kline.close - kline.low) / kline.low : 0.0;
        if (bounce < bounceValue) {
          return _LevelCheckResult.shouldWait;
        }
      }
      return _LevelCheckResult.shouldTrigger;
    }
    return _LevelCheckResult.notTriggered;
  }

  /// 资源校验
  ///
  /// 卖出：持仓 ≥ 委托股数
  /// 买入：余额 ≥ 档位价 × 数量 × 1.0003（含手续费）
  _ResourceCheck _checkResource({
    required GridLevel level,
    required BattleState state,
  }) {
    if (level.side == GridSide.sell) {
      if (state.positionQuantity < level.quantity) {
        return const _ResourceCheck.fail(GridFailureReason.emptyPosition);
      }
      return const _ResourceCheck.ok();
    }

    // 买入：资金校验
    final cost = level.price * level.quantity * _kGridFeeRate;
    if (state.accountBalance < cost) {
      return const _ResourceCheck.fail(GridFailureReason.insufficientFunds);
    }
    return const _ResourceCheck.ok();
  }

  /// 执行交易
  ///
  /// 复用 BattleTradingService.buy/sell，参数从 level 提取。
  /// 成功后通过 [stateSetter] 将新 state 写入 BattleProvider。
  /// 返回 TradeExecution（含新 TradePoint 和资产变更）。
  TradeExecution? _executeTrade({
    required GridLevel level,
    required BattleState state,
    required BattleState Function() stateGetter,
    required void Function(BattleState) stateSetter,
    required int orderId,
    required int currentDayIndex,
  }) {
    try {
      if (level.side == GridSide.buy) {
        final result = _tradingService.buy(
          state,
          level.price,
          level.quantity.toDouble(),
        );
        if (!result.$1 || result.$6 == null) {
          logService.debug('🔴 [ConditionOrderChecker] buy 执行失败: ${result.$1}');
          return null;
        }
        // 构建新 state 并写入 BattleProvider
        final newState = state.copyWith(
          accountBalance: result.$2,
          positionQuantity: result.$3,
          positionCost: result.$4,
          positionLots: result.$5,
          tradePoints: [...state.tradePoints, result.$6!],
        );
        stateSetter(newState);

        logService.debug(
            '🔵 [ConditionOrderChecker] 买入成交: 价=${level.price} × ${level.quantity}股, '
            '新余额=${result.$2.toStringAsFixed(2)}, '
            '新持仓=${result.$3.toStringAsFixed(2)}股, '
            '新成本=${result.$4.toStringAsFixed(2)}');
        return TradeExecution(
          orderId: orderId,
          levelIndex: level.index,
          side: GridTradeSide.buy,
          price: level.price,
          quantity: level.quantity,
          atDayIndex: currentDayIndex,
          tradePoint: result.$6,
          newBalance: result.$2,
          newPositionQuantity: result.$3,
          newPositionCost: result.$4,
          newPositionLots: result.$5,
          profit: 0.0,
        );
      } else {
        final result = _tradingService.sell(
          state,
          level.price,
          level.quantity.toDouble(),
        );
        if (!result.$1 || result.$7 == null) {
          logService
              .debug('🔴 [ConditionOrderChecker] sell 执行失败: ${result.$1}');
          return null;
        }
        // 构建新 state 并写入 BattleProvider
        final newState = state.copyWith(
          accountBalance: result.$2,
          positionQuantity: result.$3,
          positionCost: result.$4,
          positionLots: result.$5,
          tradePoints: [...state.tradePoints, result.$7!],
          // [FIX] 卖出时累计利润到 totalProfitLoss（与手动卖出保持一致）
          totalProfitLoss: state.totalProfitLoss + result.$6,
        );
        stateSetter(newState);

        logService.debug(
            '🔵 [ConditionOrderChecker] 卖出成交: 价=${level.price} × ${level.quantity}股, '
            '利润=${result.$6.toStringAsFixed(2)}, '
            '新余额=${result.$2.toStringAsFixed(2)}, '
            '新持仓=${result.$3.toStringAsFixed(2)}股, '
            '累计盈亏=${newState.totalProfitLoss.toStringAsFixed(2)}');
        return TradeExecution(
          orderId: orderId,
          levelIndex: level.index,
          side: GridTradeSide.sell,
          price: level.price,
          quantity: level.quantity,
          atDayIndex: currentDayIndex,
          tradePoint: result.$7,
          newBalance: result.$2,
          newPositionQuantity: result.$3,
          newPositionCost: result.$4,
          newPositionLots: result.$5,
          profit: result.$6,
        );
      }
    } catch (e) {
      logService.debug('🔴 [ConditionOrderChecker] _executeTrade 异常: $e');
      return null;
    }
  }

  // ────── 回落/反弹参数读取（占位实现） ──────
  // 回落/反弹参数实际存储在 conditional_orders.parameters JSON 中，
  // 但为了解耦和性能，本监控引擎通过 state 中预留字段读取。
  // 当前 BattleState 没有这些字段，监控引擎在"未设置"时视为关闭。
  // 后续可在 BattleState 中扩展或在此处解析 parameters JSON。

  bool _isPullbackEnabled(GridLevel level, BattleState state) {
    // 占位：暂无 state 字段，默认 false
    return false;
  }

  bool _isBounceEnabled(GridLevel level, BattleState state) {
    return false;
  }

  double _getPullbackValue(GridLevel level, BattleState state) {
    return 0.01;
  }

  double _getBounceValue(GridLevel level, BattleState state) {
    return 0.01;
  }
}
