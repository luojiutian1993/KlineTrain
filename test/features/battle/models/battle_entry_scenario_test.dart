import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';

void main() {
  group('BattleEntryScenario', () {
    test('values 包含 3 个场景', () {
      expect(BattleEntryScenario.values.length, equals(3));
    });

    test('包含 directEntry / filteredEntry / newTrainingFromReplay', () {
      final names = BattleEntryScenario.values.map((e) => e.name).toSet();
      expect(names.contains('directEntry'), isTrue);
      expect(names.contains('filteredEntry'), isTrue);
      expect(names.contains('newTrainingFromReplay'), isTrue);
    });
  });

  group('BattleStockFilterCriteria', () {
    test('构造器正确存储 condition', () {
      final criteria = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
        timeRange: null,
        subMarkets: ['XSHG'],
      );
      expect(criteria.condition, equals(StockFilterCondition.upTrend));
    });

    test('构造器正确存储 timeRange 与 subMarkets', () {
      final range = StockTimeRange.recent1Year();
      final criteria = BattleStockFilterCriteria(
        condition: StockFilterCondition.random,
        timeRange: range,
        subMarkets: ['XSHG', 'XSHE'],
      );
      expect(criteria.timeRange, equals(range));
      expect(criteria.subMarkets, equals(['XSHG', 'XSHE']));
    });

    test('copyWith 仅更新 subMarkets 时,其他字段不变', () {
      final range = StockTimeRange.recent1Year();
      final original = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
        timeRange: range,
        subMarkets: ['XSHG'],
      );
      final updated = original.copyWith(subMarkets: ['XSHE']);
      expect(updated.subMarkets, equals(['XSHE']));
      expect(updated.condition, equals(StockFilterCondition.upTrend));
      expect(updated.timeRange, same(range));
    });

    test('copyWith 仅更新 condition 时,其他字段不变', () {
      final range = StockTimeRange.recent3Years();
      final original = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
        timeRange: range,
        subMarkets: ['XSHG'],
      );
      final updated =
          original.copyWith(condition: StockFilterCondition.downTrend);
      expect(updated.condition, equals(StockFilterCondition.downTrend));
      expect(updated.timeRange, same(range));
      expect(updated.subMarkets, equals(['XSHG']));
    });

    test('两实例字段全相等时 == 为 true', () {
      final range = StockTimeRange.recent1Year();
      final a = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
        timeRange: range,
        subMarkets: ['XSHG'],
      );
      final b = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
        timeRange: range,
        subMarkets: ['XSHG'],
      );
      expect(a, equals(b));
    });

    test('condition 不同时 == 为 false', () {
      final a =
          BattleStockFilterCriteria(condition: StockFilterCondition.upTrend);
      final b =
          BattleStockFilterCriteria(condition: StockFilterCondition.downTrend);
      expect(a, isNot(equals(b)));
    });
  });
}
