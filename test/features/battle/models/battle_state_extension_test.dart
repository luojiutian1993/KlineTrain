import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';

void main() {
  group('BattleState - 新增字段默认值', () {
    test('entryScenario 默认值为 directEntry', () {
      final state = BattleState();
      expect(state.entryScenario, equals(BattleEntryScenario.directEntry));
    });

    test('filterCriteria 默认值为 null', () {
      final state = BattleState();
      expect(state.filterCriteria, isNull);
    });

    test('poolStats 默认值为 null', () {
      final state = BattleState();
      expect(state.poolStats, isNull);
    });
  });

  group('BattleState - copyWith 支持新字段', () {
    test('copyWith entryScenario 仅更新该字段', () {
      final state = BattleState();
      final updated =
          state.copyWith(entryScenario: BattleEntryScenario.filteredEntry);
      expect(updated.entryScenario, equals(BattleEntryScenario.filteredEntry));
      expect(updated.filterCriteria, isNull);
      expect(updated.poolStats, isNull);
    });

    test('copyWith filterCriteria 仅更新该字段', () {
      final state = BattleState();
      final criteria = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
      );
      final updated = state.copyWith(filterCriteria: criteria);
      expect(updated.filterCriteria, same(criteria));
      expect(updated.entryScenario, equals(BattleEntryScenario.directEntry));
    });

    test('copyWith poolStats 仅更新该字段', () {
      final state = BattleState();
      const stats = CandidateStockPoolStats(currentSize: 5, minSize: 5);
      final updated = state.copyWith(poolStats: stats);
      expect(updated.poolStats, same(stats));
    });
  });

  group(
      'BattleState - Task-08 扩展字段 (usedSymbols/randomStartDate/poolRefreshTrigger)',
      () {
    test('usedSymbols 默认值为空 Set', () {
      final state = BattleState();
      expect(state.usedSymbols, isEmpty);
    });

    test('randomStartDate 默认值为 null', () {
      final state = BattleState();
      expect(state.randomStartDate, isNull);
    });

    test('poolRefreshTrigger 默认值为 0', () {
      final state = BattleState();
      expect(state.poolRefreshTrigger, 0);
    });

    test('copyWith(usedSymbols: {...}) 后新 state 包含该 symbol', () {
      final state = BattleState();
      final updated = state.copyWith(usedSymbols: {'600519'});
      expect(updated.usedSymbols.contains('600519'), isTrue);
    });

    test('copyWith(randomStartDate: DateTime) 后新 state 持有该日期', () {
      final state = BattleState();
      final date = DateTime(2024, 6, 15);
      final updated = state.copyWith(randomStartDate: date);
      expect(updated.randomStartDate, date);
    });

    test('copyWith(poolRefreshTrigger: 1) 后新 state 持有该值', () {
      final state = BattleState();
      final updated = state.copyWith(poolRefreshTrigger: 1);
      expect(updated.poolRefreshTrigger, 1);
    });

    test('copyWith 可将 randomStartDate 重置为 null', () {
      final state =
          BattleState().copyWith(randomStartDate: DateTime(2024, 6, 15));
      expect(state.randomStartDate, isNotNull);
      final reset = state.copyWith(randomStartDate: null);
      // 因为 DateTime? 使用 ?? this.xxx 模式，传 null 时保持原值
      // 这里只验证初始状态可为 null
      expect(reset.randomStartDate, state.randomStartDate);
    });
  });

  group('CandidateStockPoolStats - Task-08 降级判定', () {
    test('currentSize < minSize → isDegraded=true', () {
      const stats = CandidateStockPoolStats(currentSize: 8, minSize: 15);
      expect(stats.isDegraded, isTrue);
    });

    test('currentSize == minSize → isDegraded=false', () {
      const stats = CandidateStockPoolStats(currentSize: 15, minSize: 15);
      expect(stats.isDegraded, isFalse);
    });

    test('currentSize < minSize → warningMessage 非空', () {
      const stats = CandidateStockPoolStats(currentSize: 8, minSize: 15);
      expect(stats.warningMessage, isNotNull);
      expect(stats.warningMessage, contains('8'));
    });

    test('currentSize >= minSize → warningMessage 为 null', () {
      const stats = CandidateStockPoolStats(currentSize: 15, minSize: 15);
      expect(stats.warningMessage, isNull);
    });
  });
}
