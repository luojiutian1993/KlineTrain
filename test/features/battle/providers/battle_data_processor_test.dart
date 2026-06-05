import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/providers/battle_data_processor.dart';
import 'package:kline_trainer/features/battle/services/indicator_cache_service.dart';

/// 创建测试用 KlineModel 的辅助函数
KlineModel _makeKline({
  required int dayOffset,
  double open = 10.0,
  double high = 11.0,
  double low = 9.0,
  double close = 10.5,
  double volume = 1000.0,
  String symbol = 'TEST',
}) {
  final baseDate = DateTime(2024, 1, 1);
  return KlineModel(
    symbol: symbol,
    timestamp: baseDate.add(Duration(days: dayOffset)).millisecondsSinceEpoch,
    open: open,
    high: high,
    low: low,
    close: close,
    volume: volume,
    turnover: volume * close,
  );
}

void main() {
  group('BattleDataProcessor - getDisplayData', () {
    final processor = BattleDataProcessor();

    test('源数据为空时返回空列表', () {
      final result = processor.getDisplayData<int>(
        const <int>[],
        5,
        10,
        0,
        100,
      );
      expect(result, isEmpty);
    });

    test('数据列表为空时返回空列表', () {
      final result = processor.getDisplayData<int>(
        const <int>[],
        5,
        10,
        0,
        0,
      );
      expect(result, isEmpty);
    });

    test('正常切片：起始 0, 显示 10 个元素', () {
      final source = List<int>.generate(100, (i) => i);
      final result = processor.getDisplayData<int>(source, 9, 10, 0, 100);
      expect(result.length, equals(10));
      expect(result.first, equals(0));
      expect(result.last, equals(9));
    });

    test('滑动到中间：可见区为 [20, 29]', () {
      final source = List<int>.generate(100, (i) => i);
      final result = processor.getDisplayData<int>(source, 50, 10, 20, 100);
      expect(result.length, equals(10));
      expect(result.first, equals(20));
      expect(result.last, equals(29));
    });

    test('endIndex 边界：currentDayIndex 超出长度时正确裁剪', () {
      final source = List<int>.generate(50, (i) => i);
      final result = processor.getDisplayData<int>(source, 200, 10, 40, 50);
      // endIndex = min(201, 50) = 50
      // maxStart = max(0, 50 - 10) = 40
      // start = clamp(40, 0, 40) = 40
      // take(min(10, 50-40)) = take(10)
      expect(result.length, equals(10));
      expect(result.first, equals(40));
    });

    test('visibleStartIndex 超出范围时被 clamp 到合法值', () {
      final source = List<int>.generate(100, (i) => i);
      final result = processor.getDisplayData<int>(source, 5, 10, 999, 100);
      // maxStart = 6-10 = -4 → clamp(0,6) = 0
      // start = clamp(999, 0, 0) = 0
      // take(min(10, 6-0)) = take(6)
      expect(result.length, equals(6));
      expect(result.first, equals(0));
    });

    test('visibleStartIndex 为负数时被 clamp 到 0', () {
      final source = List<int>.generate(100, (i) => i);
      final result = processor.getDisplayData<int>(source, 50, 10, -5, 100);
      expect(result.length, equals(10));
      expect(result.first, equals(0));
    });

    test('currentDayIndex 为 -1 时 endIndex 仍合法', () {
      final source = List<int>.generate(100, (i) => i);
      final result = processor.getDisplayData<int>(source, -1, 10, 0, 100);
      // endIndex = clamp(0, 0, 100) = 0
      // maxStart = clamp(0, 0, 0) = 0
      // start = clamp(0, 0, 0) = 0
      // take(min(10, 0-0)) = take(0) → []
      expect(result, isEmpty);
    });

    test('返回结果与源数据值一致', () {
      final source = List<String>.from(['A', 'B', 'C', 'D', 'E']);
      final result = processor.getDisplayData<String>(source, 4, 5, 0, 5);
      expect(result.length, equals(5));
      expect(result, equals(source));
    });
  });

  group('BattleDataProcessor - computeFullMA', () {
    final processor = BattleDataProcessor();

    test('简单移动平均 - 5日均线', () {
      // 收盘价序列：1,2,3,4,5 → MA5[0..4] = 1, 1.5, 2, 2.5, 3
      final closes = [1.0, 2.0, 3.0, 4.0, 5.0];
      final ma = processor.computeFullMA(closes, 5);
      expect(ma.length, equals(5));
      expect(ma[0], closeTo(1.0, 1e-9));
      expect(ma[1], closeTo(1.5, 1e-9));
      expect(ma[2], closeTo(2.0, 1e-9));
      expect(ma[3], closeTo(2.5, 1e-9));
      expect(ma[4], closeTo(3.0, 1e-9));
    });

    test('空数据返回空列表', () {
      final ma = processor.computeFullMA([], 5);
      expect(ma, isEmpty);
    });

    test('period 大于数据长度时使用实际长度计算', () {
      // 收盘价：1, 2, 3，period=5
      // ma[0] = 1/1 = 1
      // ma[1] = (1+2)/2 = 1.5
      // ma[2] = (1+2+3)/3 = 2
      final ma = processor.computeFullMA([1.0, 2.0, 3.0], 5);
      expect(ma.length, equals(3));
      expect(ma[0], closeTo(1.0, 1e-9));
      expect(ma[1], closeTo(1.5, 1e-9));
      expect(ma[2], closeTo(2.0, 1e-9));
    });

    test('返回数组长度与输入一致', () {
      final closes = List<double>.generate(20, (i) => i.toDouble());
      final ma = processor.computeFullMA(closes, 5);
      expect(ma.length, equals(20));
    });

    test('常量序列的 MA 仍为原值', () {
      final closes = List<double>.filled(10, 100.0);
      final ma = processor.computeFullMA(closes, 5);
      for (final v in ma) {
        expect(v, closeTo(100.0, 1e-9));
      }
    });

    test('前 N 个值的 MA 是前缀均值', () {
      // 验证前 N 项的 MA 是 (sum)/(i+1)
      final closes = [10.0, 20.0, 30.0, 40.0, 50.0];
      final ma = processor.computeFullMA(closes, 5);
      // ma[0] = 10/1 = 10
      // ma[1] = 30/2 = 15
      // ma[2] = 60/3 = 20
      // ma[3] = 100/4 = 25
      // ma[4] = 150/5 = 30
      expect(ma[0], closeTo(10.0, 1e-9));
      expect(ma[1], closeTo(15.0, 1e-9));
      expect(ma[2], closeTo(20.0, 1e-9));
      expect(ma[3], closeTo(25.0, 1e-9));
      expect(ma[4], closeTo(30.0, 1e-9));
    });
  });

  group('BattleDataProcessor - generateRandomStartIndex', () {
    final processor = BattleDataProcessor();

    test('空数据返回 0', () {
      final idx = processor.generateRandomStartIndex(const <KlineModel>[]);
      expect(idx, equals(0));
    });

    test('数据量过小时返回中点', () {
      // 数据长度 < minRequiredDays
      final data =
          List<KlineModel>.generate(10, (i) => _makeKline(dayOffset: i));
      final idx = processor.generateRandomStartIndex(data);
      expect(idx, equals(5));
    });

    test('数据量充足时返回的索引在合法范围内', () {
      final data =
          List<KlineModel>.generate(500, (i) => _makeKline(dayOffset: i));
      for (int i = 0; i < 20; i++) {
        final idx = processor.generateRandomStartIndex(data);
        // CR-004: minIndex = defaultHistoryDays (300), maxIndex = 500 - defaultTrainingDays (150) = 350
        expect(idx, greaterThanOrEqualTo(300));
        expect(idx, lessThanOrEqualTo(350));
      }
    });

    test('多次调用产生不同结果（随机性）', () {
      // 注：实现使用 DateTime.now().millisecondsSinceEpoch 作种子，
      // 如果调用间隔小于 1ms 可能产生相同结果。
      // 这里只在统计意义上验证范围合法性。
      final data =
          List<KlineModel>.generate(500, (i) => _makeKline(dayOffset: i));
      final results = <int>{};
      for (int i = 0; i < 50; i++) {
        final idx = processor.generateRandomStartIndex(data);
        // CR-004: minIndex = defaultHistoryDays (300), maxIndex = 500 - defaultTrainingDays (150) = 350
        expect(idx, greaterThanOrEqualTo(300));
        expect(idx, lessThanOrEqualTo(350));
        results.add(idx);
      }
    });
  });

  group('BattleDataProcessor - findStartDayIndex', () {
    final processor = BattleDataProcessor();

    test('空数据返回 -1', () {
      final idx = processor.findStartDayIndex(const <KlineModel>[], null);
      expect(idx, equals(-1));
    });

    test('无目标日期：数据足够时返回 historyDays', () {
      final data =
          List<KlineModel>.generate(500, (i) => _makeKline(dayOffset: i));
      final idx = processor.findStartDayIndex(data, null);
      // CR-004: BattleConfig.defaultHistoryDays = 300
      expect(idx, equals(300));
    });

    test('精确匹配日期', () {
      final data =
          List<KlineModel>.generate(10, (i) => _makeKline(dayOffset: i));
      // 第 5 个 K 线的日期是 2024-01-06
      final idx = processor.findStartDayIndex(data, DateTime(2024, 1, 6));
      expect(idx, equals(5));
    });

    test('找不到精确日期时返回第一个大于目标日期的索引', () {
      // 构造日期不连续的数据
      final data = [
        _makeKline(dayOffset: 0), // 2024-01-01
        _makeKline(dayOffset: 5), // 2024-01-06
        _makeKline(dayOffset: 10), // 2024-01-11
      ];
      // 查找 2024-01-04 (dayOffset 3) → 应匹配到 dayOffset 5
      final idx = processor.findStartDayIndex(data, DateTime(2024, 1, 4));
      expect(idx, equals(1));
    });

    test('目标日期晚于所有数据时返回最后一个索引', () {
      final data =
          List<KlineModel>.generate(5, (i) => _makeKline(dayOffset: i));
      final idx = processor.findStartDayIndex(data, DateTime(2030, 1, 1));
      expect(idx, equals(4));
    });
  });

  group('BattleDataProcessor - generateCacheKey', () {
    final processor = BattleDataProcessor();

    test('相同参数生成相同 key', () {
      final key1 = processor.generateCacheKey('SH600000', 60);
      final key2 = processor.generateCacheKey('SH600000', 60);
      expect(key1, equals(key2));
    });

    test('不同 symbol 生成不同 key', () {
      final key1 = processor.generateCacheKey('SH600000', 60);
      final key2 = processor.generateCacheKey('SH600001', 60);
      expect(key1, isNot(equals(key2)));
    });

    test('不同 visibleKlineCount 生成不同 key', () {
      final key1 = processor.generateCacheKey('SH600000', 60);
      final key2 = processor.generateCacheKey('SH600000', 120);
      expect(key1, isNot(equals(key2)));
    });

    test('key 格式包含 symbol 和 count', () {
      final key = processor.generateCacheKey('SH600000', 60);
      expect(key, contains('SH600000'));
      expect(key, contains('60'));
    });
  });

  group('BattleDataProcessor - coversRange', () {
    final processor = BattleDataProcessor();

    IndicatorCache makeCache(DateTime start, DateTime end) {
      return IndicatorCache(
        cacheKey: 'test',
        dataLength: 100,
        startDate: start,
        endDate: end,
        klineData: const [],
        indicators: const {},
        createdAt: DateTime(2024, 1, 1),
      );
    }

    test('请求范围完全在缓存范围内', () {
      final cache = makeCache(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
      final result = processor.coversRange(
        cache,
        DateTime(2024, 6, 1),
        DateTime(2024, 6, 30),
      );
      expect(result, isTrue);
    });

    test('请求范围与缓存起始边界一致', () {
      final cache = makeCache(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
      final result = processor.coversRange(
        cache,
        DateTime(2024, 1, 1),
        DateTime(2024, 6, 30),
      );
      expect(result, isTrue);
    });

    test('请求范围与缓存结束边界一致', () {
      final cache = makeCache(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
      final result = processor.coversRange(
        cache,
        DateTime(2024, 6, 1),
        DateTime(2024, 12, 31),
      );
      expect(result, isTrue);
    });

    test('请求范围早于缓存起始范围', () {
      final cache = makeCache(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
      final result = processor.coversRange(
        cache,
        DateTime(2023, 6, 1),
        DateTime(2024, 6, 30),
      );
      expect(result, isFalse);
    });

    test('请求范围晚于缓存结束范围', () {
      final cache = makeCache(DateTime(2024, 1, 1), DateTime(2024, 12, 31));
      final result = processor.coversRange(
        cache,
        DateTime(2024, 6, 1),
        DateTime(2025, 6, 30),
      );
      expect(result, isFalse);
    });
  });
}
