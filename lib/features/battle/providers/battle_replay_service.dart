import 'dart:math';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';

/// 清算结果
class LiquidationResult {
  final double newAccountBalance;
  final double newPositionCost;
  final double newPositionQuantity;
  final double profitLoss;
  final int currentDayIndex;
  final int currentDayTimestamp;

  const LiquidationResult({
    required this.newAccountBalance,
    required this.newPositionCost,
    required this.newPositionQuantity,
    required this.profitLoss,
    required this.currentDayIndex,
    required this.currentDayTimestamp,
  });
}

/// 复盘索引结果
class ReplayIndices {
  final int startDayIndex;
  final int initialStartIndex;
  final int visibleStartIndex;
  // CR-004-Fix: 复盘 trainingDays 应等于 BattleConfig.defaultTrainingDays (150)
  // 修复前：loadReplayMode 用 klineData.length 赋值 trainingDays，导致步长显示 283/283
  final int trainingDays;

  const ReplayIndices({
    required this.startDayIndex,
    required this.initialStartIndex,
    required this.visibleStartIndex,
    required this.trainingDays,
  });
}

/// 训练汇总结果
class TrainingSummary {
  final double totalProfitLoss;
  final int winCount;
  final int totalTrades;
  final double profitRate;

  const TrainingSummary({
    required this.totalProfitLoss,
    required this.winCount,
    required this.totalTrades,
    required this.profitRate,
  });
}

/// 复盘服务 - 负责复盘模式加载、自动清算、训练汇总计算
class BattleReplayService {
  /// 是否应进入复盘模式
  bool shouldEnterReplayMode({required int sessionId}) {
    return sessionId > 0;
  }

  /// 是否应跳过空交易记录的复盘
  bool shouldSkipReplayForEmptyTrades({
    required int tradeCount,
    required double initialBalance,
    required double finalBalance,
  }) {
    if (tradeCount > 0) return false;
    // 余额未变化时跳过
    return (initialBalance - finalBalance).abs() < 0.01;
  }

  /// 是否应自动清算
  bool shouldAutoLiquidate({
    required bool hasPosition,
    required bool isFinalized,
  }) {
    return hasPosition && isFinalized;
  }

  /// 计算清算结果
  LiquidationResult computeLiquidationResult({
    required double positionQuantity,
    required double positionCost,
    required double lastClosePrice,
    required double accountBalance,
    required int currentDayIndex,
    required int currentDayTimestamp,
  }) {
    if (positionQuantity <= 0) {
      return LiquidationResult(
        newAccountBalance: accountBalance,
        newPositionCost: 0.0,
        newPositionQuantity: 0.0,
        profitLoss: 0.0,
        currentDayIndex: currentDayIndex,
        currentDayTimestamp: currentDayTimestamp,
      );
    }

    final avgCost = positionCost / positionQuantity;
    final profitLoss = (lastClosePrice - avgCost) * positionQuantity;
    final newAccountBalance =
        accountBalance + lastClosePrice * positionQuantity;

    return LiquidationResult(
      newAccountBalance: newAccountBalance,
      newPositionCost: 0.0,
      newPositionQuantity: 0.0,
      profitLoss: profitLoss,
      currentDayIndex: currentDayIndex,
      currentDayTimestamp: currentDayTimestamp,
    );
  }

  /// 复盘模式：可见窗口左侧需要的指标预热天数
  ///
  /// 用于让 MACD/KDJ/BOLL 等指标在 visibleStartIndex 处已有效。
  /// 公式：MACD(slow=26) + signal(9) = 35 天，但 EMA 递归需要更多预热
  /// 取 50 天作为安全余量（KDJ/BOLL 也都需要 < 50 天）
  static const int replayIndicatorPreloadDays = 50;

  /// 计算复盘索引（基于 startDate 查找数据索引）
  ///
  /// 重要语义：
  /// - **复盘模式专用**：startDate 即"训练起点"，不需要预留给 300 天历史背景
  /// - visibleStartIndex 基于 trainingEndIndex 计算，确保复盘时 K 线从训练结束位置显示
  /// - 上一个版本使用 `startDayIndex` 计算 visibleStartIndex，导致 K 线从训练开始显示
  /// - CR-004-Fix-Round4: visibleStartIndex 之前预留 50 天指标预热
  ReplayIndices computeReplayIndices({
    required List<KlineModel> klineData,
    required DateTime startDate,
    required int visibleKlineCount,
    // CR-004: 默认值引用 BattleConfig.defaultHistoryDays (300) 替代魔数 100
    int defaultHistoryDays = BattleConfig.defaultHistoryDays,
    // CR-004-Fix: 默认值引用 BattleConfig.defaultTrainingDays (150)
    int defaultTrainingDays = BattleConfig.defaultTrainingDays,
  }) {
    if (klineData.isEmpty) {
      return const ReplayIndices(
        startDayIndex: 0,
        initialStartIndex: 0,
        visibleStartIndex: 0,
        trainingDays: BattleConfig.defaultTrainingDays,
      );
    }

    // 查找 startDate 对应的索引（训练起点）
    int startDayIndex = 0;
    bool found = false;
    for (int i = 0; i < klineData.length; i++) {
      final klineDate =
          DateTime.fromMillisecondsSinceEpoch(klineData[i].timestamp);
      if (klineDate.isAfter(startDate) ||
          klineDate.isAtSameMomentAs(startDate)) {
        startDayIndex = i;
        found = true;
        break;
      }
    }

    // 兜底：未找到时使用 0（数据可能在 startDate 之后才可用）
    if (!found) {
      startDayIndex = 0;
    }

    // CR-004-Fix-Round3: 不再使用 max(defaultHistoryDays, foundIdx)
    // 原因：复盘模式数据已按 session.startDate 居中加载，不需要再向后推 300 天
    // 训练起点 = foundIdx（即 session.startDate 在数据数组中的位置）
    // 同时确保 startDayIndex 不超过数据末尾（防御性）
    startDayIndex = max(0, min(startDayIndex, klineData.length - 1));

    // 计算训练结束索引
    final trainingEndIndex = startDayIndex + defaultTrainingDays - 1;

    // CR-004-Fix-Round4-问题2/3: visibleStartIndex 基于 trainingEndIndex 计算
    // 原因：复盘时 K 线应从训练结束位置显示（用户期望"复盘页面K线展示应该到训练结束的时间"）
    // 修复：visibleStartIndex = trainingEndIndex - visibleKlineCount + 1 - 50
    //   确保复盘时看到的是训练结束时的 K 线位置
    // Bug#2 修复（MACD 横线）：visibleStartIndex 之前预留 50 天指标预热
    final visibleStartIndex = max(
      0,
      trainingEndIndex - visibleKlineCount + 1 - replayIndicatorPreloadDays,
    );

    return ReplayIndices(
      startDayIndex: startDayIndex,
      initialStartIndex: startDayIndex,
      visibleStartIndex: visibleStartIndex,
      trainingDays: defaultTrainingDays,
    );
  }

  /// tradePoint 是否在训练范围内
  bool isTradePointWithinTrainingRange({
    required int tradeDayIndex,
    required int trainingStartIndex,
    required int trainingEndIndex,
  }) {
    return tradeDayIndex >= trainingStartIndex &&
        tradeDayIndex <= trainingEndIndex;
  }

  /// 计算训练汇总
  TrainingSummary computeFinalSummaryUpdate({
    required double initialBalance,
    required double finalBalance,
    required List<TradePoint> trades,
  }) {
    final totalProfitLoss = finalBalance - initialBalance;
    final profitRate =
        initialBalance > 0 ? totalProfitLoss / initialBalance : 0.0;

    // 计算盈利次数
    final buyPoints = trades.where((p) => p.isBuy).toList();
    final sellPoints = trades.where((p) => !p.isBuy).toList();
    int winCount = 0;
    int buyIndex = 0;
    for (final sell in sellPoints) {
      if (buyIndex < buyPoints.length) {
        final buy = buyPoints[buyIndex];
        if (sell.price > buy.price) {
          winCount++;
        }
        buyIndex++;
      }
    }

    return TrainingSummary(
      totalProfitLoss: totalProfitLoss,
      winCount: winCount,
      totalTrades: trades.length,
      profitRate: profitRate,
    );
  }
}
