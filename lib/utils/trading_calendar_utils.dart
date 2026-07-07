import 'package:intl/intl.dart';

///交易日计算工具类
///
/// 提供基于节假日表和周末判断的交易日计算功能。
/// 用于精确计算 N 个交易日前的日期（一年新高/新低、200日新高/新低）。
class TradingCalendarUtils {
  TradingCalendarUtils._();

  /// 日期格式化器
  static final _dateFormat = DateFormat('yyyy-MM-dd');

  /// 判断某天是否为交易日（同步版本）
  ///
  /// 规则：
  /// - 周末（周六/日）不是交易日
  /// - 在 [holidays] 集合中的日期不是交易日
  ///
  /// [date] 要判断的日期
  /// [holidays] 节假日集合（格式：'yyyy-MM-dd'）
  static bool isTradingDaySync(DateTime date, {required Set<String> holidays}) {
    // 周末判断
    if (date.weekday == DateTime.saturday || date.weekday == DateTime.sunday) {
      return false;
    }

    // 节假日判断
    final dateStr = _dateFormat.format(date);
    return !holidays.contains(dateStr);
  }

  /// 获取 N 个交易日前的日期（同步版本）
  ///
  /// 从指定日期向前数 N 个交易日，返回第 N 个交易日。
  /// 排除周末和节假日。
  ///
  /// [date] 起始日期
  /// [n] 要往前数的交易日数量
  /// [holidays] 节假日集合（格式：'yyyy-MM-dd'）
  ///
  /// 返回：N 个交易日之前的那个交易日
  static DateTime getNthTradingDayBeforeSync(
    DateTime date, {
    required int n,
    required Set<String> holidays,
  }) {
    var current = date;
    var count = 0;

    while (count < n) {
      current = current.subtract(const Duration(days: 1));
      if (isTradingDaySync(current, holidays: holidays)) {
        count++;
      }
    }

    return current;
  }

  /// 获取交易日范围内的所有交易日（同步版本）
  ///
  /// [startDate] 起始日期（包含）
  /// [endDate] 结束日期（包含）
  /// [holidays] 节假日集合（格式：'yyyy-MM-dd'）
  ///
  /// 返回：所有交易日的列表
  static List<DateTime> getTradingDayRangeSync(
    DateTime startDate,
    DateTime endDate, {
    required Set<String> holidays,
  }) {
    final tradingDays = <DateTime>[];
    var current = startDate;

    while (!current.isAfter(endDate)) {
      if (isTradingDaySync(current, holidays: holidays)) {
        tradingDays.add(current);
      }
      current = current.add(const Duration(days: 1));
    }

    return tradingDays;
  }

  /// 计算两个日期之间的交易日数量（同步版本）
  ///
  /// [startDate] 起始日期（包含）
  /// [endDate] 结束日期（包含）
  /// [holidays] 节假日集合（格式：'yyyy-MM-dd'）
  ///
  /// 返回：交易日数量
  static int countTradingDaysSync(
    DateTime startDate,
    DateTime endDate, {
    required Set<String> holidays,
  }) {
    var count = 0;
    var current = startDate;

    while (!current.isAfter(endDate)) {
      if (isTradingDaySync(current, holidays: holidays)) {
        count++;
      }
      current = current.add(const Duration(days: 1));
    }

    return count;
  }

  /// 获取下一个交易日（同步版本）
  ///
  /// [date] 当前日期
  /// [holidays] 节假日集合（格式：'yyyy-MM-dd'）
  static DateTime getNextTradingDaySync(
    DateTime date, {
    required Set<String> holidays,
  }) {
    var current = date.add(const Duration(days: 1));

    while (!isTradingDaySync(current, holidays: holidays)) {
      current = current.add(const Duration(days: 1));
    }

    return current;
  }
}
