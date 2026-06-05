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

  /// 计算复盘索引（基于 startDate 查找数据索引）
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

    int startDayIndex = defaultHistoryDays;
    for (int i = 0; i < klineData.length; i++) {
      final klineDate =
          DateTime.fromMillisecondsSinceEpoch(klineData[i].timestamp);
      if (klineDate.isAfter(startDate) ||
          klineDate.isAtSameMomentAs(startDate)) {
        startDayIndex = i;
        break;
      }
    }
    // CR-004: 留出 defaultHistoryDays (300) 天的历史数据
    startDayIndex = max(defaultHistoryDays, startDayIndex);
    startDayIndex = min(startDayIndex, klineData.length - 1);

    final visibleStartIndex = max(0, startDayIndex - visibleKlineCount + 1);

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
