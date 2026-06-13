import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/services/period_aggregator.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';

void main() {
  group('PeriodAggregator', () {
    final List<KlineModel> dailyData = [
      KlineModel(
        symbol: 'SH600000',
        timestamp: DateTime(2024, 1, 2).millisecondsSinceEpoch,
        open: 10.0,
        high: 10.5,
        low: 9.8,
        close: 10.2,
        volume: 1000,
        turnover: 10200,
      ),
      KlineModel(
        symbol: 'SH600000',
        timestamp: DateTime(2024, 1, 3).millisecondsSinceEpoch,
        open: 10.2,
        high: 10.8,
        low: 10.0,
        close: 10.5,
        volume: 1200,
        turnover: 12600,
      ),
      KlineModel(
        symbol: 'SH600000',
        timestamp: DateTime(2024, 1, 4).millisecondsSinceEpoch,
        open: 10.5,
        high: 11.0,
        low: 10.3,
        close: 10.8,
        volume: 1500,
        turnover: 16200,
      ),
      KlineModel(
        symbol: 'SH600000',
        timestamp: DateTime(2024, 1, 5).millisecondsSinceEpoch,
        open: 10.8,
        high: 11.2,
        low: 10.6,
        close: 11.0,
        volume: 1800,
        turnover: 19800,
      ),
      KlineModel(
        symbol: 'SH600000',
        timestamp: DateTime(2024, 1, 8).millisecondsSinceEpoch,
        open: 11.0,
        high: 11.5,
        low: 10.9,
        close: 11.3,
        volume: 2000,
        turnover: 22600,
      ),
    ];

    test('aggregateDay should return original data', () {
      final result = PeriodAggregator.aggregate(dailyData, KlineTimeframe.day);
      expect(result, same(dailyData));
    });

    test('aggregateWeek should correctly aggregate 5 days into 2 weeks', () {
      final result = PeriodAggregator.aggregate(dailyData, KlineTimeframe.week);
      
      expect(result.length, 2);
      
      expect(result[0].open, 10.0);
      expect(result[0].high, 11.2);
      expect(result[0].low, 9.8);
      expect(result[0].close, 11.0);
      expect(result[0].volume, 1000 + 1200 + 1500 + 1800);
      
      expect(result[1].open, 11.0);
      expect(result[1].high, 11.5);
      expect(result[1].low, 10.9);
      expect(result[1].close, 11.3);
      expect(result[1].volume, 2000);
    });

    test('aggregateMonth should correctly aggregate data within same month', () {
      final result = PeriodAggregator.aggregate(dailyData, KlineTimeframe.month);
      
      expect(result.length, 1);
      expect(result[0].open, 10.0);
      expect(result[0].high, 11.5);
      expect(result[0].low, 9.8);
      expect(result[0].close, 11.3);
    });

    test('aggregateQuarter should correctly aggregate Q1 data', () {
      final result = PeriodAggregator.aggregate(dailyData, KlineTimeframe.quarter);
      
      expect(result.length, 1);
      expect(result[0].open, 10.0);
      expect(result[0].high, 11.5);
      expect(result[0].close, 11.3);
    });

    test('aggregateYear should correctly aggregate yearly data', () {
      final result = PeriodAggregator.aggregate(dailyData, KlineTimeframe.year);
      
      expect(result.length, 1);
      expect(result[0].open, 10.0);
      expect(result[0].high, 11.5);
      expect(result[0].close, 11.3);
    });

    test('single day week should handle edge case', () {
      final singleDay = [dailyData[4]];
      final result = PeriodAggregator.aggregate(singleDay, KlineTimeframe.week);
      
      expect(result.length, 1);
      expect(result[0].open, 11.0);
      expect(result[0].high, 11.5);
      expect(result[0].low, 10.9);
      expect(result[0].close, 11.3);
    });

    test('empty input should return empty', () {
      final result = PeriodAggregator.aggregate([], KlineTimeframe.week);
      expect(result, isEmpty);
    });

    test('should handle cross-year data', () {
      final crossYearData = [
        KlineModel(
          symbol: 'SH600000',
          timestamp: DateTime(2024, 12, 30).millisecondsSinceEpoch,
          open: 20.0,
          high: 20.5,
          low: 19.8,
          close: 20.2,
          volume: 1000,
          turnover: 20200,
        ),
        KlineModel(
          symbol: 'SH600000',
          timestamp: DateTime(2025, 1, 2).millisecondsSinceEpoch,
          open: 20.2,
          high: 20.8,
          low: 20.0,
          close: 20.5,
          volume: 1200,
          turnover: 24600,
        ),
      ];
      
      final yearlyResult = PeriodAggregator.aggregate(crossYearData, KlineTimeframe.year);
      expect(yearlyResult.length, 2);
      expect(yearlyResult[0].close, 20.2);
      expect(yearlyResult[1].close, 20.5);
    });
  });
}