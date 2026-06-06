// 条件单 Riverpod 状态管理
//
// 统一管理当前 session 的所有条件单（活跃/已触发/失败/已过期），
// 为弹框、K线图叠加层、训练报告提供单一数据源。
//
// 关键设计：
// 1. 派生状态 levelsByOrderId：供 K线图叠加层使用（不重新解析 JSON）
// 2. createGridOrder 自动调用 GridOrderCalculator 计算档位并写入 parameters
// 3. cancelOrder 同时更新内存 state + DB status

import 'package:drift/drift.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/daos/trade_dao.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/services/grid_json_codec.dart';
import 'package:kline_trainer/features/battle/services/grid_order_calculator.dart';

/// 条件单状态
class ConditionalOrderState {
  /// 活跃（监控中）
  final List<ConditionalOrder> activeOrders;

  /// 已触发（所有档位处理完成）
  final List<ConditionalOrder> triggeredOrders;

  /// 含失败档位的条件单
  final List<ConditionalOrder> failedOrders;

  /// 已过期（训练结束 / 换股 / 取消）
  final List<ConditionalOrder> expiredOrders;

  /// 加载中
  final bool isLoading;

  /// 错误信息
  final String? error;

  const ConditionalOrderState({
    this.activeOrders = const [],
    this.triggeredOrders = const [],
    this.failedOrders = const [],
    this.expiredOrders = const [],
    this.isLoading = false,
    this.error,
  });

  /// 全部条件单
  List<ConditionalOrder> get all => [
        ...activeOrders,
        ...triggeredOrders,
        ...failedOrders,
        ...expiredOrders,
      ];

  /// 按 orderId 分组档位列表（供 K线图叠加层使用）
  Map<int, List<GridLevel>> get levelsByOrderId {
    final map = <int, List<GridLevel>>{};
    for (final order in all) {
      if (order.type != 'grid') continue;
      final raw = order.parameters;
      if (raw == null || raw.isEmpty) continue;
      try {
        map[order.id] = GridJsonCodec.decodeLevels(raw);
      } catch (_) {
        // 防御性：JSON 解析失败时跳过该订单
        continue;
      }
    }
    return map;
  }

  /// 复制并修改
  ConditionalOrderState copyWith({
    List<ConditionalOrder>? activeOrders,
    List<ConditionalOrder>? triggeredOrders,
    List<ConditionalOrder>? failedOrders,
    List<ConditionalOrder>? expiredOrders,
    bool? isLoading,
    String? error,
  }) {
    return ConditionalOrderState(
      activeOrders: activeOrders ?? this.activeOrders,
      triggeredOrders: triggeredOrders ?? this.triggeredOrders,
      failedOrders: failedOrders ?? this.failedOrders,
      expiredOrders: expiredOrders ?? this.expiredOrders,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 条件单 Notifier
///
/// 用法：ConditionalOrderNotifier(tradeDao, userId, sessionId)
class ConditionalOrderNotifier {
  final TradeDao _tradeDao;
  final int _userId;
  final int _sessionId;

  ConditionalOrderState _state = const ConditionalOrderState();

  ConditionalOrderState get state => _state;

  ConditionalOrderNotifier({
    required TradeDao tradeDao,
    required int userId,
    required int sessionId,
  })  : _tradeDao = tradeDao,
        _userId = userId,
        _sessionId = sessionId {
    // 构造时自动加载一次
    refresh();
  }

  /// 刷新：从 DB 加载该 session 所有条件单并分类
  Future<void> refresh() async {
    _setLoading(true);
    try {
      final all = await _tradeDao.getSessionOrdersByType(_sessionId, 'grid');
      final active = <ConditionalOrder>[];
      final triggered = <ConditionalOrder>[];
      final failed = <ConditionalOrder>[];
      final expired = <ConditionalOrder>[];

      for (final order in all) {
        switch (order.status) {
          case 'active':
            active.add(order);
            break;
          case 'triggered':
            triggered.add(order);
            break;
          case 'failed':
            failed.add(order);
            break;
          case 'cancelled':
          case 'expired':
            // 取消 / 过期都归到 expired（用户视角都"已结束"）
            expired.add(order);
            break;
        }
      }

      _state = _state.copyWith(
        activeOrders: active,
        triggeredOrders: triggered,
        failedOrders: failed,
        expiredOrders: expired,
        isLoading: false,
        error: null,
      );
    } catch (e) {
      _state = _state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// 创建网格条件单
  ///
  /// 流程：
  /// 1. 计算档位
  /// 2. 写入 DB（parameters 字段含完整档位 JSON）
  /// 3. refresh
  ///
  /// 内部使用构造时注入的 sessionId / userId，
  /// 来自 config 的 symbol / marketCode 覆盖（用于回传 DB）。
  /// 返回：计算后的档位列表（供 UI Toast 等使用），失败时返回 null。
  Future<List<GridLevel>?> createGridOrderWithLevels(GridOrderConfig config) async {
    return _createGridOrderImpl(config);
  }

  /// [已废弃] 旧版 API：仅返回是否成功，无 levels
  ///
  /// 推荐使用 [createGridOrderWithLevels] 以便获取档位列表。
  /// 本方法保留以兼容既有测试。
  Future<bool> createGridOrder(GridOrderConfig config) async {
    final levels = await _createGridOrderImpl(config);
    return levels != null;
  }

  /// 内部实现：创建网格条件单
  Future<List<GridLevel>?> _createGridOrderImpl(GridOrderConfig config) async {
    try {
      // 1. 计算档位
      final levels = GridOrderCalculator.calculate(config);

      // 2. 编码 JSON
      final levelsJson = GridJsonCodec.encodeLevels(levels);

      // 3. 写入 DB
      await _tradeDao.db
          .into(_tradeDao.conditionalOrders)
          .insert(
            ConditionalOrdersCompanion.insert(
              sessionId: _sessionId,
              userId: _userId,
              symbol: config.symbol,
              marketCode: config.marketCode,
              type: 'grid',
              triggerType: 'reach',
              targetPrice: Value(config.basePrice),
              upperPrice: Value(config.upperPrice),
              lowerPrice: Value(config.lowerPrice),
              gridCount: Value(levels.length),
              gridStep: Value(config.upliftValue),
              gridFilled: const Value(0),
              quantity: config.baseQuantity,
              parameters: Value(levelsJson),
              status: 'active',
              createdAt: Value(DateTime.now()),
              updatedAt: Value(DateTime.now()),
            ),
          );

      // 4. 刷新 state
      await refresh();
      return levels;
    } catch (e) {
      _state = _state.copyWith(error: e.toString());
      return null;
    }
  }

  /// 取消条件单
  Future<bool> cancelOrder(int orderId) async {
    try {
      final affected = await _tradeDao.cancelOrder(orderId);
      if (affected > 0) {
        await refresh();
        return true;
      }
      return false;
    } catch (e) {
      _state = _state.copyWith(error: e.toString());
      return false;
    }
  }

  /// 更新条件单（监控引擎用）
  ///
  /// 不触发 refresh，避免循环依赖。
  /// 调用方需自行决定是否调用 refresh。
  Future<bool> updateOrderRaw(
    int orderId,
    ConditionalOrdersCompanion companion,
  ) async {
    try {
      final affected = await _tradeDao.updateConditionalOrder(
        orderId,
        companion,
      );
      return affected > 0;
    } catch (e) {
      _state = _state.copyWith(error: e.toString());
      return false;
    }
  }

  void _setLoading(bool value) {
    _state = _state.copyWith(isLoading: value);
  }
}
