# 多周期 K 线切换 — 技术方案

> **关联文档**:
> - 需求文档：[实战模块_多周期K线切换_需求.md](./实战模块_多周期K线切换_需求.md)
> **版本**: v1.5
> **创建日期**: 2026-06-12
> **最后更新**: 2026-06-14
> **状态**: 📝 待评审

---

## 1. 设计概要

**功能描述**：在实战页 K 线图正上方新增 5 选项（日/周/月/季/年）周期选择器，切换时对预加载的 483 天日线数据**前端内存聚合**重绘 K 线主图层与 5 类联动元素（开盘价虚线，成本价虚线、买卖点，主图 MA5/10/30、副图指标），但**不改变**"下一步"按日推进的训练进度、不动数据库/DAO/选股池。

**v1.3 核心变更**：明确周月季年线**动态显示逻辑**，确保：
1. **当前周期动态显示**：未完成周期根据当天日线数据实时更新
2. **指标实时同步**：成交量、MACD 等指标实时更新
3. **历史周期凝固**：已完成的历史周期不再变化
4. **虚线按日定位**：虚线基于 currentDayIndex 定位到对应周期柱

**v1.2 核心变更**：修复日线与周月季年线**索引错位**问题，确保：
1. **数据精确对应**：周月季年线与日线基于完全相同的日线数据源
2. **可视化同步**：无论日线还是周月季年线，无论左移/右移/训练推进，显示的日期范围必须一致
3. **日期匹配而非索引匹配**：根据日期范围计算周期 K 线对应的显示范围

**影响范围**：
- `lib/features/battle/models/battle_state.dart`（新增 `klineTimeframe` 字段、衍生 getter）
- `lib/features/battle/providers/battle_provider.dart`（新增 `setKlineTimeframe` 方法）
- `lib/features/battle/services/period_aggregator.dart`（**新建**：5 周期聚合纯函数工具）
- `lib/features/battle/services/period_kline_builder.dart`（**新建**：聚合 K 线 + 指标取点 + 买卖点映射 + **可视化范围同步**）
- `lib/features/battle/services/period_aggregator_cache.dart`（**新建**：按 symbol 的内存缓存）
- `lib/features/battle/widgets/period_selector.dart`（**新建**：下拉选择器组件）
- `lib/features/battle/battle_screen.dart`（K 线图上方插入 PeriodSelector）
- `lib/features/battle/providers/battle_view_controller.dart`（可视窗口自适应）
- `lib/features/training/widgets/kline_chart.dart`（接收 displayKlineData，可选接收 timeframe 用于 X 轴格式化）
- `lib/shared/constants/app_constants.dart`（新增 `KlineTimeframe` 枚举、`minVisibleKlineCount`、`klineTimeframeXLabels`）

**技术难点**：
1. **5 周期聚合正确性**：自然周/月/季/年边界计算（春节单周、跨年、跨月）
2. **指标取点一致性**：MA/MACD 等指标始终基于日线 close 计算，周K线位置取"该周最后交易日"指标值
3. **可视化范围精确同步**：根据日线日期范围计算周期 K 线对应的显示范围（**v1.2 新增核心难点**）
4. **currentDayIndex 联动定位**：基于日线索引 → 所属周期 K 线索引的无缝换算
5. **换股/Tab 切换/复盘的缓存与状态一致性**
6. **上证数据日期匹配**：上证与股票 K 线使用相同日期匹配逻辑（**v1.2 新增**）

**外部依赖**：无（纯前端，0 个新包，0 个 API 变更）

---

## 2. 架构概览

### 2.1 分层设计

```
┌─────────────────────────────────────────────────────────────────┐
│              BattleScreen (UI层，battle_screen.dart)              │
│   - K 线图正上方插入 PeriodSelector                              │
│   - ConsumerWidget 监听 battleProvider.klineTimeframe            │
│   - 传入 displayKlineData + 衍生数据给 KlineChart               │
└─────────────────────────────────────────────────────────────────┘
                              │ watch / read
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│       BattleProvider (Riverpod StateNotifier)                    │
│   - 新增 klineTimeframe: KlineTimeframe                          │
│   - 新增 setKlineTimeframe(KlineTimeframe tf)                    │
│   - 暴露衍生 Provider: displayKlineDataProvider                  │
└─────────────────────────────────────────────────────────────────┘
                              │ use
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│           Service 层（4 个新组件 + 1 个新缓存）                    │
│                                                                  │
│  ┌────────────────────┐  ┌────────────────────┐                │
│  │ PeriodAggregator   │  │ PeriodKlineBuilder │                │
│  │ (纯函数)           │  │ (聚合 + 取点 + 映射 + 范围同步) │                │
│  │  - aggregateWeek   │  │  - build display   │                │
│  │  - aggregateMonth  │  │  - _computeDisplayRange │                │
│  │  - aggregateQuarter│  │  - map tradePoints │                │
│  │  - aggregateYear   │  │  - 取点 indicators  │                │
│  └────────────────────┘  └────────────────────┘                │
│           │                        │                            │
│           ▼                        ▼                            │
│  ┌──────────────────────────────────────────┐                  │
│  │   PeriodAggregatorCache (Map<symbol, ...>)│                  │
│  │   - 5 周期 × 1 数组 = 5 条缓存            │                  │
│  │   - 换股时 clear(symbol)                  │                  │
│  └──────────────────────────────────────────┘                  │
└─────────────────────────────────────────────────────────────────┘
                              │ 依赖
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  现有 IndicatorCalculator + KlineRepository (data 层，零改动)    │
│  - 11 个指标预计算按日线（不变）                                  │
│  - KlineRepository.fetchKlineData (不变)                          │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 关键数据流向

#### 流程A：用户切换周期

```mermaid
sequenceDiagram
    participant U as User
    participant PS as PeriodSelector
    participant BP as BattleProvider
    participant DKB as PeriodKlineBuilder
    participant PAC as PeriodAggregatorCache
    participant KC as KlineChart

    U->>PS: 点击"周"
    PS->>BP: setKlineTimeframe(week)
    BP->>BP: state.klineTimeframe = week
    BP-->>DKB: 触发 build(week)
    DKB->>PAC: getOrCompute(symbol, week, allKlineData)
    PAC->>PAC: 检查缓存
    alt 缓存命中
        PAC-->>DKB: 返回缓存的周K线数组
    else 缓存未命中
        PAC->>DKB: 调 PeriodAggregator.aggregateWeek
        DKB-->>PAC: 周K线数组
        PAC->>PAC: 缓存
        PAC-->>DKB: 返回
    end
    DKB->>DKB: _computeDisplayRange(日线日期范围 → 周线显示范围)
    DKB->>DKB: 取点指标 + 映射买卖点
    DKB-->>BP: displayState
    BP-->>KC: 通知 rebuild
    KC->>KC: 重新渲染
```

#### 流程B：日线索引 vs 日期范围（v1.2 核心变更）

```mermaid
flowchart TB
    A[日线 visibleStartIndex=250] --> B[计算日线日期范围]
    B --> C{日线日期范围}
    C -->|start=2023-01-15| D[end=2023-05-20]
    D --> E{计算周期K线显示范围}
    
    E -->|周线| F[包含2023-01-15的周<br/>到包含2023-05-20的周]
    E -->|月线| G[2023-01月 ~ 2023-05月]
    E -->|季线| H[2023-Q1 ~ 2023-Q2]
    E -->|年线| I[2023年]
    
    F --> J[周线 visibleStartIndex]
    G --> J
    H --> J
    I --> J
    
    J --> K[K线图渲染]
    
    L[旧方案: visibleStartIndex=250 → 周线索引=250 ❌] --> M[错误: 日线索引≠周线索引]
    N[新方案: 日期范围匹配 ✅] --> O[日线显示2023-01-15~2023-05-20<br/>周线也显示2023-01-15~2023-05-20]
```

---

## 3. 数据库设计

本次**无数据库变更**。

- ❌ 不修改 `kline_data` 表的 `period` 字段（不增加 `quarter` 值）
- ❌ 不新增表
- ❌ 不修改 DAO
- 现有 REQ-PERIOD-001~004 的 SQL 聚合方法**保持代码存在但本次不调用**（兜底，未来可复用）

→ AC-022, AC-024

---

## 4. API 设计

本次**无 API 变更**（不调用任何新接口，不修改现有接口）。

---

## 5. 核心逻辑

### 5.1 `KlineTimeframe` 枚举

**位置**：`lib/shared/constants/app_constants.dart`

```dart
/// K 线粒度周期（多周期切换）
/// 与 existing selectedPeriod（MACD 周期参数）严格区分
enum KlineTimeframe {
  day('日', 'day'),
  week('周', 'week'),
  month('月', 'month'),
  quarter('季', 'quarter'),
  year('年', 'year');

  final String label;       // UI 显示
  final String value;       // 内部 value
  const KlineTimeframe(this.label, this.value);

  /// X 轴刻度格式
  /// 日: yyyy-MM-dd  周: yyyy-'W'ww  月: yyyy-MM  季: yyyy-Qn  年: yyyy
  String get xAxisFormat { ... }
}
```

→ AC-001, AC-002, AC-004, AC-022

### 5.2 `PeriodAggregator` 纯函数

**位置**：`lib/features/battle/services/period_aggregator.dart`

**职责**：将 483 条日线数据按"自然周/月/季/年"聚合为更粗粒度的 K 线数组。

**接口**：
```dart
class PeriodAggregator {
  /// 聚合周线（自然周，周一至周日）
  /// 规则：开=周内第一个交易日开，收=周内最后交易日收，
  ///       高=周内 max(high)，低=周内 min(low)，量=周内累计
  static List<KlineModel> aggregateWeek(List<KlineModel> dailyData);

  /// 聚合月线（自然月，1日-末日）
  static List<KlineModel> aggregateMonth(List<KlineModel> dailyData);

  /// 聚合季线（1-3月/4-6月/7-9月/10-12月）
  static List<KlineModel> aggregateQuarter(List<KlineModel> dailyData);

  /// 聚积年线（1-12月）
  static List<KlineModel> aggregateYear(List<KlineModel> dailyData);

  /// 统一入口
  static List<KlineModel> aggregate(
    List<KlineModel> dailyData,
    KlineTimeframe tf,
  ) {
    switch (tf) {
      case KlineTimeframe.day:    return dailyData; // 透传，不复制
      case KlineTimeframe.week:   return aggregateWeek(dailyData);
      case KlineTimeframe.month:  return aggregateMonth(dailyData);
      case KlineTimeframe.quarter:return aggregateQuarter(dailyData);
      case KlineTimeframe.year:   return aggregateYear(dailyData);
    }
  }
}
```

**核心算法**（以周线为例）：
```dart
static List<KlineModel> aggregateWeek(List<KlineModel> daily) {
  if (daily.isEmpty) return const [];
  final result = <KlineModel>[];
  int weekStart = 0;
  for (int i = 1; i <= daily.length; i++) {
    // 按"是否同一自然周"分组
    final isWeekBoundary = i == daily.length ||
        !_isSameWeek(daily[i].date, daily[i - 1].date);
    if (isWeekBoundary) {
      // 聚合 [weekStart, i) 区间
      result.add(_aggregateRange(daily, weekStart, i));
      weekStart = i;
    }
  }
  return result;
}

/// 判断两个 DateTime 是否在同一自然周（周一为周首日）
static bool _isSameWeek(DateTime a, DateTime b) {
  // 中国 A 股: 周一为周首日，周日为周末日
  // 注意：周末两天本身不会有日线数据
  // 所以判断"周首日是否相同"即可
  return _weekStart(a) == _weekStart(b);
}

static DateTime _weekStart(DateTime d) {
  final daysFromMonday = (d.weekday - DateTime.monday) % 7;
  return DateTime(d.year, d.month, d.day).subtract(Duration(days: daysFromMonday));
}

/// 区间聚合：[start, end) → 1 根 K 线
static KlineModel _aggregateRange(
  List<KlineModel> daily, int start, int end,
) {
  final slice = daily.sublist(start, end);
  return KlineModel(
    symbol: slice.first.symbol,
    timestamp: slice.first.timestamp,           // 用周期首日
    open: slice.first.open,                     // 周期内第一个交易日开盘价
    high: slice.map((k) => k.high).reduce(max), // 周期内 max(high)
    low:  slice.map((k) => k.low).reduce(min),  // 周期内 min(low)
    close: slice.last.close,                    // 周期内最后一个交易日收盘价
    volume: slice.fold(0.0, (s, k) => s + k.volume),  // 周期内累计
    turnover: slice.fold(0.0, (s, k) => s + k.turnover),
  );
}
```

**复杂度**：O(N)，N=483，单次聚合 < 5ms。

**单交易日特殊处理（BR-015）**：当 `start+1 == end`（区间内只有 1 根日线），算法天然得到 open=close=high=low=O/H/L/C，K 线渲染为横线（已有处理，无需额外代码）。

→ AC-003, AC-004, AC-006, AC-016, AC-023, BR-002~BR-006, BR-015

### 5.3 `PeriodAggregatorCache` 内存缓存

**位置**：`lib/features/battle/services/period_aggregator_cache.dart`

**职责**：避免同一股票的同一周期数据重复聚合。

**数据结构**：
```dart
class PeriodAggregatorCache {
  /// key: symbol, value: 4 个新周期（周/月/季/年）的聚合结果
  /// 日线不缓存（直接从 allKlineData 透传）
  final Map<String, Map<KlineTimeframe, List<KlineModel>>> _cache = {};

  /// 获取或计算
  List<KlineModel> getOrCompute(
    String symbol,
    KlineTimeframe tf,
    List<KlineModel> allDailyData,
  ) {
    if (tf == KlineTimeframe.day) return allDailyData; // 透传

    final symbolCache = _cache[symbol];
    if (symbolCache != null && symbolCache.containsKey(tf)) {
      return symbolCache[tf]!;
    }

    final aggregated = PeriodAggregator.aggregate(allDailyData, tf);
    _cache.putIfAbsent(symbol, () => {})[tf] = aggregated;
    return aggregated;
  }

  /// 换股时清空某股票缓存
  void clear(String symbol) {
    _cache.remove(symbol);
  }

  /// 清空全部（debug 用）
  void clearAll() {
    _cache.clear();
  }
}
```

**缓存大小估算**：483 天 → 周 100 + 月 16 + 季 5 + 年 2 = 123 条 × KlineModel ≈ 4KB/股票。20 只候选池 × 4KB = 80KB。可放心放内存。

**生命周期**：单例 + 与 Provider 同生命周期（`final _cache = PeriodAggregatorCache()`）。换股时由 BattleProvider 显式调用 `clear(symbol)`。

→ AC-012, AC-020

### 5.4 `PeriodKlineBuilder` 聚合 + 指标取点 + **可视化范围同步**（v1.2 核心变更）

**位置**：`lib/features/battle/services/period_kline_builder.dart`

**v1.2 核心变更**：修复日线与周月季年线**索引错位**问题。关键变更：
1. 添加 `_computeDisplayRange` 方法，根据日线日期范围计算周期 K 线对应的显示范围
2. `effectiveVisibleStartIndex` 使用日期匹配而非索引匹配

**输入**：
- `List<KlineModel> allKlineData`（日线）
- `List<TradePoint> tradePoints`（买卖点，dayIndex 基于日线）
- `List<...> precomputedXxx`（11 个指标预计算，按日线索引）
- `int currentDayIndex`（日线索引）
- `KlineTimeframe tf`
- `int? visibleStartIndexOverride`（滑动时传入日线的 visibleStartIndex）
- `int visibleKlineCount`（当前可视窗口大小）

**输出**：`DisplayKlineState`
```dart
class DisplayKlineState {
  final List<KlineModel> displayKlineData;      // 聚合后的 K 线
  final List<TradePoint> displayTradePoints;    // 买卖点（dayIndex 改为 displayIndex）
  final List<double> displayMa5;                // 周/月K线位置取该周期最后交易日 MA5
  final List<double> displayMa10;
  final List<double> displayMa30;
  final List<VolumeData> displayVolumes;
  final List<MacdData> displayMacd;
  final List<KdjData> displayKdj;
  final List<double> displayRsi;
  final List<BollData> displayBoll;
  final List<DmiData> displayDmi;
  final List<double> displayCci;
  final List<double> displayWr;
  final List<double> displayObv;
  final List<DmaData> displayDma;
  final List<double> displayBbi;
  final int currentDisplayIndex;                // currentDayIndex → display 索引
  final int effectiveVisibleKlineCount;         // 自适应后实际窗口
  final int effectiveVisibleStartIndex;         // 联动计算后的窗口起点（v1.2 基于日期匹配）
  final DateTime visibleStartDate;              // v1.2 新增：可视窗口起始日期
  final DateTime visibleEndDate;                // v1.2 新增：可视窗口结束日期
}
```

**核心方法**：

```dart
DisplayKlineState build({
  required List<KlineModel> allKlineData,
  required List<TradePoint> tradePoints,
  required List<...> precomputedXxx, // 11 个指标
  required int currentDayIndex,
  required KlineTimeframe tf,
  int? visibleStartIndexOverride,    // v1.2 新增：滑动时传入
  required int visibleKlineCount,
}) {
  // 1. 聚合 K 线
  final displayKlineData = _cache.getOrCompute(
    allKlineData.first.symbol, tf, allKlineData,
  );

  // 2. currentDayIndex → displayIndex
  final currentDisplayIndex = _mapDayIndexToDisplayIndex(
    currentDayIndex, allKlineData, displayKlineData, tf,
  );

  // 3. 买卖点 dayIndex → displayIndex
  final displayTradePoints = tradePoints
      .map((tp) => tp.copyWith(
            dayIndex: _mapDayIndexToDisplayIndex(
              tp.dayIndex, allKlineData, displayKlineData, tf,
            ),
          ))
      .toList();

  // 4. 11 个指标取点（关键：取该周期最后交易日的指标值）
  final displayMa5 = _pickLastValueOfPeriod(
    precomputedMa5, allKlineData, displayKlineData, tf,
  );
  // ... 其他 10 个指标同理

  // 5. v1.2 可视化范围精确同步（核心变更）
  //    根据日线日期范围计算周期K线对应的显示范围
  final (effectiveVisibleStartIndex, effectiveVisibleKlineCount, visibleStartDate, visibleEndDate) =
      _computeDisplayRange(
        daily: allKlineData,
        display: displayKlineData,
        tf: tf,
        visibleStartIndexOverride: visibleStartIndexOverride,
        visibleKlineCount: visibleKlineCount,
      );

  return DisplayKlineState(
    displayKlineData: displayKlineData,
    displayTradePoints: displayTradePoints,
    displayMa5: displayMa5,
    // ... 其他字段
    currentDisplayIndex: currentDisplayIndex,
    effectiveVisibleKlineCount: effectiveVisibleKlineCount,
    effectiveVisibleStartIndex: effectiveVisibleStartIndex,
    visibleStartDate: visibleStartDate,     // v1.2 新增
    visibleEndDate: visibleEndDate,         // v1.2 新增
  );
}
```

**v1.2 核心方法：`_computeDisplayRange`（可视化范围精确同步）**

```dart
/// 根据日线日期范围计算周期 K 线对应的显示范围
///
/// 关键：日线索引 ≠ 周期K线索引，必须根据日期匹配
/// 例：日线 visibleStartIndex=250（2023-01-15）
///     周线应显示：包含2023-01-15的那一周 ~ 包含对应结束日期的那一周
///
/// 返回：(startIndex, count, startDate, endDate)
(int, int, DateTime, DateTime) _computeDisplayRange({
  required List<KlineModel> daily,
  required List<KlineModel> display,
  required KlineTimeframe tf,
  int? visibleStartIndexOverride,
  required int visibleKlineCount,
}) {
  // 1. 确定日线可视窗口的起始索引
  //    优先使用 visibleStartIndexOverride（滑动时传入），否则从 currentDayIndex 反推
  final effectiveStartIndex = visibleStartIndexOverride ??
      math.max(0, currentDayIndex - visibleKlineCount + 1);

  // 2. 计算日线可视窗口的日期范围
  final dailyStartDate = daily[effectiveStartIndex].date;
  final dailyEndIndex = math.min(
    effectiveStartIndex + visibleKlineCount - 1,
    daily.length - 1,
  );
  final dailyEndDate = daily[dailyEndIndex].date;

  // 3. 根据日期范围计算周期K线对应的显示范围
  //    找到包含 dailyStartDate 的第一根周期K线
  int displayStartIndex = 0;
  for (int i = 0; i < display.length; i++) {
    final periodStart = display[i].date;
    final periodEnd = _getPeriodEndDate(periodStart, tf);
    if (!dailyStartDate.isAfter(periodEnd)) {
      displayStartIndex = i;
      break;
    }
  }

  // 4. 找到包含 dailyEndDate 的最后一根周期K线
  int displayEndIndex = display.length - 1;
  for (int i = 0; i < display.length; i++) {
    final periodEnd = _getPeriodEndDate(display[i].date, tf);
    if (!dailyEndDate.isAfter(periodEnd)) {
      displayEndIndex = i;
    }
  }

  final displayCount = math.max(1, displayEndIndex - displayStartIndex + 1);

  return (
    displayStartIndex,
    displayCount,
    dailyStartDate,
    dailyEndDate,
  );
}

/// 获取周期结束日期
DateTime _getPeriodEndDate(DateTime periodStart, KlineTimeframe tf) {
  switch (tf) {
    case KlineTimeframe.day:
      return periodStart;
    case KlineTimeframe.week:
      // 周日
      return periodStart.add(Duration(days: 6 - (periodStart.weekday - DateTime.monday) % 7));
    case KlineTimeframe.month:
      // 月末日
      return DateTime(periodStart.year, periodStart.month + 1, 0);
    case KlineTimeframe.quarter:
      // 季度末月最后一天
      final quarterEndMonth = ((periodStart.month - 1) ~/ 3 + 1) * 3;
      return DateTime(periodStart.year, quarterEndMonth + 1, 0);
    case KlineTimeframe.year:
      // 年末
      return DateTime(periodStart.year, 12, 31);
  }
}
```

**旧方案 vs 新方案对比**：

| 场景 | 旧方案（错误） | 新方案（v1.2 正确） |
|------|---------------|------------------|
| 日线 visibleStartIndex=250 | 周线 visibleStartIndex=250 ❌ | 周线显示包含250对应日期的那一周 ✅ |
| 左滑到最早日期 | 周线索引=0，但日期不对应 ❌ | 周线显示到相同最早日期 ✅ |
| 切换周期 | 直接用日线索引映射 ❌ | 根据日期范围计算 ✅ |

→ AC-033, AC-034, AC-035, AC-036, AC-037, BR-021, BR-022

### 5.5 指标严格对齐（v1.2 新增）

**v1.2 新增要求**：成交量、MACD、KDJ 等指标在各周期下与 K 线严格对齐。

```dart
/// 成交量与 K 线严格对齐
/// 每个成交量柱对应一根周期K线
List<VolumeData> _buildDisplayVolumes({
  required List<KlineModel> daily,
  required List<KlineModel> display,
  required KlineTimeframe tf,
}) {
  if (tf == KlineTimeframe.day) {
    return _buildVolumesFromDaily(daily);
  }
  
  final result = <VolumeData>[];
  int dayIdx = 0;
  for (int i = 0; i < display.length; i++) {
    final periodEnd = _getPeriodEndDate(display[i].date, tf);
    double totalVolume = 0;
    double totalTurnover = 0;
    
    // 累计周期内的成交量
    while (dayIdx < daily.length &&
        !daily[dayIdx].date.isAfter(periodEnd)) {
      totalVolume += daily[dayIdx].volume;
      totalTurnover += daily[dayIdx].turnover;
      dayIdx++;
    }
    
    result.add(VolumeData(
      volume: totalVolume,
      turnover: totalTurnover,
      date: display[i].date,
    ));
  }
  return result;
}

/// MACD 与 K 线严格对齐
/// 每个 MACD 柱对应一根周期K线
List<MacdData> _buildDisplayMacd({
  required List<MacdData> dailyMacd,
  required List<KlineModel> daily,
  required List<KlineModel> display,
  required KlineTimeframe tf,
}) {
  if (tf == KlineTimeframe.day) return dailyMacd;
  
  final result = <MacdData>[];
  int dayIdx = 0;
  for (int i = 0; i < display.length; i++) {
    final periodEnd = _getPeriodEndDate(display[i].date, tf);
    
    // 推进 dayIdx 到 periodEnd 对应的日线索引
    while (dayIdx + 1 < daily.length &&
        !daily[dayIdx + 1].date.isAfter(periodEnd)) {
      dayIdx++;
    }
    
    if (dayIdx < dailyMacd.length) {
      result.add(dailyMacd[dayIdx]);
    }
  }
  return result;
}
```

→ AC-038, AC-039, BR-023

### 5.6 开盘价虚线 / 成本价虚线 / 买卖点的周期联动（BR-025）

**v1.2 核心变更**：开盘价虚线和成本价虚线基于 `currentDayIndex`（日线训练推进位置）定位，而非周期内首交易日。

**开盘价虚线**（AC-007, BR-025）：
- 在周/月/季/年视图下，开盘价虚线显示在**包含 `currentDayIndex` 日线**的周期K线柱上
- 价格取该日线的开盘价：`allKlineData[currentDayIndex].open`
- **不是**：聚合 K 线的 open（周期内第一个交易日开盘价）

**成本价虚线**（AC-008, BR-025）：
- 在周/月/季/年视图下，成本价虚线显示在**包含 `currentDayIndex` 日线**的周期K线柱上
- 价格取当前持仓成本：`state.averageCost`（按日交易记录，跨周期一致）
- **关键**：虚线定位基于 `currentDayIndex` 的日线位置，而非周期K线柱的首交易日

**定位逻辑**（BR-025）：
```dart
/// 获取虚线所在的周期K线柱索引
/// 虚线基于 currentDayIndex（日线推进位置）定位
int get currentDayIndexDisplayColumn(KlineTimeframe tf) {
  return _mapDayIndexToDisplayIndex(currentDayIndex, allKlineData, displayKlineData, tf);
}

/// 开盘价虚线价格
double get currentDayIndexOpenPrice {
  return allKlineData[currentDayIndex].open;
}

/// 成本价虚线价格
double get costPrice {
  return state.averageCost;
}
```

**买卖点位置**（AC-009）：
- 现有 tradePoint 包含 `dayIndex`
- 切周期后：`dayIndex` 改为 `displayIndex`（已在 5.4 步骤 3 完成映射）
- 现有 KlineChart 渲染逻辑"买入从 high 引出、卖出从 low 引出"自动按 displayKlineData 的 high/low 渲染

### 5.7 `BattleState` 新增字段

**位置**：`lib/features/battle/models/battle_state.dart`

```dart
// 新增字段（与现有 selectedPeriod 严格区分）
final KlineTimeframe klineTimeframe;

// 新增衍生 getter
KlineModel? get currentDisplayKline {
  final display = displayKlineData; // 由 PeriodKlineBuilder 提供
  if (display.isEmpty || currentDisplayIndex < 0 ||
      currentDisplayIndex >= display.length) {
    return null;
  }
  return display[currentDisplayIndex];
}

double get currentDisplayOpenPrice {
  return currentDisplayKline?.open ?? 0.0;
}
```

**默认值**：`KlineTimeframe.day`

→ AC-002, AC-014, AC-019, AC-027

### 5.8 `BattleProvider` 新增方法

**位置**：`lib/features/battle/providers/battle_provider.dart`

```dart
/// 切换 K 线粒度周期
/// - 不写数据库
/// - 不触发"换股""条件单""清仓"等业务逻辑
/// - 不改变 currentDayIndex
/// - v1.2: 同步更新上证数据的周期
void setKlineTimeframe(KlineTimeframe tf) {
  if (state.klineTimeframe == tf) return;
  state = state.copyWith(klineTimeframe: tf);
  // 触发 displayKlineDataProvider 重算（通过 watch 实现）
}

/// 换股时清空周期聚合缓存
void _onSymbolChanged(String newSymbol) {
  _periodCache.clear(newSymbol);
}
```

**衍生 Provider**（用 Riverpod Provider 组合）：
```dart
@riverpod
DisplayKlineState displayKlineData(DisplayKlineDataRef ref) {
  final battle = ref.watch(battleProvider);
  final state = battle.state;
  return PeriodKlineBuilder().build(
    allKlineData: state.allKlineData,
    tradePoints: state.tradePoints,
    precomputedMa5: state.precomputedMa5,
    // ... 11 个指标
    currentDayIndex: state.currentDayIndex,
    tf: state.klineTimeframe,
    visibleStartIndexOverride: state.visibleStartIndex,  // v1.2 新增：滑动时传入
    visibleKlineCount: state.visibleKlineCount,
  );
}
```

→ AC-001, AC-002, AC-005, AC-006, AC-012, AC-014, AC-018, AC-019, AC-025, AC-027, BR-011, BR-012, BR-014

### 5.9 可视窗口自适应（AC-015 + BR-008）

```dart
// 现有：visibleKlineCount = 100（默认）
// v1.2: effectiveVisibleKlineCount 由 _computeDisplayRange 计算

// 年线: min(100, 2) = 2
// 季线: min(100, 5) = 5
// 月线: min(100, 16) = 16
// 周线: min(100, 100) = 100
// 日线: min(100, 483) = 100
```

→ AC-015, AC-018, BR-008

### 5.10 上证数据五周期同步（v1.2 新增）

**v1.2 新增要求**：上证指数与股票 K 线使用相同的日期匹配逻辑。

```dart
/// 获取上证数据（按当前周期聚合后的数据）
/// v1.2: 使用与股票K线相同的日期匹配逻辑
List<IndexModel> displayShanghaiIndexData({required DisplayKlineState displayState}) {
  if (!state.showShanghaiIndex) return [];
  
  // 获取日线上证数据
  final shanghaiDailyData = _indexCacheManager.getCachedDataByPeriod('000001.XSHG', 'day');
  if (shanghaiDailyData.isEmpty) return [];

  // 将日线上证数据转换为 KlineModel 格式
  final shanghaiKlineData = shanghaiDailyData.map((i) => KlineModel(
    symbol: i.symbol,
    timestamp: i.timestamp,
    open: i.open,
    high: i.high,
    low: i.low,
    close: i.close,
    volume: i.volume,
    turnover: 0,
  )).toList();

  // 使用 PeriodAggregatorCache 获取聚合后的上证数据
  final aggregated = _periodCache.getOrCompute(
    '000001.XSHG',
    state.klineTimeframe,
    shanghaiKlineData,
  );

  // v1.2 关键：根据日期范围过滤，确保与股票K线对齐
  final startDate = displayState.visibleStartDate;
  final endDate = displayState.visibleEndDate;
  
  return aggregated
      .where((k) => 
          !k.date.isBefore(startDate) && 
          !k.date.isAfter(endDate))
      .map((k) => IndexModel(
            symbol: k.symbol,
            timestamp: k.timestamp,
            open: k.open,
            high: k.high,
            low: k.low,
            close: k.close,
            volume: k.volume,
          ))
      .toList();
}
```

**日期匹配逻辑（BR-024 细化）**：
1. **共享 PeriodAggregatorCache 实例**：上证数据与股票 K 线使用**同一个 `_periodCache` 缓存实例**，确保聚合逻辑完全一致
   ```dart
   // BattleProvider 中
   final _periodCache = PeriodAggregatorCache(); // 单例，上证和股票共用
   ```
2. **使用相同聚合逻辑**：调用 `_periodCache.getOrCompute('000001.XSHG', tf, shanghaiKlineData)`，与股票 K 线调用方式完全相同
3. **日期范围过滤**：根据 `DisplayKlineState.visibleStartDate` 和 `visibleEndDate` 过滤
   ```dart
   return aggregated
       .where((k) => !k.date.isBefore(startDate) && !k.date.isAfter(endDate))
       .toList();
   ```
4. **长度一致性校验**：过滤后的上证数据长度应等于 `displayKlineData.length`，确保 X 轴位置垂直对齐

**流程示意**：
```
股票 K 线: allKlineData → _periodCache.getOrCompute(stock, tf, data) → displayKlineData
                  ↑                                                      ↓
                  └── visibleStartDate/visibleEndDate ──────────────────┘
                                                                  ↑
上证数据: shanghaiKlineData → _periodCache.getOrCompute('000001.XSHG', tf, data)
                                 ↓
                         相同 tf + 相同日期范围过滤 → displayShanghaiIndexData
```

→ AC-040, BR-024

### 5.11 加载状态微提示（AC-021）

**位置**：`battle_screen.dart` 中 K 线图组件上方

```dart
// BattleState 新增字段
final bool isKlineTimeframeLoading;

// BattleProvider.setKlineTimeframe 内：
void setKlineTimeframe(KlineTimeframe tf) {
  if (state.klineTimeframe == tf) return;
  state = state.copyWith(
    klineTimeframe: tf,
    isKlineTimeframeLoading: true,
  );
  // 下一帧异步设置 loading=false
  Future.microtask(() {
    if (mounted) {
      state = state.copyWith(isKlineTimeframeLoading: false);
    }
  });
}
```

→ AC-021

### 5.12 快连点防抖（AC-020）

**位置**：`battle_screen.dart` 中 PeriodSelector 组件

```dart
class PeriodSelector extends ConsumerStatefulWidget { ... }

class _PeriodSelectorState extends ConsumerState<PeriodSelector> {
  Timer? _debounce;

  void _onSelect(KlineTimeframe tf) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      ref.read(battleProvider.notifier).setKlineTimeframe(tf);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
```

→ AC-020

### 5.13 复盘模式兼容（AC-013, AC-017）

**位置**：`battle_screen.dart`

- 复盘模式下 `klineTimeframe` 同样可切换
- PeriodSelector 永远可用（不灰显）
- "下一步"按钮独立禁用（沿用现有 `isReplayMode` 逻辑，不动）

→ AC-013, AC-017

### 5.14 Tab 切换/换股的状态保持（AC-014, AC-019）

**位置**：`BattleProvider`

- `klineTimeframe` 字段作为 state 的一部分被 Riverpod 持久化在内存中
- Tab 切换：IndexedStack 保留 Provider 状态 → `klineTimeframe` 保留
- 换股：`klineTimeframe` 字段不清零（用户选择保留）→ 只需 `_periodCache.clear(newSymbol)` 清聚合缓存

→ AC-014, AC-019, BR-014

### 5.15 PeriodSelector 组件（下拉选择样式）

**位置**：`lib/features/battle/widgets/period_selector.dart`

```dart
class PeriodSelector extends ConsumerWidget {
  const PeriodSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tf = ref.watch(battleProvider.select((s) => s.klineTimeframe));
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButton<KlineTimeframe>(
        value: tf,
        underline: const SizedBox.shrink(),
        items: KlineTimeframe.values.map((option) {
          return DropdownMenuItem(
            value: option,
            child: Text('${option.label}K'),
          );
        }).toList(),
        onChanged: (value) {
          if (value != null) {
            ref.read(battleProvider.notifier).setKlineTimeframe(value);
          }
        },
      ),
    );
  }
}
```

**位置**：`battle_screen.dart` 中 K 线图组件正上方

```dart
Row(
  children: [
    const PeriodSelector(),  // ← 新增
    const ShanghaiIndexToggle(), // 保留原有上证复选框
  ],
)
```

→ AC-001, AC-002

---

## 6. 现有代码改动清单

| 文件路径 | 改动类型 | 改动内容 | 对应 AC |
|---------|---------|---------|---------|
| `lib/shared/constants/app_constants.dart` | 修改 | 新增 `KlineTimeframe` 枚举、`klineTimeframeXLabels` | AC-001, AC-002, AC-022 |
| `lib/features/battle/models/battle_state.dart` | 修改 | 新增 `klineTimeframe` 字段、`isKlineTimeframeLoading` 字段、衍生 getter | AC-002, AC-005, AC-007, AC-014, AC-019, AC-021, AC-027 |
| `lib/features/battle/providers/battle_provider.dart` | 修改 | 新增 `setKlineTimeframe` 方法、`displayShanghaiIndexData` 方法、换股时清缓存、上证数据五周期同步 | AC-001, AC-005, AC-006, AC-012, AC-014, AC-018, AC-019, AC-025, AC-027, AC-030, AC-031, AC-032, AC-040, BR-011, BR-012, BR-014, BR-016~020, BR-024 |
| `lib/features/battle/services/period_aggregator.dart` | **新建** | 5 周期聚合纯函数工具 | AC-003, AC-004, AC-016, AC-023, BR-002~BR-006, BR-015 |
| `lib/features/battle/services/period_aggregator_cache.dart` | **新建** | 按 symbol 的内存缓存 | AC-012, AC-020 |
| `lib/features/battle/services/period_kline_builder.dart` | **新建** | 聚合 K 线 + 指标取点 + 买卖点映射 + 可视化范围同步（v1.2） | AC-005, AC-007, AC-009, AC-010, AC-011, AC-013, AC-015, AC-018, AC-026, AC-027, AC-033~039, BR-007~010, BR-015, BR-021~023 |
| `lib/features/battle/widgets/period_selector.dart` | **新建** | 下拉选择器组件 + 50ms debounce | AC-001, AC-002, AC-020 |
| `lib/features/battle/battle_screen.dart` | 修改 | K 线图正上方插入 PeriodSelector、监听 isKlineTimeframeLoading 显示微提示、保留 ShanghaiIndexToggle | AC-001, AC-021 |
| `lib/features/training/widgets/kline_chart.dart` | **不修改** | 接收 displayKlineData（由 Provider 传入），KLineChart 内部无感知 | - |
| `lib/data/utils/indicator_calculator.dart` | **不修改** | 11 个指标按日线计算（不变） | - |
| `lib/data/repositories/kline_repository.dart` | **不修改** | KlineRepository.fetchKlineData 不变 | - |
| `lib/data/database/daos/kline_dao.dart` | **不修改** | DAO 不动 | - |

---

## 7. 关键技术决策

### 7.1 聚合层放 Service 而非 KLineChart 内部

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. Service 层聚合（采用）** | KLineChart 保持纯渲染职责，职责清晰 | 增加 1 个 Service 类 |
| B. KLineChart 内部聚合 | 调用方改动小 | KLineChart 职责膨胀，违反 SRP |

**决策**：方案 A。理由：符合项目"BattleScreen 拆分重构"后的分层架构（UI → Provider → Service → Data），每个新组件职责单一。

→ AC-001, AC-026

### 7.2 MA/副图指标取点策略

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. 取该周期最后交易日（采用）** | 与 K 线 close 对应，"周期当前时刻"语义清晰 | 周期内剧烈波动时指标可能突变 |
| B. 取该周期内均值 | 曲线平滑 | 丢失"末日"精确信息 |
| C. 跨周期插值 | 视觉最平滑 | 引入新逻辑，无业务价值 |

**决策**：方案 A（用户已确认）。理由：交易复盘时，关心的是"周期收市时指标状态"。

→ AC-010, AC-011, BR-009, BR-010

### 7.3 可视窗口自适应

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. min(100, 实际根数)（采用）** | 季/年视图也能完整显示 | 月/季/年视图下窗口较窄 |
| B. 保持 100 根窗口 | 切周期无视觉变化 | 季/年视图下大部分空白 |
| C. 锁定档位 | 边界清晰 | 不灵活 |

**决策**：方案 A（用户已确认）。理由：年线只有 2 根 K 线，全屏显示可读性最佳。

→ AC-015, AC-018

### 7.4 可视化范围同步策略（v1.2 核心决策）

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. 日期范围匹配（采用）** | 日线与周月季年线显示到相同日期范围 | 实现稍复杂 |
| B. 索引直接映射 | 实现简单 | 日线索引≠周期K线索引，会错位 |

**决策**：方案 A。理由：用户需求明确要求"周月季年线与日线显示到相同的日期范围"，而非索引范围。

→ AC-033, AC-034, AC-035, AC-036, AC-037, BR-021, BR-022

### 7.5 状态字段命名

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. klineTimeframe（采用）** | 语义明确，与现有 selectedPeriod 严格区分 | 多 1 个字段 |
| B. chartGranularity | 同样清晰 | 与现有 string 风格不一致 |
| C. 复用 period 字段 | 最简 | 语义模糊 |

**决策**：方案 A（用户已确认）。理由：避免与现有 `selectedPeriod`（MACD 周期参数）冲突。

→ AC-002, BR-014

### 7.6 缓存粒度

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. 按 symbol + 4 周期（采用）** | 换股时精准清空 | 内存占用稍大 |
| B. 全局 4 周期 | 实现最简 | 换股时数据错乱 |
| C. 不缓存 | 代码最简 | 切周期每次都聚合，性能差 |

**决策**：方案 A。理由：避免换股后数据错乱，且内存占用可忽略（80KB/候选池）。

→ AC-012, AC-019, AC-020

### 7.7 现有 KLineChart 接口是否需要新增 period 参数

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. 不新增（采用）** | KLineChart 内部零改动 | 上层需要做更多映射 |
| B. 新增 `period` 参数 | 调用方直观 | KLineChart 需要识别周期做 X 轴格式化 |

**决策**：方案 A。理由：X 轴格式化放在 Provider 层（`klineTimeframeXLabels`）更轻量；KLineChart 只接收 `displayKlineData`，渲染不感知周期。

→ AC-001, AC-012

---

## 8. AC 覆盖总表

| AC 编号 | 验收标准概述 | 实现位置 | 设计点 |
|---------|-------------|----------|--------|
| AC-001 | 周期选择器显示 | `period_selector.dart` + `battle_screen.dart` | §5.15 |
| AC-002 | 默认选中"日" | `BattleState.klineTimeframe = day` | §5.7 |
| AC-003 | 切换至"周" | `PeriodAggregator.aggregateWeek` | §5.2 |
| AC-004 | 切换至"月/季/年" | `PeriodAggregator.aggregateXxx` + X 轴格式化 | §5.1, §5.2 |
| AC-005 | 切周期不影响 currentDayIndex | `_mapDayIndexToDisplayIndex` | §5.4 |
| AC-006 | "下一步"按日推进 | 不修改现有推进逻辑，验证联动 | §5.4, BR-007 |
| AC-007 | 开盘价虚线联动周期 | `currentDisplayOpenPrice` getter | §5.6 |
| AC-008 | 成本价虚线跨周期一致 | `state.averageCost` 跨周期不变 | §5.6 |
| AC-009 | 买卖点位置联动周期 | `displayTradePoints` 映射 | §5.4 |
| AC-010 | MA5 永远是 5 天均线 | `_pickLastValueOfPeriod` | §5.4, BR-009 |
| AC-011 | 副图指标按日线计算+周期取点 | `_pickLastValueOfPeriod` | §5.4, BR-010 |
| AC-012 | 切换无刷新 | Riverpod 自动响应 | §5.8, §5.3 |
| AC-013 | 复盘模式支持周期切换 | 复盘模式不灰显 PeriodSelector | §5.13 |
| AC-014 | 周期选择状态保持 | BattleState 内存保持 | §5.14, BR-014 |
| AC-015 | 年/季视图数据量极少 | `effectiveVisibleKlineCount = min(100, len)` | §5.9 |
| AC-016 | 单周/单月只有 1 个交易日 | `_aggregateRange` 天然处理 | §5.2, BR-015 |
| AC-017 | 复盘 "下一步" 禁用 + 周期可切 | 不动现有 isReplayMode 逻辑 | §5.13 |
| AC-018 | 训练已结束切周期 | `effectiveVisibleKlineCount` | §5.9 |
| AC-019 | 换股后周期选择保留 | BattleState 字段不清零 | §5.14, BR-014 |
| AC-020 | 快连点防抖 | 50ms debounce | §5.12 |
| AC-021 | 切周期加载微提示 | `isKlineTimeframeLoading` | §5.11 |
| AC-022 | 5 选项固定 | `KlineTimeframe.values` | §5.1 |
| AC-023 | 聚合规则严格按自然周期 | `PeriodAggregator` 严格实现 | §5.2, BR-002~BR-006 |
| AC-024 | 切周期不写数据库 | `setKlineTimeframe` 不调任何 DAO | §5.8, BR-011 |
| AC-025 | 切周期不触发业务逻辑 | `setKlineTimeframe` 仅 state 字段更新 | §5.8, BR-012 |
| AC-026 | 5 类元素完整展示 | `PeriodKlineBuilder.build` 输出 | §5.4 |
| AC-027 | 切回原周期不漂移 | currentDayIndex 不变 | §5.4, §5.8, BR-008 |
| AC-028 | 上证数据预加载覆盖五周期 | `IndexDataCacheManager.preloadAllPeriods` | §5.10, BR-016 |
| AC-029 | 上证数据从日线聚合 | `IndexDataCacheManager.aggregateDailyToPeriod` | §5.10, BR-017 |
| AC-030 | 切换周期时上证柱线图同步 | `BattleProvider.setKlineTimeframe` 更新 `shanghaiIndexPeriod` | §5.8, BR-018 |
| AC-031 | 换股后上证数据同步 | `BattleProvider._preloadShanghaiIndexData` | §5.14, BR-019 |
| AC-032 | 上证与股票 K 线垂直对齐 | `displayShanghaiIndexData` 按日期匹配 | §5.10, BR-020 |
| **AC-033** | 初始化显示范围一致 | `_computeDisplayRange` | §5.4 (v1.2) |
| **AC-034** | 左移滑动范围同步 | `_computeDisplayRange` | §5.4 (v1.2) |
| **AC-035** | 日线索引不直接映射为周期索引 | `_computeDisplayRange` 日期匹配 | §5.4 (v1.2) |
| **AC-036** | 滑动时所有周期同步更新 | `_computeDisplayRange` | §5.4 (v1.2) |
| **AC-037** | 训练推进时范围同步扩展 | `_computeDisplayRange` | §5.4 (v1.2) |
| **AC-038** | 成交量与 K 线严格对齐 | `_buildDisplayVolumes` | §5.5 (v1.2) |
| **AC-039** | MACD 与 K 线严格对齐 | `_buildDisplayMacd` | §5.5 (v1.2) |
| **AC-040** | 上证指数与股票 K 线日期对齐 | `displayShanghaiIndexData` 日期过滤 | §5.10 (v1.2) |
| **AC-041** | 开盘价虚线按日线推进位置展示 | `currentDayIndex` 定位到周期K线柱 | §5.6 (v1.2) |
| **AC-042** | 成本价虚线按日线推进位置展示 | `currentDayIndex` 定位到周期K线柱 | §5.6 (v1.2) |
| **AC-043** | 训练推进时虚线跟随移动 | currentDayIndex 变化触发虚线重定位 | §5.6 (v1.2) |

**AC 覆盖率**：43/43 = 100% ✅

---

## 9. 性能与安全

### 9.1 性能估算

| 操作 | 数据量 | 耗时 | 是否阻塞 UI |
|------|--------|------|------------|
| 单次周期聚合 | 483 → 100/16/5/2 | <5ms | 否（同步但极快） |
| 11 指标取点 | 同上 | <2ms | 否 |
| 可视化范围计算 | O(N) 日期匹配 | <2ms | 否 |
| 买卖点映射 | N 个 tradePoints | <1ms | 否 |
| KLineChart 重绘 | displayKlineData.length 根 | <16ms（一帧） | 否 |
| **总耗时** | - | **<25ms** | 否（远低于 200ms 要求） |

→ AC-012, AC-020, AC-021

### 9.2 内存占用

- 缓存：80KB/候选池（4 周期 × 20 股票）
- DisplayKlineState：~30KB/次（K 线 + 11 指标 + 买卖点）
- 不会导致 OOM

### 9.3 安全性

- 0 个新 API、0 个新权限
- 0 个数据库变更
- 不涉及敏感数据

### 9.4 兼容性

- iOS 14+、Android 7+（沿用现有约束）
- 不影响 KLineChart 内部渲染
- 不影响现有 11 个指标的计算（仍按日线）
- 不影响 3 段式数据加载（33+300+150）

→ BR-013

---

## 10. 测试策略

### 10.1 单元测试

| 测试目标 | 用例 |
|---------|------|
| `PeriodAggregator.aggregateWeek` | 输入已知日线 → 验证周 K 线 OHLCV 正确 |
| `PeriodAggregator.aggregateMonth` | 同上，跨月边界 |
| `PeriodAggregator.aggregateQuarter` | 同上，跨季度边界（1-3/4-6/7-9/10-12）|
| `PeriodAggregator.aggregateYear` | 同上，跨年边界 |
| 单周/单月只有 1 根 | 春节极端情况 → K 线开=收=高=低=该日 OHLC |
| `_pickLastValueOfPeriod` | 验证周K线位置 = 该周最后交易日 MA5 |
| `_mapDayIndexToDisplayIndex` | 验证 currentDayIndex 100 → 第 14 根周K线 |
| **`_computeDisplayRange` (v1.2)** | **验证日线 visibleStartIndex=250 → 周线显示到相同日期范围** |
| **`_buildDisplayVolumes` (v1.2)** | **验证成交量柱与周K线严格对齐** |
| **`_buildDisplayMacd` (v1.2)** | **验证 MACD 柱与周K线严格对齐** |

### 10.2 Widget 测试

- PeriodSelector 点击切换、选中态样式、debounce
- BattleScreen 集成测试：切周期 → displayKlineData 更新 → KlineChart 重新渲染

### 10.3 集成测试

- AC-012：连续切周期不卡顿
- AC-013：复盘模式切周期
- AC-019：换股后周期选择保留
- AC-027：切回原周期不漂移
- **AC-033~AC-037 (v1.2)**：可视化范围精确同步验证
- **AC-038~AC-040 (v1.2)**：指标严格对齐验证

---

## 10.4 回归测试策略（核心功能保护）

**⚠️ 重要原则**：在进行任何代码修改前，必须确保以下核心功能不受影响。回归测试必须在每次修改后执行。

### 10.4.1 核心功能回归测试清单

| 优先级 | 核心功能 | 测试用例 | 验证方式 |
|--------|---------|---------|---------|
| **P0** | 上证数据日期精准 | 上证柱线图与股票K线日期完全对齐（同一X轴位置） | 集成测试 T8.3 |
| **P0** | 股票K线数据准确 | 日线数据与原始数据一致，无数据丢失 | 单元测试 |
| **P0** | 上证与股票K线垂直对齐 | 切换周期时上证柱线与股票K线同步更新 | 集成测试 AC-040 |
| **P1** | 日线数据聚合正确 | PeriodAggregator.aggregate 输出的周/月/季/年线数据与预期一致 | 单元测试 T1.1 |
| **P1** | 指标计算正确 | MACD/KDJ/RSI 等指标在所有周期下正确计算 | 单元测试 T2.3, T2.7, T2.8 |
| **P1** | 训练进度推进 | "下一步"按钮按日推进 currentDayIndex，不受周期切换影响 | 集成测试 AC-006 |
| **P2** | 买卖点显示 | 买卖点标记在所有周期下正确显示 | 集成测试 AC-009 |
| **P2** | 成本价计算 | 成本价虚线跨周期一致 | 单元测试 T2.9 |

### 10.4.2 回归测试执行时机

| 阶段 | 执行时机 | 测试范围 |
|------|---------|---------|
| **开发前** | 开始任何代码修改前 | 运行现有单元测试，确保基线通过 |
| **开发中** | 每个任务完成后 | 运行相关单元测试（至少 10 分钟） |
| **开发后** | 功能集成前 | 运行全量单元测试 + Widget 测试（至少 30 分钟） |
| **发布前** | 代码合并前 | 运行全量集成测试 + 回归测试清单（至少 1 小时） |

### 10.4.3 回归测试命令

```bash
# 1. 单元测试（PeriodAggregator 及其相关）
flutter test test/features/battle/services/period_aggregator_test.dart
flutter test test/features/battle/services/period_kline_builder_test.dart

# 2. Widget 测试（PeriodSelector）
flutter test test/features/battle/widgets/period_selector_test.dart

# 3. 集成测试
flutter test integration_test/period_kline_switching_test.dart

# 4. 全量回归测试（每次修改后必跑）
flutter test
```

### 10.4.4 防止破坏已实现功能的检查清单

在提交代码前，必须确认以下检查项全部通过：

```
□ PeriodAggregator.aggregate 返回的周/月/季/年线数据量正确
□ 上证数据与股票K线使用同一个 _periodCache 缓存实例
□ displayShanghaiIndexData() 返回的数据长度 == displayKlineData.length
□ 上证柱线图与股票K线在相同X轴位置渲染
□ currentDayIndex 不受 setKlineTimeframe 影响
□ "下一步"按钮仍按 1 日推进训练进度
□ 现有指标（MACD/KDJ/RSI 等）计算结果未改变
□ 买卖点标记显示位置未改变
□ 成本价虚线价格未改变
□ 现有单元测试全部通过
□ Widget 测试全部通过
□ 集成测试全部通过
```

### 10.4.5 上证数据保护机制

**BR-024 实现的关键点**：
1. **共享缓存实例**：上证和股票使用同一个 `_periodCache` 实例
   ```dart
   // BattleProvider 中
   final _periodCache = PeriodAggregatorCache(); // 单例，上证和股票共用
   ```
2. **相同聚合逻辑**：调用相同方法 `getOrCompute(symbol, tf, data)`
3. **日期过滤**：使用 `visibleStartDate`/`visibleEndDate` 过滤
4. **长度一致性**：过滤后数据长度必须等于 `displayKlineData.length`

**回归测试重点**：
- T8.3：上证与股票K线日期对齐（AC-040）
- T8.2：切换周期时上证同步（AC-030）
- T8.1：上证五周期预加载（AC-028）

---

## 11. 风险与缓解

| 风险 | 影响 | 缓解措施 |
|------|------|---------|
| 单周/单月只有 1 个交易日的极端 case | K 线渲染异常 | `_aggregateRange` 天然处理，AC-016 验证 |
| 现有 KLineChart 不支持空数据 | 年线只有 1-2 根时崩溃 | 测试用例覆盖 |
| 切周期触发 BattleProvider rebuild 导致整页重绘 | 性能 | 用 `ref.watch(battleProvider.select((s) => s.klineTimeframe))` 精确订阅 |
| 换股后 K 线图显示旧股票 | 数据错乱 | 显式调用 `_periodCache.clear(newSymbol)` |
| debounce 50ms 让用户感觉延迟 | UX 不好 | 50ms 是人眼不可感知的延迟，K 线图渲染在下一帧完成 |
| **日线与周月季年线索引错位 (v1.2)** | **显示范围不一致** | **`_computeDisplayRange` 日期匹配算法，AC-033~AC-037 验证** |
| **上证与股票 K 线日期错位 (v1.2)** | **垂直对齐错误** | **`displayShanghaiIndexData` 日期过滤，AC-040 验证** |

---

## 12. 实施步骤

| 阶段 | 内容 | 预计工作量 |
|------|------|-----------|
| P0 | `KlineTimeframe` 枚举 + 常量 | 0.5d |
| P1 | `PeriodAggregator` 纯函数 + 单元测试 | 1d |
| P2 | `PeriodAggregatorCache` 缓存 | 0.5d |
| P3 | `PeriodKlineBuilder` 聚合+取点+映射 + **可视化范围同步 (v1.2)** | 2d |
| P4 | `BattleState` 新增字段 + `BattleProvider` 新增方法 + **上证数据同步 (v1.2)** | 1d |
| P5 | `PeriodSelector` 组件（下拉样式） + debounce | 0.5d |
| P6 | `BattleScreen` 集成 + 加载微提示 + 保留上证复选框 | 0.5d |
| P7 | 集成测试 + Bug 修复 | 1.5d |
| **合计** | - | **7.5d** |

---

## 13. 附录：变更记录

| 日期 | 变更内容 | 原因 |
|------|---------|------|
| 2026-06-14 | **v1.5 更新**：明确周月季年缩小到最小显示全部预加载数据的行为 | 日线缩小行为保持不变，周月季年缩小到最小时 visibleStartIndex=0 |
| 2026-06-13 | **v1.4 实现**：根据本次对话完成代码实现，添加 `_getPeriodDisplayData` 和 `_mapDayIndexToDisplayIndex` 方法实现滑动/缩放时指标同步 | 实现周月季年线滑动/缩放时指标同步功能，修复滑动边界提醒、指标按周期聚合、不显示未来数据等 Bug |
| 2026-06-13 | **v1.3 新增**：明确周月季年线动态显示逻辑，添加 AC-B1-001~AC-B1-009 验收标准覆盖 | 明确当前未完成周期的动态显示、指标实时更新、历史周期凝固等逻辑 |
| 2026-06-13 | **v1.2 补充更新**：新增 §5.6 虚线按日线定位逻辑、BR-025、AC-041~AC-043、回归测试策略（§10.4）、Phase G 实施阶段 | 明确成本线和开盘价虚线按日线推进位置展示，添加回归测试机制保护已实现功能 |
| 2026-06-13 | **v1.2 大版本更新**：新增 `_computeDisplayRange` 日期匹配算法、指标严格对齐方法、上证数据日期过滤 | 修复周月季年线与日线索引错位问题，确保可视化范围精确同步 |
| 2026-06-13 | 更新 AC 覆盖总表，补充 AC-028~AC-032 | 与需求文档 v1.1 版本同步，涵盖上证指数五周期同步功能 |
| 2026-06-12 | 初始版本，完成多周期 K 线切换技术方案 | 基于 REQ-055 需求文档设计 |
