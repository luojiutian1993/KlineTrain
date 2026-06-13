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

    // 5. 可视窗口自适应（使用传入的 visibleKlineCount，支持缩放）
    // [Fix] 缩放时：始终从 currentDisplayIndex 计算，保持 currentDayIndex 在最右
    // [Fix] 滑动时：如果传入了 visibleStartIndexOverride，使用它而非重新计算
    final effectiveVisibleKlineCount = math.min(
      visibleKlineCount,
      displayKlineData.length,
    );
    int effectiveVisibleStartIndex;
    if (visibleStartIndexOverride != null) {
      // 滑动操作：使用传入的起始索引，保持用户滑动位置
      effectiveVisibleStartIndex = visibleStartIndexOverride.clamp(
        0,
        math.max(0, displayKlineData.length - effectiveVisibleKlineCount),
      );
    } else {
      // 缩放操作：从 currentDisplayIndex 计算，保持 currentDayIndex 在最右
      effectiveVisibleStartIndex = math.max(
        0,
        currentDisplayIndex - effectiveVisibleKlineCount + 1,
      );
    }

    return DisplayKlineState(
      displayKlineData: displayKlineData,
      displayTradePoints: displayTradePoints,
      displayMa5: displayMa5,
      displayMa10: displayMa10,
      displayMa30: displayMa30,
      displayVolumes: displayVolumes,
      displayMacd: displayMacd,
      displayKdj: displayKdj,
      displayRsi: displayRsi,
      displayBoll: displayBoll,
      displayDmi: displayDmi,
      displayCci: displayCci,
      displayWr: displayWr,
      displayObv: displayObv,
      displayDma: displayDma,
      displayBbi: displayBbi,
      currentDisplayIndex: currentDisplayIndex,
      effectiveVisibleKlineCount: effectiveVisibleKlineCount,
      effectiveVisibleStartIndex: effectiveVisibleStartIndex,
      // [Bug-Fix] 使用 displayKlineData 而非 allKlineData
      // effectiveVisibleStartIndex 是周期K线索引，不是日线索引
      visibleStartDate: displayKlineData[effectiveVisibleStartIndex].dateTime,
      visibleEndDate: displayKlineData[math.min(
              effectiveVisibleStartIndex + effectiveVisibleKlineCount - 1,
              displayKlineData.length - 1)]
          .dateTime,
      currentDayIndex: currentDayIndex,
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

    // 找到dayDate所属的display K线
    for (int i = 0; i < display.length; i++) {
      final periodEnd = _getPeriodEndDate(display[i].dateTime, tf);
      if (!dayDate.isAfter(periodEnd)) {
        return i;
      }
    }

    return display.length - 1;
  }

  /// 获取指定周期类型的结束日期
  DateTime _getPeriodEndDate(DateTime periodStart, KlineTimeframe tf) {
    switch (tf) {
      case KlineTimeframe.day:
        return periodStart;
      case KlineTimeframe.week:
        // 周结束于周日
        return periodStart.add(const Duration(days: 6));
      case KlineTimeframe.month:
        // 月结束于当月最后一天
        return DateTime(periodStart.year, periodStart.month + 1, 0);
      case KlineTimeframe.quarter:
        // 季度结束于当季最后一天
        final quarterEndMonth = ((periodStart.month - 1) ~/ 3 + 1) * 3;
        return DateTime(periodStart.year, quarterEndMonth + 1, 0);
      case KlineTimeframe.year:
        // 年结束于12月31日
        return DateTime(periodStart.year, 12, 31);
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
    );
  }
}
