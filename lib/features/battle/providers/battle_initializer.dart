import 'dart:math';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';

/// 初始化参数结果
class InitializationIndices {
  final int currentDayIndex;
  final int initialStartIndex;
  final int visibleStartIndex;
  final int trainingDays;

  const InitializationIndices({
    required this.currentDayIndex,
    required this.initialStartIndex,
    required this.visibleStartIndex,
    required this.trainingDays,
  });
}

/// 新训练重置状态
class NewTrainingResetUpdate {
  final BattleEntryScenario entryScenario;

  /// 清空选股条件时的占位符，调用方应忽略此字段并自行处理 filterCriteria
  final Object? _filterCriteriaClearMarker;
  final bool isReplayMode;
  final List<Object?> tradePoints;
  final double positionQuantity;
  final double positionCost;
  final double totalProfitLoss;
  final double accountBalance;
  final bool isFinalized;

  const NewTrainingResetUpdate({
    required this.entryScenario,
    required Object? filterCriteriaClearMarker,
    required this.isReplayMode,
    required this.tradePoints,
    required this.positionQuantity,
    required this.positionCost,
    required this.totalProfitLoss,
    required this.accountBalance,
    required this.isFinalized,
  }) : _filterCriteriaClearMarker = filterCriteriaClearMarker;

  /// 标记是否应清空 filterCriteria
  bool get shouldClearFilterCriteria => _filterCriteriaClearMarker == null;
}

/// Retrain 模式更新
class RetrainModeUpdate {
  final bool isReplayMode;
  const RetrainModeUpdate({required this.isReplayMode});
}

/// 初始化服务 - 负责场景初始化、换股、训练模式切换
class BattleInitializer {
  /// 默认换股最大重试深度
  static const int maxRetryDepth = 3;

  /// 计算初始训练索引
  ///
  /// 根据 klineData 长度和默认参数计算:
  /// - currentDayIndex: 训练起始日索引
  /// - initialStartIndex: 初始起始索引
  /// - visibleStartIndex: 可见窗口起始索引
  /// - trainingDays: 训练天数
  /// - [randomStartDay] 可选参数，用于指定起始日索引（换股场景）
  InitializationIndices computeInitialIndices({
    required List<KlineModel> klineData,
    required int defaultTrainingDays,
    required int defaultHistoryDays,
    int visibleKlineCount = 60,
    int? randomStartDay,
  }) {
    if (klineData.isEmpty) {
      return const InitializationIndices(
        currentDayIndex: 0,
        initialStartIndex: 0,
        visibleStartIndex: 0,
        trainingDays: 1,
      );
    }

    int startDayIndex;
    if (randomStartDay != null) {
      // 优先使用指定的起始日索引
      startDayIndex = randomStartDay.clamp(0, klineData.length - 1);
    } else if (klineData.length >= defaultHistoryDays) {
      startDayIndex = defaultHistoryDays;
    } else {
      // 数据不足时从中间开始
      startDayIndex = klineData.length ~/ 2;
    }

    final trainingDays = defaultTrainingDays;

    final visibleStartIndex = max(0, startDayIndex - visibleKlineCount + 1);

    return InitializationIndices(
      currentDayIndex: startDayIndex,
      initialStartIndex: startDayIndex,
      visibleStartIndex: visibleStartIndex,
      trainingDays: trainingDays,
    );
  }

  /// 是否从 filtered 池换股
  bool shouldSwitchFromFilteredPool({
    required BattleEntryScenario scenario,
  }) {
    return scenario == BattleEntryScenario.filteredEntry;
  }

  /// 是否应重新筛选（场景2 候选池耗尽时）
  bool shouldRefilterByCriteria({
    required BattleEntryScenario scenario,
  }) {
    return scenario == BattleEntryScenario.filteredEntry;
  }

  /// 是否达到最大重试次数
  bool isMaxRetryDepthReached(int retryDepth) {
    return retryDepth >= maxRetryDepth;
  }

  /// 是否可以换股（不在加载中）
  bool shouldSwitchStock({required bool isLoading}) {
    return !isLoading;
  }

  /// 计算 retrain 模式的状态更新（清空 replay 标识）
  RetrainModeUpdate computeRetrainModeUpdate() {
    return const RetrainModeUpdate(isReplayMode: false);
  }

  /// 计算新训练的重置状态
  ///
  /// 返回需要重置的字段，不直接绑定到具体类型（filterCriteria 留给 provider 处理）
  NewTrainingResetUpdate computeNewTrainingReset({
    required BattleEntryScenario scenario,
    required double initialBalance,
  }) {
    return NewTrainingResetUpdate(
      entryScenario: scenario,
      filterCriteriaClearMarker: null, // null 表示清空
      isReplayMode: false,
      tradePoints: const [],
      positionQuantity: 0.0,
      positionCost: 0.0,
      totalProfitLoss: 0.0,
      accountBalance: initialBalance,
      isFinalized: false,
    );
  }
}
