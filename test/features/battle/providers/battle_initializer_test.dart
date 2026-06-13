import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/providers/battle_initializer.dart';

void main() {
  group('BattleInitializer - computeInitialIndices', () {
    final initializer = BattleInitializer();

    test('正常情况：根据 klineData 长度计算训练天数', () {
      final klineData = List<KlineModel>.generate(
        500,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: DateTime(2020, 1, 1)
              .add(Duration(days: i))
              .millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.5,
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );
      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 300, // CR-004: 100→300
      );
      // startDayIndex = 300, visibleStartIndex = max(0, 300 - 100 + 1) = 201
      // (CR-004: 默认 visibleKlineCount = BattleConfig.defaultVisibleKlineCount = 100)
      expect(result.currentDayIndex, equals(300));
      expect(result.initialStartIndex, equals(300));
      expect(result.visibleStartIndex, equals(201)); // 300 - 100 + 1
      expect(result.trainingDays, equals(150));
    });

    test('边界情况：klineData 长度不足 defaultHistoryDays', () {
      final klineData = List<KlineModel>.generate(
        50,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: DateTime(2020, 1, 1)
              .add(Duration(days: i))
              .millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.5,
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );
      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 300, // CR-004: 100→300
      );
      // 数据不足时 startDayIndex = length ~/ 2 = 25
      expect(result.currentDayIndex, equals(25));
      expect(result.initialStartIndex, equals(25));
      // 实现：trainingDays 直接等于 defaultTrainingDays (150)
      // 注：数据不足场景下"可用训练天数"会受限于数据长度，
      //     但 computeInitialIndices 仍返回配置的默认训练天数。
      expect(result.trainingDays, equals(150));
    });

    test('边界情况：klineData 为空', () {
      final result = initializer.computeInitialIndices(
        klineData: const [],
        defaultTrainingDays: 150,
        defaultHistoryDays: 300, // CR-004: 100→300
      );
      expect(result.currentDayIndex, equals(0));
      expect(result.initialStartIndex, equals(0));
      expect(result.visibleStartIndex, equals(0));
      expect(result.trainingDays, equals(1));
    });

    test('边界情况：visibleStartIndex 不应小于 0', () {
      final klineData = List<KlineModel>.generate(
        500,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: DateTime(2020, 1, 1)
              .add(Duration(days: i))
              .millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.5,
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );
      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 30, // 历史数据较短（保留作为边界测试）
        visibleKlineCount: 60,
      );
      // startDayIndex = 30, visibleStartIndex = max(0, 30 - 60 + 1) = 0
      expect(result.visibleStartIndex, equals(0));
    });
  });

  group('BattleInitializer - Task-09 startDayIndex 参数', () {
    final initializer = BattleInitializer();
    final baseDate = DateTime(2024, 1, 1);

    List<KlineModel> _generateKlineData(int count, DateTime base) {
      return List<KlineModel>.generate(
        count,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: base.add(Duration(days: i)).millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.5,
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );
    }

    test('传入 startDayIndex=2024-06-15 → currentDayIndex 找到该日期对应索引', () {
      final klineData = _generateKlineData(500, baseDate);
      // 2024-06-15 = baseDate + 166 天
      final targetDate = baseDate.add(const Duration(days: 166));

      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 300,
        startDayIndex: targetDate,
      );

      // 找到与 targetDate 最近的 K线索引
      final expectedIndex = klineData.indexWhere(
        (k) =>
            DateTime.fromMillisecondsSinceEpoch(k.timestamp).year == 2024 &&
            DateTime.fromMillisecondsSinceEpoch(k.timestamp).month == 6 &&
            DateTime.fromMillisecondsSinceEpoch(k.timestamp).day == 15,
      );
      expect(result.currentDayIndex, expectedIndex);
      expect(result.initialStartIndex, expectedIndex);
    });

    test('不传 startDayIndex → 使用原逻辑（基于 klineData 长度）', () {
      final klineData = _generateKlineData(500, baseDate);

      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 300,
        // startDayIndex 未传 → 走原逻辑
      );

      // 原逻辑：startDayIndex = 300
      expect(result.currentDayIndex, 300);
    });

    test('传入超出数据范围的 startDayIndex → 降级到最近有效日期', () {
      final klineData = _generateKlineData(500, baseDate);
      final farFuture = DateTime(2030, 1, 1); // 数据范围 2024-01-01 ~ 2025-05-14

      final result = initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: 150,
        defaultHistoryDays: 300,
        startDayIndex: farFuture,
      );

      // 降级到数据最后索引或默认逻辑
      // 这里期望：result.currentDayIndex 仍在有效范围内
      expect(result.currentDayIndex, lessThan(klineData.length));
      expect(result.currentDayIndex, greaterThanOrEqualTo(0));
    });
  });

  group('BattleInitializer - shouldSwitchFromFilteredPool', () {
    final initializer = BattleInitializer();

    test('场景2 走 filtered 池', () {
      expect(
        initializer.shouldSwitchFromFilteredPool(
          scenario: BattleEntryScenario.filteredEntry,
        ),
        isTrue,
      );
    });

    test('场景1/3 走 random 池', () {
      expect(
        initializer.shouldSwitchFromFilteredPool(
          scenario: BattleEntryScenario.directEntry,
        ),
        isFalse,
      );
      expect(
        initializer.shouldSwitchFromFilteredPool(
          scenario: BattleEntryScenario.newTrainingFromReplay,
        ),
        isFalse,
      );
    });
  });

  group('BattleInitializer - shouldRefilterByCriteria', () {
    final initializer = BattleInitializer();

    test('filtered 池耗尽 + 有 criteria 时触发', () {
      expect(
        initializer.shouldRefilterByCriteria(
          scenario: BattleEntryScenario.filteredEntry,
        ),
        isTrue,
      );
    });

    test('场景1/3 不触发', () {
      expect(
        initializer.shouldRefilterByCriteria(
          scenario: BattleEntryScenario.directEntry,
        ),
        isFalse,
      );
    });
  });

  group('BattleInitializer - isMaxRetryDepthReached', () {
    final initializer = BattleInitializer();

    test('达到最大重试次数 3', () {
      expect(initializer.isMaxRetryDepthReached(3), isTrue);
    });

    test('超过最大重试次数', () {
      expect(initializer.isMaxRetryDepthReached(4), isTrue);
    });

    test('未达到最大重试次数', () {
      expect(initializer.isMaxRetryDepthReached(0), isFalse);
      expect(initializer.isMaxRetryDepthReached(1), isFalse);
      expect(initializer.isMaxRetryDepthReached(2), isFalse);
    });
  });

  group('BattleInitializer - shouldSwitchStock', () {
    final initializer = BattleInitializer();

    test('正在加载时不应换股', () {
      expect(initializer.shouldSwitchStock(isLoading: true), isFalse);
    });

    test('未加载时允许换股', () {
      expect(initializer.shouldSwitchStock(isLoading: false), isTrue);
    });
  });

  group('BattleInitializer - computeRetrainModeUpdate', () {
    final initializer = BattleInitializer();

    test('retrain 模式：清空 replay 标识', () {
      final update = initializer.computeRetrainModeUpdate();
      expect(update.isReplayMode, isFalse);
    });
  });

  group('BattleInitializer - computeNewTrainingReset', () {
    final initializer = BattleInitializer();

    test('重置交易状态：清空持仓和盈亏', () {
      final update = initializer.computeNewTrainingReset(
        scenario: BattleEntryScenario.newTrainingFromReplay,
        initialBalance: 100000.0,
      );
      expect(update.entryScenario,
          equals(BattleEntryScenario.newTrainingFromReplay));
      expect(update.shouldClearFilterCriteria, isTrue);
      expect(update.isReplayMode, isFalse);
      expect(update.tradePoints, isEmpty);
      expect(update.positionQuantity, equals(0.0));
      expect(update.positionCost, equals(0.0));
      expect(update.totalProfitLoss, equals(0.0));
      expect(update.accountBalance, equals(100000.0));
      expect(update.isFinalized, isFalse);
    });
  });
}
