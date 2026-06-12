import '../../../data/models/kline_model.dart';
import '../../../shared/constants/app_constants.dart';

/// 多周期K线聚合器
///
/// 将483天日线数据按自然周/月/季/年聚合为更粗粒度的K线数组。
/// 聚合规则：
/// - 开=周期内第一个交易日开盘价
/// - 收=周期内最后一个交易日收盘价
/// - 高=周期内最高价
/// - 低=周期内最低价
/// - 量=周期内成交量累计
class PeriodAggregator {
  /// 聚合周线（自然周，周一至周日）
  /// 中国A股: 周一为周首日，周日为周末日
  static List<KlineModel> aggregateWeek(List<KlineModel> daily) {
    if (daily.isEmpty) return [];

    final result = <KlineModel>[];
    int weekStart = 0;

    for (int i = 1; i <= daily.length; i++) {
      // 按"是否同一自然周"分组
      final isWeekBoundary = i == daily.length ||
          !_isSameWeek(daily[i].dateTime, daily[i - 1].dateTime);
      if (isWeekBoundary) {
        // 聚合 [weekStart, i) 区间
        result.add(_aggregateRange(daily, weekStart, i));
        weekStart = i;
      }
    }
    return result;
  }

  /// 聚合月线（自然月，1日-末日）
  static List<KlineModel> aggregateMonth(List<KlineModel> daily) {
    if (daily.isEmpty) return [];

    final result = <KlineModel>[];
    int monthStart = 0;

    for (int i = 1; i <= daily.length; i++) {
      final isMonthBoundary = i == daily.length ||
          daily[i].dateTime.year != daily[i - 1].dateTime.year ||
          daily[i].dateTime.month != daily[i - 1].dateTime.month;
      if (isMonthBoundary) {
        result.add(_aggregateRange(daily, monthStart, i));
        monthStart = i;
      }
    }
    return result;
  }

  /// 聚合季线（1-3月=Q1, 4-6月=Q2, 7-9月=Q3, 10-12月=Q4）
  static List<KlineModel> aggregateQuarter(List<KlineModel> daily) {
    if (daily.isEmpty) return [];

    final result = <KlineModel>[];
    int quarterStart = 0;

    for (int i = 1; i <= daily.length; i++) {
      final currentQuarter = _getQuarter(daily[i - 1].dateTime);
      final isQuarterBoundary =
          i == daily.length || _getQuarter(daily[i].dateTime) != currentQuarter;
      if (isQuarterBoundary) {
        result.add(_aggregateRange(daily, quarterStart, i));
        quarterStart = i;
      }
    }
    return result;
  }

  /// 聚合年线（1-12月）
  static List<KlineModel> aggregateYear(List<KlineModel> daily) {
    if (daily.isEmpty) return [];

    final result = <KlineModel>[];
    int yearStart = 0;

    for (int i = 1; i <= daily.length; i++) {
      final isYearBoundary = i == daily.length ||
          daily[i].dateTime.year != daily[i - 1].dateTime.year;
      if (isYearBoundary) {
        result.add(_aggregateRange(daily, yearStart, i));
        yearStart = i;
      }
    }
    return result;
  }

  /// 统一入口
  static List<KlineModel> aggregate(
    List<KlineModel> dailyData,
    KlineTimeframe tf,
  ) {
    switch (tf) {
      case KlineTimeframe.day:
        return dailyData; // 透传，不复制
      case KlineTimeframe.week:
        return aggregateWeek(dailyData);
      case KlineTimeframe.month:
        return aggregateMonth(dailyData);
      case KlineTimeframe.quarter:
        return aggregateQuarter(dailyData);
      case KlineTimeframe.year:
        return aggregateYear(dailyData);
    }
  }

  /// 判断两个DateTime是否在同一自然周（周一为周首日）
  static bool _isSameWeek(DateTime a, DateTime b) {
    return _weekStart(a) == _weekStart(b);
  }

  /// 获取指定日期所在周的第一天（周一）
  static DateTime _weekStart(DateTime d) {
    // 周一为第1天，周日为第7天
    final daysFromMonday = (d.weekday - DateTime.monday) % 7;
    return DateTime(d.year, d.month, d.day)
        .subtract(Duration(days: daysFromMonday));
  }

  /// 获取日期所在季度
  static int _getQuarter(DateTime d) {
    return ((d.month - 1) ~/ 3) + 1;
  }

  /// 区间聚合：[start, end) → 1根K线
  /// 规则：
  /// - 开=区间内第一个交易日开盘价
  /// - 收=区间内最后交易日收盘价
  /// - 高=区间内最高价
  /// - 低=区间内最低价
  /// - 量=区间内成交量累计
  /// - 时间戳=区间内第一个交易日时间戳
  static KlineModel _aggregateRange(
    List<KlineModel> daily,
    int start,
    int end,
  ) {
    final slice = daily.sublist(start, end);

    // 找到最高价和最低价
    double maxHigh = double.negativeInfinity;
    double minLow = double.infinity;
    for (final k in slice) {
      if (k.high > maxHigh) maxHigh = k.high;
      if (k.low < minLow) minLow = k.low;
    }

    // 累计成交量和成交额
    double totalVolume = 0;
    double totalTurnover = 0;
    for (final k in slice) {
      totalVolume += k.volume;
      totalTurnover += k.turnover;
    }

    return KlineModel(
      symbol: slice.first.symbol,
      timestamp: slice.first.timestamp,
      open: slice.first.open,
      high: maxHigh,
      low: minLow,
      close: slice.last.close,
      volume: totalVolume,
      turnover: totalTurnover,
      turnoverRate: slice.first.turnoverRate,
      amount: slice.first.amount,
    );
  }
}
