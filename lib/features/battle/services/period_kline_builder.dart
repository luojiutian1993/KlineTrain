import 'dart:math' as math;
import '../../../data/models/kline_model.dart';
import '../../../data/models/trade_point_model.dart';
import '../../../shared/constants/app_constants.dart';
import 'period_aggregator_cache.dart';

/// 展示状态数据结构
/// 包含K线图渲染所需的全部数据
class DisplayKlineState {
  /// 聚合后的K线数据
  final List<KlineModel> displayKlineData;

  /// 买卖点（dayIndex已改为displayIndex）
  final List<TradePoint> displayTradePoints;

  /// MA5（周/月K线位置取该周期最后交易日MA5）
  final List<double> displayMa5;

  /// MA10
  final List<double> displayMa10;

  /// MA30
  final List<double> displayMa30;

  /// 成交量数据
  final List<VolumeData> displayVolumes;

  /// MACD数据
  final List<MacdData> displayMacd;

  /// KDJ数据
  final List<KdjData> displayKdj;

  /// RSI数据
  final List<double> displayRsi;

  /// BOLL数据
  final List<BollData> displayBoll;

  /// DMI数据
  final List<DmiData> displayDmi;

  /// CCI数据
  final List<double> displayCci;

  /// WR数据
  final List<double> displayWr;

  /// OBV数据
  final List<double> displayObv;

  /// DMA数据
  final List<DmaData> displayDma;

  /// BBI数据
  final List<double> displayBbi;

  /// currentDayIndex → display索引
  final int currentDisplayIndex;

  /// 自适应后实际窗口大小
  final int effectiveVisibleKlineCount;

  /// 联动计算后的窗口起点
  final int effectiveVisibleStartIndex;

  /// v1.2 新增：可视窗口起始日期
  final DateTime visibleStartDate;

  /// v1.2 新增：可视窗口结束日期
  final DateTime visibleEndDate;

  /// v1.2 新增：当前日线索引（用于虚线定位）
  final int currentDayIndex;

  /// [性能优化] 原始聚合数据长度（用于缩放边界检查）
  /// 不受未来数据过滤影响，用于判断是否可以继续缩小
  final int totalDataLength;

  const DisplayKlineState({
    required this.displayKlineData,
    required this.displayTradePoints,
    required this.displayMa5,
    required this.displayMa10,
    required this.displayMa30,
    required this.displayVolumes,
    required this.displayMacd,
    required this.displayKdj,
    required this.displayRsi,
    required this.displayBoll,
    required this.displayDmi,
    required this.displayCci,
    required this.displayWr,
    required this.displayObv,
    required this.displayDma,
    required this.displayBbi,
    required this.currentDisplayIndex,
    required this.effectiveVisibleKlineCount,
    required this.effectiveVisibleStartIndex,
    required this.visibleStartDate,
    required this.visibleEndDate,
    required this.currentDayIndex,
    required this.totalDataLength,
  });
}

/// 多周期K线构建器
///
/// 在聚合后的K线基础上，衍生出KLineChart所需的全部展示数据。
class PeriodKlineBuilder {
  final PeriodAggregatorCache _cache;

  PeriodKlineBuilder(this._cache);

  /// 构建展示状态
  ///
  /// [visibleStartIndexOverride]: 滑动操作时传入的起始索引。
  /// 如果不为 null，则使用此值作为 effectiveVisibleStartIndex；
  /// 如果为 null，则根据缩放逻辑计算（保持 currentDayIndex 在最右）。
  DisplayKlineState build({
    required List<KlineModel> allKlineData,
    required List<TradePoint> tradePoints,
    required List<double> precomputedMa5,
    required List<double> precomputedMa10,
    required List<double> precomputedMa30,
    required List<VolumeData> precomputedVolumes,
    required List<MacdData> precomputedMacd,
    required List<KdjData> precomputedKdj,
    required List<double> precomputedRsi,
    required List<BollData> precomputedBoll,
    required List<DmiData> precomputedDmi,
    required List<double> precomputedCci,
    required List<double> precomputedWr,
    required List<double> precomputedObv,
    required List<DmaData> precomputedDma,
    required List<double> precomputedBbi,
    required int currentDayIndex,
    required KlineTimeframe tf,
    int? visibleStartIndexOverride,
    int visibleKlineCount = AppConstants.defaultVisibleKlineCount,
  }) {
    if (allKlineData.isEmpty) {
      return _emptyState();
    }

    final symbol = allKlineData.first.symbol;

    // 1. 获取聚合后的K线数据
    final displayKlineData = _cache.getOrCompute(symbol, tf, allKlineData);

    // 2. currentDayIndex → displayIndex
    final currentDisplayIndex = _mapDayIndexToDisplayIndex(
      currentDayIndex,
      allKlineData,
      displayKlineData,
      tf,
    );

    // 3. 买卖点 dayIndex → displayIndex
    final displayTradePoints = _mapTradePointsToDisplay(
      tradePoints,
      allKlineData,
      displayKlineData,
      tf,
    );

    // 4. 指标取点
    final displayMa5 = _pickLastValueOfPeriodList(
      precomputedMa5,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayMa10 = _pickLastValueOfPeriodList(
      precomputedMa10,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayMa30 = _pickLastValueOfPeriodList(
      precomputedMa30,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayVolumes = _pickLastValueOfPeriodVolumes(
      precomputedVolumes,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayMacd = _pickLastValueOfPeriodMacd(
      precomputedMacd,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayKdj = _pickLastValueOfPeriodKdj(
      precomputedKdj,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayRsi = _pickLastValueOfPeriodList(
      precomputedRsi,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayBoll = _pickLastValueOfPeriodBoll(
      precomputedBoll,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayDmi = _pickLastValueOfPeriodDmi(
      precomputedDmi,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayCci = _pickLastValueOfPeriodList(
      precomputedCci,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayWr = _pickLastValueOfPeriodList(
      precomputedWr,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayObv = _pickLastValueOfPeriodList(
      precomputedObv,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayDma = _pickLastValueOfPeriodDma(
      precomputedDma,
      allKlineData,
      displayKlineData,
      tf,
    );
    final displayBbi = _pickLastValueOfPeriodList(
      precomputedBbi,
      allKlineData,
      displayKlineData,
      tf,
    );

    // [v1.3 Bug-Fix] 过滤未来数据：只保留到 currentDisplayIndex 的数据
    // AC-B1-010：不显示未来数据
    // AC-B1-011：未完成周期显示到当前交易日
    // [Bug-Fix] currentDisplayIndex 是基于 displayKlineData 计算的索引
    // 直接使用 currentDisplayIndex + 1 作为过滤长度
    final filteredLength =
        (currentDisplayIndex + 1).clamp(0, displayKlineData.length);

    final filteredDisplayKlineData = displayKlineData.length >= filteredLength
        ? displayKlineData.sublist(0, filteredLength)
        : displayKlineData;
    final filteredDisplayMa5 = displayMa5.length >= filteredLength
        ? displayMa5.sublist(0, filteredLength)
        : displayMa5;
    final filteredDisplayMa10 = displayMa10.length >= filteredLength
        ? displayMa10.sublist(0, filteredLength)
        : displayMa10;
    final filteredDisplayMa30 = displayMa30.length >= filteredLength
        ? displayMa30.sublist(0, filteredLength)
        : displayMa30;
    final filteredDisplayVolumes = displayVolumes.length >= filteredLength
        ? displayVolumes.sublist(0, filteredLength)
        : displayVolumes;
    final filteredDisplayMacd = displayMacd.length >= filteredLength
        ? displayMacd.sublist(0, filteredLength)
        : displayMacd;
    final filteredDisplayKdj = displayKdj.length >= filteredLength
        ? displayKdj.sublist(0, filteredLength)
        : displayKdj;
    final filteredDisplayRsi = displayRsi.length >= filteredLength
        ? displayRsi.sublist(0, filteredLength)
        : displayRsi;
    final filteredDisplayBoll = displayBoll.length >= filteredLength
        ? displayBoll.sublist(0, filteredLength)
        : displayBoll;
    final filteredDisplayDmi = displayDmi.length >= filteredLength
        ? displayDmi.sublist(0, filteredLength)
        : displayDmi;
    final filteredDisplayCci = displayCci.length >= filteredLength
        ? displayCci.sublist(0, filteredLength)
        : displayCci;
    final filteredDisplayWr = displayWr.length >= filteredLength
        ? displayWr.sublist(0, filteredLength)
        : displayWr;
    final filteredDisplayObv = displayObv.length >= filteredLength
        ? displayObv.sublist(0, filteredLength)
        : displayObv;
    final filteredDisplayDma = displayDma.length >= filteredLength
        ? displayDma.sublist(0, filteredLength)
        : displayDma;
    final filteredDisplayBbi = displayBbi.length >= filteredLength
        ? displayBbi.sublist(0, filteredLength)
        : displayBbi;

    // 5. 可视窗口自适应（使用传入的 visibleKlineCount，支持缩放）
    // [v1.3 Bug-Fix] 使用过滤后的数据计算
    final effectiveVisibleKlineCount = math.min(
      visibleKlineCount,
      filteredDisplayKlineData.length,
    );
    int effectiveVisibleStartIndex;
    if (visibleStartIndexOverride != null) {
      // [Bug-Fix] 滑动操作时的索引处理
      // 日线：直接使用 visibleStartIndexOverride，不需要转换
      // 周/月/季/年线：将日线索引转换为周期K线索引
      if (tf == KlineTimeframe.day) {
        // 日线：直接使用原始索引
        effectiveVisibleStartIndex = visibleStartIndexOverride.clamp(
          0,
          math.max(
              0, filteredDisplayKlineData.length - effectiveVisibleKlineCount),
        );
        // [Debug] 日线滑动日志
        // ignore: avoid_print
        print(
            '[PeriodKlineBuilder] 日线滑动: visibleStartIndexOverride=$visibleStartIndexOverride, effectiveVisibleStartIndex=$effectiveVisibleStartIndex');
      } else {
        // 周/月/季/年线：日线索引 → 日线日期 → 周期K线索引
        // [Bug-Fix] 添加边界检查，防止数组越界
        final clampedDayIndex =
            visibleStartIndexOverride.clamp(0, allKlineData.length - 1);
        final dayDate = allKlineData[clampedDayIndex].dateTime;
        final mappedIndex = _mapDayDateToDisplayIndex(
          dayDate,
          filteredDisplayKlineData,
          tf,
        );
        // [Bug-Fix] 不再限制 effectiveVisibleStartIndex，允许自由滑动
        // effectiveVisibleStartIndex 将由 K 线图的裁剪逻辑处理
        effectiveVisibleStartIndex = mappedIndex;
      }
    } else {
      // 缩放操作：从 filteredDisplayKlineData.length 计算，保持 currentDayIndex 在最右
      effectiveVisibleStartIndex = math.max(
        0,
        filteredDisplayKlineData.length - effectiveVisibleKlineCount,
      );
      // [Debug] 缩放日志
      // ignore: avoid_print
      print(
          '[PeriodKlineBuilder] 缩放: effectiveVisibleStartIndex=$effectiveVisibleStartIndex, filteredDisplayKlineCount=${filteredDisplayKlineData.length}');
    }

    return DisplayKlineState(
      displayKlineData: filteredDisplayKlineData,
      displayTradePoints: displayTradePoints,
      displayMa5: filteredDisplayMa5,
      displayMa10: filteredDisplayMa10,
      displayMa30: filteredDisplayMa30,
      displayVolumes: filteredDisplayVolumes,
      displayMacd: filteredDisplayMacd,
      displayKdj: filteredDisplayKdj,
      displayRsi: filteredDisplayRsi,
      displayBoll: filteredDisplayBoll,
      displayDmi: filteredDisplayDmi,
      displayCci: filteredDisplayCci,
      displayWr: filteredDisplayWr,
      displayObv: filteredDisplayObv,
      displayDma: filteredDisplayDma,
      displayBbi: filteredDisplayBbi,
      currentDisplayIndex: currentDisplayIndex,
      effectiveVisibleKlineCount: effectiveVisibleKlineCount,
      effectiveVisibleStartIndex: effectiveVisibleStartIndex,
      // [Bug-Fix] 使用 filteredDisplayKlineData 而非 displayKlineData
      visibleStartDate:
          filteredDisplayKlineData[effectiveVisibleStartIndex].dateTime,
      visibleEndDate: filteredDisplayKlineData[math.min(
              effectiveVisibleStartIndex + effectiveVisibleKlineCount - 1,
              filteredDisplayKlineData.length - 1)]
          .dateTime,
      currentDayIndex: currentDayIndex,
      // [性能优化] 原始聚合数据长度，用于缩放边界检查
      totalDataLength: displayKlineData.length,
    );
  }

  /// 日线索引 → 当前周期display索引
  int _mapDayIndexToDisplayIndex(
    int dayIndex,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    // 日线直接透传
    if (tf == KlineTimeframe.day) return dayIndex;

    // 边界检查
    if (dayIndex >= daily.length) return display.length - 1;
    if (dayIndex < 0) return 0;

    final dayDate = daily[dayIndex].dateTime;

    // [Bug-Fix] 找到dayDate所属的display K线
    // 使用精确的日期范围判断
    for (int i = 0; i < display.length; i++) {
      final periodStart = display[i].dateTime;
      final periodEnd = _getPeriodEndDate(periodStart, tf);
      final actualPeriodStart = _getPeriodStartDate(periodStart, tf);

      // dayDate 应该在 [actualPeriodStart, periodEnd] 范围内
      if (!dayDate.isBefore(actualPeriodStart) && !dayDate.isAfter(periodEnd)) {
        return i;
      }
    }

    return display.length - 1;
  }

  /// [Bug-Fix] 日线日期 → 周期K线索引
  /// 用于将日线可见起始索引转换为周期K线索引
  int _mapDayDateToDisplayIndex(
    DateTime dayDate,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    // 日线直接透传
    if (tf == KlineTimeframe.day) {
      // 对于日线，需要找到对应的日线索引
      for (int i = 0; i < display.length; i++) {
        if (!dayDate.isAfter(display[i].dateTime)) {
          return i;
        }
      }
      return display.length - 1;
    }

    // [Bug-Fix] 找到包含 dayDate 的周期K线
    // 使用精确的日期范围判断
    for (int i = 0; i < display.length; i++) {
      final periodStart = display[i].dateTime;
      final periodEnd = _getPeriodEndDate(periodStart, tf);

      // 判断 dayDate 是否在 [periodStart, periodEnd] 范围内
      // 对于周/月/季/年线，periodStart 是周期内最后一个交易日
      // 需要向前推算周期起始日期
      final actualPeriodStart = _getPeriodStartDate(periodStart, tf);

      // dayDate 应该在 [actualPeriodStart, periodEnd] 范围内
      if (!dayDate.isBefore(actualPeriodStart) && !dayDate.isAfter(periodEnd)) {
        return i;
      }
    }

    // 如果找不到精确匹配，返回最后一个
    return display.length - 1;
  }

  /// [Bug-Fix] 获取指定周期类型的起始日期
  /// 参数 lastTradingDay 是周/月/季/年内的最后一个交易日
  /// 例如：周线的 lastTradingDay 是周内最后一个交易日（如周四）
  DateTime _getPeriodStartDate(DateTime lastTradingDay, KlineTimeframe tf) {
    switch (tf) {
      case KlineTimeframe.day:
        return lastTradingDay;
      case KlineTimeframe.week:
        // lastTradingDay 是周内最后交易日，计算该周的周一
        // dateTime.weekday: 1=周一, 7=周日
        final daysSinceMonday = (lastTradingDay.weekday - 1) % 7;
        return DateTime(lastTradingDay.year, lastTradingDay.month,
            lastTradingDay.day - daysSinceMonday);
      case KlineTimeframe.month:
        // 月的第一个交易日：月初
        return DateTime(lastTradingDay.year, lastTradingDay.month, 1);
      case KlineTimeframe.quarter:
        // 季度的第一个交易日：季初
        final quarterStartMonth = ((lastTradingDay.month - 1) ~/ 3) * 3 + 1;
        return DateTime(lastTradingDay.year, quarterStartMonth, 1);
      case KlineTimeframe.year:
        // 年的第一个交易日：年初
        return DateTime(lastTradingDay.year, 1, 1);
    }
  }

  /// [Bug-Fix] 获取指定周期类型的结束日期
  /// 参数 lastTradingDay 是周/月/季/年内的最后一个交易日
  DateTime _getPeriodEndDate(DateTime lastTradingDay, KlineTimeframe tf) {
    switch (tf) {
      case KlineTimeframe.day:
        return lastTradingDay;
      case KlineTimeframe.week:
        // lastTradingDay 是周内最后交易日，该日期就是周期结束日期
        return lastTradingDay;
      case KlineTimeframe.month:
        // 月的最后交易日：该日期就是周期结束日期
        return lastTradingDay;
      case KlineTimeframe.quarter:
        // 季度的最后交易日：该日期就是周期结束日期
        return lastTradingDay;
      case KlineTimeframe.year:
        // 年的最后交易日：该日期就是周期结束日期
        return lastTradingDay;
    }
  }

  /// 映射买卖点到display索引
  List<TradePoint> _mapTradePointsToDisplay(
    List<TradePoint> tradePoints,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    return tradePoints.map((tp) {
      final displayIndex = _mapDayIndexToDisplayIndex(
        tp.index,
        daily,
        display,
        tf,
      );
      return TradePoint(
        index: displayIndex,
        price: tp.price,
        isBuy: tp.isBuy,
        label: tp.label,
        date: tp.date,
        tradeId: tp.tradeId,
        quantity: tp.quantity,
      );
    }).toList();
  }

  /// 取点算法：每个display周期K线位置 = 该周期最后一个交易日的指标值
  List<double> _pickLastValueOfPeriodList(
    List<double> dailyIndicator,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyIndicator;
    if (dailyIndicator.isEmpty) return [];

    final result = <double>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      // 推进dayIdx到periodEnd对应的日线索引
      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyIndicator.length) {
        result.add(dailyIndicator[dayIdx]);
      } else if (dailyIndicator.isNotEmpty) {
        // 索引超出范围时使用最后一个有效值
        result.add(dailyIndicator.last);
      }
    }

    return result;
  }

  /// VolumeData列表的取点
  List<VolumeData> _pickLastValueOfPeriodVolumes(
    List<VolumeData> dailyVolumes,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyVolumes;
    if (dailyVolumes.isEmpty) return [];

    // [Debug] 日志检查聚合逻辑
    // ignore: avoid_print
    if (tf != KlineTimeframe.day) {
      print(
          '[PeriodKlineBuilder] _pickLastValueOfPeriodVolumes: tf=$tf, daily.length=${daily.length}, display.length=${display.length}, dailyVolumes.length=${dailyVolumes.length}');
    }

    final result = <VolumeData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      // 推进dayIdx到periodEnd对应的日线索引
      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyVolumes.length) {
        result.add(dailyVolumes[dayIdx]);
      } else if (dailyVolumes.isNotEmpty) {
        result.add(dailyVolumes.last);
      }

      // [Debug] 每10个输出一次日志
      if (i % 10 == 0 || i == display.length - 1) {
        // ignore: avoid_print
        print(
            '[PeriodKlineBuilder] Volumes[$i]: displayDate=${display[i].dateTime}, dayIdx=$dayIdx, dailyDate=${dayIdx < daily.length ? daily[dayIdx].dateTime : "N/A"}');
      }
    }

    // [Debug] 日志检查结果
    // ignore: avoid_print
    if (tf != KlineTimeframe.day) {
      print('[PeriodKlineBuilder] Volumes: result.length=${result.length}');
    }

    return result;
  }

  /// MACD数据的取点
  List<MacdData> _pickLastValueOfPeriodMacd(
    List<MacdData> dailyMacd,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyMacd;
    if (dailyMacd.isEmpty) return [];

    final result = <MacdData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyMacd.length) {
        result.add(dailyMacd[dayIdx]);
      } else if (dailyMacd.isNotEmpty) {
        result.add(dailyMacd.last);
      }
    }

    return result;
  }

  /// KDJ数据的取点
  List<KdjData> _pickLastValueOfPeriodKdj(
    List<KdjData> dailyKdj,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyKdj;
    if (dailyKdj.isEmpty) return [];

    final result = <KdjData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyKdj.length) {
        result.add(dailyKdj[dayIdx]);
      } else if (dailyKdj.isNotEmpty) {
        result.add(dailyKdj.last);
      }
    }

    return result;
  }

  /// BOLL数据的取点
  List<BollData> _pickLastValueOfPeriodBoll(
    List<BollData> dailyBoll,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyBoll;
    if (dailyBoll.isEmpty) return [];

    final result = <BollData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyBoll.length) {
        result.add(dailyBoll[dayIdx]);
      } else if (dailyBoll.isNotEmpty) {
        result.add(dailyBoll.last);
      }
    }

    return result;
  }

  /// DMI数据的取点
  List<DmiData> _pickLastValueOfPeriodDmi(
    List<DmiData> dailyDmi,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyDmi;
    if (dailyDmi.isEmpty) return [];

    final result = <DmiData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyDmi.length) {
        result.add(dailyDmi[dayIdx]);
      } else if (dailyDmi.isNotEmpty) {
        result.add(dailyDmi.last);
      }
    }

    return result;
  }

  /// DMA数据的取点
  List<DmaData> _pickLastValueOfPeriodDma(
    List<DmaData> dailyDma,
    List<KlineModel> daily,
    List<KlineModel> display,
    KlineTimeframe tf,
  ) {
    if (tf == KlineTimeframe.day) return dailyDma;
    if (dailyDma.isEmpty) return [];

    final result = <DmaData>[];
    int dayIdx = 0;

    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);

      while (dayIdx + 1 < daily.length &&
          !daily[dayIdx + 1].dateTime.isAfter(periodEnd)) {
        dayIdx++;
      }

      if (dayIdx < dailyDma.length) {
        result.add(dailyDma[dayIdx]);
      } else if (dailyDma.isNotEmpty) {
        result.add(dailyDma.last);
      }
    }

    return result;
  }

  /// 空状态
  DisplayKlineState _emptyState() {
    final now = DateTime.now();
    return DisplayKlineState(
      displayKlineData: const [],
      displayTradePoints: const [],
      displayMa5: const [],
      displayMa10: const [],
      displayMa30: const [],
      displayVolumes: const [],
      displayMacd: const [],
      displayKdj: const [],
      displayRsi: const [],
      displayBoll: const [],
      displayDmi: const [],
      displayCci: const [],
      displayWr: const [],
      displayObv: const [],
      displayDma: const [],
      displayBbi: const [],
      currentDisplayIndex: 0,
      effectiveVisibleKlineCount: AppConstants.defaultVisibleKlineCount,
      effectiveVisibleStartIndex: 0,
      visibleStartDate: now,
      visibleEndDate: now,
      currentDayIndex: 0,
      // [性能优化] 空状态的数据长度为0
      totalDataLength: 0,
    );
  }
}
