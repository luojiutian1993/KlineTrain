/// K线粒度周期枚举（多周期切换）
/// 与现有 selectedPeriod（MACD周期参数）严格区分
enum KlineTimeframe {
  day('日', 'day'),
  week('周', 'week'),
  month('月', 'month'),
  quarter('季', 'quarter'),
  year('年', 'year');

  final String label; // UI显示文字
  final String value; // 内部值
  const KlineTimeframe(this.label, this.value);

  /// X轴刻度格式
  String get xAxisFormat {
    switch (this) {
      case KlineTimeframe.day:
        return 'yyyy-MM-dd';
      case KlineTimeframe.week:
        return "yyyy-'W'ww";
      case KlineTimeframe.month:
        return 'yyyy-MM';
      case KlineTimeframe.quarter:
        return 'yyyy-Qn';
      case KlineTimeframe.year:
        return 'yyyy';
    }
  }

  /// 获取X轴刻度标签
  static String getXAxisLabel(KlineTimeframe tf, DateTime date) {
    switch (tf) {
      case KlineTimeframe.day:
        return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      case KlineTimeframe.week:
        // 计算ISO周数
        final weekNumber = _getWeekNumber(date);
        return "${date.year}-W${weekNumber.toString().padLeft(2, '0')}";
      case KlineTimeframe.month:
        return '${date.year}-${date.month.toString().padLeft(2, '0')}';
      case KlineTimeframe.quarter:
        final quarter = ((date.month - 1) ~/ 3) + 1;
        return '${date.year}-Q$quarter';
      case KlineTimeframe.year:
        return '${date.year}';
    }
  }

  /// 计算ISO周数
  static int _getWeekNumber(DateTime date) {
    // ISO 8601: 周一为每周第一天
    final jan1 = DateTime(date.year, 1, 1);
    final dayOfWeek = jan1.weekday;
    // 找到第一个周一
    final firstMonday = dayOfWeek <= DateTime.monday
        ? jan1
        : jan1.add(Duration(days: DateTime.monday - dayOfWeek + 7));
    if (date.isBefore(firstMonday)) {
      return _getWeekNumber(DateTime(date.year - 1, 12, 31));
    }
    return ((date.difference(firstMonday).inDays) ~/ 7) + 1;
  }
}

class AppConstants {
  static const String appName = 'K线训练营';
  static const String appVersion = '1.0.0';
  static const String appDescription = '帮助用户学习和练习股票K线分析的教育类应用';

  static const int defaultPageSize = 20;
  static const int maxRetryCount = 3;
  static const Duration defaultTimeout = Duration(seconds: 10);
  static const String defaultApiUrl = 'https://api.example.com';
  static const String placeholderImageBase = 'https://picsum.photos/seed';

  static const String klineSymbol = 'SH600000';
  static const String defaultTimeFrame = 'day';

  // CR-004: 3 段式数据加载 = 33 指标预热 + 300 历史背景 + 150 训练周期 = 483
  static const int minKlineDataDays = 483;
  static const int defaultTrainingDays = 150;
  static const int defaultHistoryDays = 300;
  static const double defaultInitialBalance = 100000.0;
  static const int defaultVisibleKlineCount = 100;
  static const int minVisibleKlineCount = 10;
  static const int maxVisibleKlineCount = 700;
  static const int boundaryDebounceSeconds = 3;

  static const int macdFastPeriod = 12;
  static const int macdSlowPeriod = 26;
  static const int macdSignalPeriod = 9;
  static const int bollPeriod = 20;
  static const double bollStdDev = 2.0;
  static const int rsiPeriod = 14;
  static const int kdjPeriod = 9;
  static const int wrPeriod = 14;
  static const int cciPeriod = 14;
}
