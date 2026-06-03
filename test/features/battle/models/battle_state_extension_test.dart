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
}
