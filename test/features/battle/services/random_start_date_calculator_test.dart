// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/services/random_start_date_calculator.dart';

void main() {
  group('RandomStartDateCalculator', () {
    late RandomStartDateCalculator calculator;

    setUp(() {
      calculator = RandomStartDateCalculator();
    });

    test('正常情况：1500 天数据返回 [T_first+33, T_last-150] 范围内的日期', () {
      final baseDate = DateTime(2024, 1, 1);
      final klineData =
          _generateKlineData('600519', days: 1500, baseDate: baseDate);

      final result = calculator.compute(klineData: klineData);

      expect(result, isNotNull);
      final tFirst = klineData.first.dateTime;
      final tLast = klineData.last.dateTime;
      final minAllowed = tFirst.add(const Duration(days: 33));
      final maxAllowed = tLast.subtract(const Duration(days: 150));

      expect(result!.isAfter(minAllowed.subtract(const Duration(seconds: 1))),
          isTrue);
      expect(
          result.isBefore(maxAllowed.add(const Duration(seconds: 1))), isTrue);
    });

    test('边界情况：数据范围正好 183 天（33+150）返回 T_first+33（唯一解）', () {
      final baseDate = DateTime(2024, 1, 1);
      final klineData =
          _generateKlineData('600519', days: 183, baseDate: baseDate);

      final result = calculator.compute(klineData: klineData);

      final tFirst = klineData.first.dateTime;
      final expected = tFirst.add(const Duration(days: 33));
      expect(result, expected);
    });

    test('异常情况：传入空 List 抛 ArgumentError', () {
      expect(
        () => calculator.compute(klineData: []),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('股票数据为空'),
        )),
      );
    });

    test('异常情况：传入 100 天数据（不足 183）抛 ArgumentError', () {
      final baseDate = DateTime(2024, 1, 1);
      final klineData =
          _generateKlineData('600519', days: 100, baseDate: baseDate);

      expect(
        () => calculator.compute(klineData: klineData),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('数据范围不足'),
        )),
      );
    });

    test('数据未按日期排序时也能正确处理（内部排序）', () {
      final baseDate = DateTime(2024, 1, 1);
      final klineData =
          _generateKlineData('600519', days: 500, baseDate: baseDate);
      // 打乱顺序
      final shuffled = List.of(klineData)..shuffle();

      final result = calculator.compute(klineData: shuffled);

      expect(result, isNotNull);
      // 排序后的 T_first
      final sorted = List.of(klineData)
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      final minAllowed = sorted.first.dateTime.add(const Duration(days: 33));
      final maxAllowed =
          sorted.last.dateTime.subtract(const Duration(days: 150));
      expect(result!.isAfter(minAllowed.subtract(const Duration(seconds: 1))),
          isTrue);
      expect(
          result.isBefore(maxAllowed.add(const Duration(seconds: 1))), isTrue);
    });

    test('100 次连续调用返回的日期在范围内均匀分布', () {
      final baseDate = DateTime(2024, 1, 1);
      final klineData =
          _generateKlineData('600519', days: 1500, baseDate: baseDate);
      final tFirst = klineData.first.dateTime;
      final minAllowed = tFirst.add(const Duration(days: 33));
      final maxAllowed =
          klineData.last.dateTime.subtract(const Duration(days: 150));
      final rangeMs = maxAllowed.difference(minAllowed).inMilliseconds;

      // 100 次结果采样
      final results = <DateTime>[];
      for (int i = 0; i < 100; i++) {
        final r = calculator.compute(klineData: klineData);
        if (r != null) results.add(r);
      }

      expect(results.length, 100);
      // 所有结果在范围内
      for (final r in results) {
        expect(
            r.isAfter(minAllowed.subtract(const Duration(seconds: 1))), isTrue);
        expect(r.isBefore(maxAllowed.add(const Duration(seconds: 1))), isTrue);
      }
      // 简单分布检查：至少有 50 个不同的日期（均匀分布特征）
      final unique =
          results.map((d) => d.toIso8601String().substring(0, 10)).toSet();
      expect(unique.length, greaterThan(50));
    });
  });
}

/// 辅助方法：生成指定天数的测试K线数据
List<KlineModel> _generateKlineData(
  String symbol, {
  required int days,
  required DateTime baseDate,
}) {
  return List.generate(days, (i) {
    final date = baseDate.add(Duration(days: i));
    return KlineModel(
      symbol: symbol,
      timestamp: date.millisecondsSinceEpoch,
      open: 100.0,
      high: 110.0,
      low: 90.0,
      close: 105.0,
      volume: 1000000.0,
      turnover: 0.0,
      turnoverRate: null,
      amount: null,
    );
  });
}
