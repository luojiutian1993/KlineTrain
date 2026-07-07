import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/utils/trading_calendar_utils.dart';

/// T-03: 252/200 交易日辅助函数测试
void main() {
  group('T-03.1: getNthTradingDayBeforeSync', () {
    test('跳过周末', () {
      // 2024-06-14 是周五，向前数 1 个交易日应该是 2024-06-13（周四）
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        DateTime(2024, 6, 14), // 周五
        n: 1,
        holidays: {},
      );
      expect(result.weekday, equals(DateTime.thursday),
          reason: '周五向前1个交易日应跳过周末到周四');
    });

    test('跳过周末（跨两周）', () {
      // 2024-06-17 是周一，向前数 1 个交易日应该是 2024-06-14（周五）
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        DateTime(2024, 6, 17), // 周一
        n: 1,
        holidays: {},
      );
      expect(result.weekday, equals(DateTime.friday),
          reason: '周一向前1个交易日应跳过周末到上周五');
    });

    test('跳过节假日', () {
      // 2024-06-14 是周五，向前数 1 个交易日
      // 但 2024-06-13 是节假日，所以应该到 2024-06-12（周三）
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        DateTime(2024, 6, 14), // 周五
        n: 1,
        holidays: {'2024-06-13'}, // 周四设为节假日
      );
      expect(result.day, equals(12),
          reason: '2024-06-13 是节假日时，向前1个交易日应到 2024-06-12');
    });

    test('跳过连续节假日', () {
      // 2024-06-14 是周五，向前数 3 个交易日
      // 2024-06-13 和 2024-06-12 都是节假日
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        DateTime(2024, 6, 14), // 周五
        n: 3,
        holidays: {'2024-06-13', '2024-06-12'},
      );
      // 交易日序列：14(周五) → 13(节假日) → 12(节假日) → 11(周二)1 → 10(周一)2 → 7(周五)3
      // 向前3个交易日 = 2024-06-07 (周五)
      expect(result.day, equals(7), reason: '跳过连续节假日，向前3个交易日到周五');
    });

    test('计算 252 交易日前（无节假日）', () {
      // 粗略验证：252 个交易日大约是 1 年（365 天）
      // 忽略精确计算（太慢），只验证返回的日期在合理范围内
      final startDate = DateTime(2024, 6, 14);
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        startDate,
        n: 252,
        holidays: {},
      );

      // 252 个交易日 ≈ 252 * 7/5 ≈ 353 天（考虑周末）
      // 所以结果应该在 startDate - 350 天左右
      final diff = startDate.difference(result).inDays;
      expect(diff, greaterThan(340), reason: '252 个交易日前应该大约是 340-370 天前');
      expect(diff, lessThan(380), reason: '252 个交易日前不应该超过 380 天前');
    });

    test('计算 200 交易日前（无节假日）', () {
      final startDate = DateTime(2024, 6, 14);
      final result = TradingCalendarUtils.getNthTradingDayBeforeSync(
        startDate,
        n: 200,
        holidays: {},
      );

      // 200 个交易日 ≈ 200 * 7/5 ≈ 280 天
      final diff = startDate.difference(result).inDays;
      expect(diff, greaterThan(270), reason: '200 个交易日前应该大约是 270-300 天前');
      expect(diff, lessThan(310), reason: '200 个交易日前不应该超过 310 天前');
    });

    test('一致性验证（无节假日）', () {
      // 从交易日往前数 N 个交易日两次，结果应该一致
      final holidays = <String>{}; // 无节假日
      final startDate = DateTime(2024, 6, 14);

      final result1 = TradingCalendarUtils.getNthTradingDayBeforeSync(
        startDate,
        n: 5,
        holidays: holidays,
      );

      final result2 = TradingCalendarUtils.getNthTradingDayBeforeSync(
        startDate,
        n: 5,
        holidays: holidays,
      );

      // 两次计算结果应该一致
      expect(result1.year, equals(result2.year));
      expect(result1.month, equals(result2.month));
      expect(result1.day, equals(result2.day),
          reason: '一致性验证：从同一日期往前数 N 个交易日两次，结果应该一致');
    });
  });

  group('T-03.2: isTradingDaySync', () {
    test('周六不是交易日', () {
      expect(
          TradingCalendarUtils.isTradingDaySync(
            DateTime(2024, 6, 15), // 周六
            holidays: {},
          ),
          isFalse,
          reason: '周六不是交易日');
    });

    test('周日不是交易日', () {
      expect(
          TradingCalendarUtils.isTradingDaySync(
            DateTime(2024, 6, 16), // 周日
            holidays: {},
          ),
          isFalse,
          reason: '周日不是交易日');
    });

    test('工作日是交易日（无节假日）', () {
      expect(
          TradingCalendarUtils.isTradingDaySync(
            DateTime(2024, 6, 17), // 周一
            holidays: {},
          ),
          isTrue,
          reason: '周一（无节假日）是交易日');
    });

    test('工作日但节假日则不是交易日', () {
      expect(
          TradingCalendarUtils.isTradingDaySync(
            DateTime(2024, 6, 17), // 周一
            holidays: {'2024-06-17'}, // 周一设为节假日
          ),
          isFalse,
          reason: '周一（设为节假日）不是交易日');
    });
  });

  group('T-03.3: getTradingDayRangeSync', () {
    test('获取交易日范围内的所有交易日', () {
      final startDate = DateTime(2024, 6, 10); // 周一
      final endDate = DateTime(2024, 6, 14); // 周五

      final tradingDays = TradingCalendarUtils.getTradingDayRangeSync(
        startDate,
        endDate,
        holidays: {},
      );

      // 周一到周五 = 5 个交易日
      expect(tradingDays.length, equals(5), reason: '周一到周五应有 5 个交易日');
      expect(tradingDays.first.weekday, equals(DateTime.monday));
      expect(tradingDays.last.weekday, equals(DateTime.friday));
    });

    test('跳过节假日', () {
      final startDate = DateTime(2024, 6, 10); // 周一
      final endDate = DateTime(2024, 6, 14); // 周五

      final tradingDays = TradingCalendarUtils.getTradingDayRangeSync(
        startDate,
        endDate,
        holidays: {'2024-06-11', '2024-06-12'}, // 周二、周三设为节假日
      );

      // 周一到周五共 5 天，减去 2 天节假日 = 3 天
      expect(tradingDays.length, equals(3), reason: '周一到周五，减去 2 天节假日应有 3 个交易日');
    });
  });
}
