import 'dart:math';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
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
  ///
  /// [startDayIndex]（Task-09）: 外部指定的训练起始日（DateTime）。
  /// - 传入时：内部按"年-月-日"匹配 K线数据中对应的索引作为 currentDayIndex。
  /// - 未传入或匹配不到时：降级到数据范围内最近有效索引。
  /// - 完全不传时：使用原逻辑（基于 defaultHistoryDays）。
  InitializationIndices computeInitialIndices({
    required List<KlineModel> klineData,
    required int defaultTrainingDays,
    required int defaultHistoryDays,
    // CR-004: 默认参数引用 BattleConfig.defaultVisibleKlineCount (100) 替代魔数 60
    int visibleKlineCount = BattleConfig.defaultVisibleKlineCount,
    // Task-09: 外部指定的训练起始日（用于换股后的随机起始日）
    DateTime? startDayIndex,
  }) {
    if (klineData.isEmpty) {
      return const InitializationIndices(
        currentDayIndex: 0,
        initialStartIndex: 0,
        visibleStartIndex: 0,
        trainingDays: 1,
      );
    }

    int startIdx;
    if (startDayIndex != null) {
      // Task-09: 使用外部指定的起始日
      // 1) 找到日期精确匹配的索引（按"年-月-日"比较，忽略时间部分）
      final matchedIndex = klineData.indexWhere(
        (k) {
          final dt = k.dateTime;
          return dt.year == startDayIndex.year &&
              dt.month == startDayIndex.month &&
              dt.day == startDayIndex.day;
        },
      );

      if (matchedIndex >= 0) {
        startIdx = matchedIndex;
      } else {
        // 2) 匹配不到 → 降级到数据范围内最近有效索引
        final tFirst = klineData.first.dateTime;
        final tLast = klineData.last.dateTime;
        if (startDayIndex.isBefore(tFirst)) {
          startIdx = 0;
        } else if (startDayIndex.isAfter(tLast)) {
          startIdx = klineData.length - 1;
        } else {
          // 落在范围内但日期不精确匹配（如节假日缺失），
          // 退而求其次用数据中点（保守降级）
          startIdx = klineData.length ~/ 2;
        }
      }
    } else if (klineData.length >= defaultHistoryDays) {
      startIdx = defaultHistoryDays;
    } else {
      // 数据不足时从中间开始
      startIdx = klineData.length ~/ 2;
    }

    final trainingDays = defaultTrainingDays;

    final visibleStartIndex = max(0, startIdx - visibleKlineCount + 1);

    return InitializationIndices(
      currentDayIndex: startIdx,
      initialStartIndex: startIdx,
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
