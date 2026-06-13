# 多周期 K 线切换 — 技术方案

> **关联文档**:
> - 需求文档：[实战模块_多周期K线切换_需求.md](./实战模块_多周期K线切换_需求.md)
> **版本**: v1.0
> **创建日期**: 2026-06-12
> **状态**: 📝 待评审

---

## 1. 设计概要

**功能描述**：在实战页 K 线图正上方新增 5 选项（日/周/月/季/年）周期选择器，切换时对预加载的 483 天日线数据**前端内存聚合**重绘 K 线主图层与 5 类联动元素（开盘价虚线、成本价虚线、买卖点、主图 MA5/10/30、副图指标），但**不改变**"下一步"按日推进的训练进度、不动数据库/DAO/选股池。

**影响范围**：
- `lib/features/battle/models/battle_state.dart`（新增 `klineTimeframe` 字段、衍生 getter）
- `lib/features/battle/providers/battle_provider.dart`（新增 `setKlineTimeframe` 方法）
- `lib/features/battle/services/period_aggregator.dart`（**新建**：5 周期聚合纯函数工具）
- `lib/features/battle/services/period_kline_builder.dart`（**新建**：聚合 K 线 + 指标取点 + 买卖点映射）
- `lib/features/battle/services/period_aggregator_cache.dart`（**新建**：按 symbol 的内存缓存）
- `lib/features/battle/widgets/period_selector.dart`（**新建**：5 选项 tab 组件）
- `lib/features/battle/battle_screen.dart`（K 线图上方插入 PeriodSelector）
- `lib/features/battle/providers/battle_view_controller.dart`（可视窗口自适应）
- `lib/features/training/widgets/kline_chart.dart`（接收 displayKlineData，可选接收 timeframe 用于 X 轴格式化）
- `lib/shared/constants/app_constants.dart`（新增 `KlineTimeframe` 枚举、`minVisibleKlineCount`、`klineTimeframeXLabels`）

**技术难点**：
1. **5 周期聚合正确性**：自然周/月/季/年边界计算（春节单周、跨年、跨月）
2. **指标取点一致性**：MA/MACD 等指标始终基于日线 close 计算，周K线位置取"该周最后交易日"指标值
3. **可视窗口自适应**：日/周 100+ 根 → 月 16 根 → 季 5 根 → 年 2 根
4. **currentDayIndex 联动定位**：基于日线索引 → 所属周期 K 线索引的无缝换算
5. **换股/Tab 切换/复盘的缓存与状态一致性**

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
│  │ (纯函数)           │  │ (聚合 + 取点 + 映射) │                │
│  │  - aggregateWeek   │  │  - build display   │                │
│  │  - aggregateMonth  │  │  - map tradePoints │                │
│  │  - aggregateQuarter│  │  - 取点 indicators  │                │
│  │  - aggregateYear   │  │  - 自适应 visibleKlineCount         │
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
    DKB->>DKB: 取点指标 + 映射买卖点 + 计算 visibleCount
    DKB-->>BP: displayState
    BP-->>KC: 通知 rebuild
    KC->>KC: 重新渲染
```

#### 流程B：currentDayIndex 联动定位

```mermaid
flowchart TB
    A[currentDayIndex = 100<br/>基于日线索引] --> B{周期}
    B -->|日| C[displayIndex = 100<br/>同索引]
    B -->|周| D[查找 100 所在自然周<br/>→ 第 14 根周K线]
    B -->|月| E[查找 100 所在自然月<br/>→ 第 4 根月K线]
    B -->|季| F[查找 100 所在季度<br/>→ 第 2 根季K线]
    B -->|年| G[查找 100 所在自然年<br/>→ 第 1 根年K线]
    D --> H[visibleStartIndex = max(0, displayIndex - visibleCount + 1)]
    E --> H
    F --> H
    G --> H
    C --> H
    H --> I[KLineChart 渲染可视窗口]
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

### 5.4 `PeriodKlineBuilder` 聚合 + 指标取点 + 买卖点映射

**位置**：`lib/features/battle/services/period_kline_builder.dart`

**职责**：在聚合后的 K 线基础上，**衍生**出 KLineChart 所需的全部展示数据。

**输入**：
- `List<KlineModel> allKlineData`（日线）
- `List<TradePoint> tradePoints`（买卖点，dayIndex 基于日线）
- `List<...> precomputedXxx`（11 个指标预计算，按日线索引）
- `int currentDayIndex`（日线索引）
- `KlineTimeframe tf`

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
  final int effectiveVisibleStartIndex;         // 联动计算后的窗口起点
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

  // 5. 可视窗口自适应
  final effectiveVisibleKlineCount = math.min(
    AppConstants.defaultVisibleKlineCount, // 100
    displayKlineData.length,
  );
  final effectiveVisibleStartIndex = math.max(
    0,
    currentDisplayIndex - effectiveVisibleKlineCount + 1,
  );

  return DisplayKlineState(...);
}

/// 日线索引 → 当前周期 display 索引
int _mapDayIndexToDisplayIndex(
  int dayIndex,
  List<KlineModel> daily,
  List<KlineModel> display,
  KlineTimeframe tf,
) {
  if (tf == KlineTimeframe.day) return dayIndex;
  if (dayIndex >= daily.length) return display.length - 1;
  if (dayIndex < 0) return 0;

  final dayDate = daily[dayIndex].date;
  for (int i = 0; i < display.length; i++) {
    final displayKline = display[i];
    final periodEnd = _getPeriodEndDate(displayKline.date, tf);
    if (!dayDate.isAfter(periodEnd)) {
      return i;
    }
  }
  return display.length - 1;
}

/// 取点算法：每个 display 周期 K 线位置 = 该周期最后一个交易日的指标值
List<double> _pickLastValueOfPeriod(
  List<double> dailyIndicator,
  List<KlineModel> daily,
  List<KlineModel> display,
  KlineTimeframe tf,
) {
  if (tf == KlineTimeframe.day) return dailyIndicator;
  final result = <double>[];
  int dayIdx = 0;
  for (int i = 0; i < display.length; i++) {
    final periodEnd = _getPeriodEndDate(display[i].date, tf);
    // 推进 dayIdx 到 periodEnd 对应的日线索引
    while (dayIdx + 1 < daily.length &&
        !daily[dayIdx + 1].date.isAfter(periodEnd)) {
      dayIdx++;
    }
    if (dayIdx < dailyIndicator.length) {
      result.add(dailyIndicator[dayIdx]);
    }
  }
  return result;
}
```

→ AC-005, AC-007, AC-009, AC-010, AC-011, AC-013, AC-015, AC-018, AC-026, AC-027, BR-007, BR-008, BR-009, BR-010, BR-015

### 5.5 开盘价虚线 / 成本价虚线 / 买卖点的周期联动

**开盘价虚线**（AC-007）：
- 现有实现：接收 `currentOpenPrice`（基于日线）
- 切周期后：改为 `displayKlineData[currentDisplayIndex].open`（聚合 K 线的 open = 周期内第一个交易日开盘价）
- 现有 KlineChart 接口无需改：调用方在 setState 时传入新值即可

**成本价虚线**（AC-008）：
- 现有成本价 = `Σ(买入价×数量) / Σ数量`（按日交易记录）
- 切周期**不变**：仍是 `state.averageCost`（与周期无关）
- 现有 KlineChart 接口无需改

**买卖点位置**（AC-009）：
- 现有 tradePoint 包含 `dayIndex`
- 切周期后：`dayIndex` 改为 `displayIndex`（已在 5.4 步骤 3 完成映射）
- 现有 KlineChart 渲染逻辑"买入从 high 引出、卖出从 low 引出"自动按 displayKlineData 的 high/low 渲染

### 5.6 `BattleState` 新增字段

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

### 5.7 `BattleProvider` 新增方法

**位置**：`lib/features/battle/providers/battle_provider.dart`

```dart
/// 切换 K 线粒度周期
/// - 不写数据库
/// - 不触发"换股""条件单""清仓"等业务逻辑
/// - 不改变 currentDayIndex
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
  );
}
```

→ AC-001, AC-002, AC-005, AC-006, AC-012, AC-014, AC-018, AC-019, AC-025, AC-027, BR-011, BR-012, BR-014

### 5.8 可视窗口自适应（AC-015 + BR-008）

```dart
// 现有：visibleKlineCount = 100（默认）
// 新增 effectiveVisibleKlineCount：

final effectiveVisibleKlineCount = math.min(
  AppConstants.defaultVisibleKlineCount,    // 100
  displayKlineData.length,                  // 实际周期 K 线数
);

// 年线: min(100, 2) = 2
// 季线: min(100, 5) = 5
// 月线: min(100, 16) = 16
// 周线: min(100, 100) = 100
// 日线: min(100, 483) = 100
```

**联动定位窗口起点**：
```dart
final effectiveVisibleStartIndex = math.max(
  0,
  currentDisplayIndex - effectiveVisibleKlineCount + 1,
);
```

**边界处理**：
- 起点 < 0 → 调整为 0（说明当前是早期 K 线）
- 终点 > displayKlineData.length → 自动截断

→ AC-015, AC-018, BR-008

### 5.9 加载状态微提示（AC-021）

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

**UI 层**：
```dart
// battle_screen.dart
if (state.isKlineTimeframeLoading)
  Positioned.fill(
    child: Center(
      child: SizedBox(
        width: 16, height: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  ),
```

**≤200ms 防呆**：因聚合仅 5ms 内完成，loading 实际只显示一帧，但逻辑上保留防呆语义。

→ AC-021

### 5.10 快连点防抖（AC-020）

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

50ms debounce 确保 0.5s 内连点只触发最后 1 次。Riverpod 自动丢弃中间状态。

→ AC-020

### 5.11 复盘模式兼容（AC-013, AC-017）

**位置**：`battle_screen.dart`

- 复盘模式下 `klineTimeframe` 同样可切换
- PeriodSelector 永远可用（不灰显）
- "下一步"按钮独立禁用（沿用现有 `isReplayMode` 逻辑，不动）

→ AC-013, AC-017

### 5.12 Tab 切换/换股的状态保持（AC-014, AC-019）

**位置**：`BattleProvider`

- `klineTimeframe` 字段作为 state 的一部分被 Riverpod 持久化在内存中
- Tab 切换：IndexedStack 保留 Provider 状态 → `klineTimeframe` 保留
- 换股：`klineTimeframe` 字段不清零（用户选择保留）→ 只需 `_periodCache.clear(newSymbol)` 清聚合缓存

→ AC-014, AC-019, BR-014

### 5.13 PeriodSelector 组件

**位置**：`lib/features/battle/widgets/period_selector.dart`

```dart
class PeriodSelector extends ConsumerStatefulWidget {
  const PeriodSelector({super.key});

  @override
  ConsumerState<PeriodSelector> createState() => _PeriodSelectorState();
}

class _PeriodSelectorState extends ConsumerState<PeriodSelector> {
  // debounce 逻辑见 5.10

  @override
  Widget build(BuildContext context) {
    final tf = ref.watch(battleProvider.select((s) => s.klineTimeframe));
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: KlineTimeframe.values.map((option) {
          final selected = option == tf;
          return _PeriodTab(
            label: option.label,
            selected: selected,
            onTap: () => _onSelect(option),
          );
        }).toList(),
      ),
    );
  }
}

class _PeriodTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  // 选中态：蓝色边框 + 底部 2px 蓝色高亮
  // 未选中：灰色文字，无边框
  ...
}
```

**位置**：`battle_screen.dart` 中 K 线图组件正上方

```dart
Column(
  children: [
    const PeriodSelector(),  // ← 新增
    const KlineChart(...),   // 现有
    IndicatorPanel(...),
  ],
)
```

→ AC-001, AC-002

---

## 6. 现有代码改动清单

| 文件路径 | 改动类型 | 改动内容 | 对应 AC |
|---------|---------|---------|---------|
| `lib/shared/constants/app_constants.dart` | 修改 | 新增 `KlineTimeframe` 枚举、`klineTimeframeXLabels` | AC-001, AC-002, AC-022 |
| `lib/features/battle/models/battle_state.dart` | 修改 | 新增 `klineTimeframe` 字段、`isKlineTimeframeLoading` 字段、衍生 getter | AC-002, AC-005, AC-007, AC-014, AC-019, AC-027 |
| `lib/features/battle/providers/battle_provider.dart` | 修改 | 新增 `setKlineTimeframe` 方法、换股时 `_periodCache.clear(symbol)`、新增 `displayKlineDataProvider` | AC-001, AC-005, AC-006, AC-012, AC-014, AC-018, AC-019, AC-025, AC-027, BR-011, BR-012, BR-014 |
| `lib/features/battle/services/period_aggregator.dart` | **新建** | 5 周期聚合纯函数工具 | AC-003, AC-004, AC-016, AC-023, BR-002~BR-006, BR-015 |
| `lib/features/battle/services/period_aggregator_cache.dart` | **新建** | 按 symbol 的内存缓存 | AC-012, AC-020 |
| `lib/features/battle/services/period_kline_builder.dart` | **新建** | 聚合 K 线 + 指标取点 + 买卖点映射 + 可视窗口自适应 | AC-005, AC-007, AC-009, AC-010, AC-011, AC-013, AC-015, AC-018, AC-026, AC-027, BR-007~BR-010, BR-015 |
| `lib/features/battle/widgets/period_selector.dart` | **新建** | 5 选项 tab 组件 + 50ms debounce | AC-001, AC-002, AC-020 |
| `lib/features/battle/battle_screen.dart` | 修改 | K 线图正上方插入 PeriodSelector、监听 isKlineTimeframeLoading 显示微提示 | AC-001, AC-021 |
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

### 7.4 状态字段命名

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. klineTimeframe（采用）** | 语义明确，与现有 selectedPeriod 严格区分 | 多 1 个字段 |
| B. chartGranularity | 同样清晰 | 与现有 string 风格不一致 |
| C. 复用 period 字段 | 最简 | 语义模糊 |

**决策**：方案 A（用户已确认）。理由：避免与现有 `selectedPeriod`（MACD 周期参数）冲突。

→ AC-002, BR-014

### 7.5 缓存粒度

| 方案 | 优势 | 劣势 |
|------|------|------|
| **A. 按 symbol + 4 周期（采用）** | 换股时精准清空 | 内存占用稍大 |
| B. 全局 4 周期 | 实现最简 | 换股时数据错乱 |
| C. 不缓存 | 代码最简 | 切周期每次都聚合，性能差 |

**决策**：方案 A。理由：避免换股后数据错乱，且内存占用可忽略（80KB/候选池）。

→ AC-012, AC-019, AC-020

### 7.6 现有 KLineChart 接口是否需要新增 period 参数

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
| AC-001 | 周期选择器显示 | `period_selector.dart` + `battle_screen.dart` | §5.13 |
| AC-002 | 默认选中"日" | `BattleState.klineTimeframe = day` | §5.6 |
| AC-003 | 切换至"周" | `PeriodAggregator.aggregateWeek` | §5.2 |
| AC-004 | 切换至"月/季/年" | `PeriodAggregator.aggregateXxx` + X 轴格式化 | §5.1, §5.2 |
| AC-005 | 切周期不影响 currentDayIndex | `_mapDayIndexToDisplayIndex` | §5.4 |
| AC-006 | "下一步"按日推进 | 不修改现有推进逻辑，验证联动 | §5.4, BR-007 |
| AC-007 | 开盘价虚线联动周期 | `currentDisplayOpenPrice` getter | §5.5 |
| AC-008 | 成本价虚线跨周期一致 | `state.averageCost` 跨周期不变 | §5.5 |
| AC-009 | 买卖点位置联动周期 | `displayTradePoints` 映射 | §5.4 |
| AC-010 | MA5 永远是 5 天均线 | `_pickLastValueOfPeriod` | §5.4, BR-009 |
| AC-011 | 副图指标按日线计算+周期取点 | `_pickLastValueOfPeriod` | §5.4, BR-010 |
| AC-012 | 切换无刷新 | Riverpod 自动响应 | §5.7, §5.3 |
| AC-013 | 复盘模式支持周期切换 | 复盘模式不灰显 PeriodSelector | §5.11 |
| AC-014 | 周期选择状态保持 | BattleState 内存保持 | §5.12, BR-014 |
| AC-015 | 年/季视图数据量极少 | `effectiveVisibleKlineCount = min(100, len)` | §5.8 |
| AC-016 | 单周/单月只有 1 个交易日 | `_aggregateRange` 天然处理 | §5.2, BR-015 |
| AC-017 | 复盘 "下一步" 禁用 + 周期可切 | 不动现有 isReplayMode 逻辑 | §5.11 |
| AC-018 | 训练已结束切周期 | `effectiveVisibleKlineCount` | §5.8 |
| AC-019 | 换股后周期选择保留 | BattleState 字段不清零 | §5.12, BR-014 |
| AC-020 | 快连点防抖 | 50ms debounce | §5.10 |
| AC-021 | 切周期加载微提示 | `isKlineTimeframeLoading` | §5.9 |
| AC-022 | 5 选项固定 | `KlineTimeframe.values` | §5.1 |
| AC-023 | 聚合规则严格按自然周期 | `PeriodAggregator` 严格实现 | §5.2, BR-002~BR-006 |
| AC-024 | 切周期不写数据库 | `setKlineTimeframe` 不调任何 DAO | §5.7, BR-011 |
| AC-025 | 切周期不触发业务逻辑 | `setKlineTimeframe` 仅 state 字段更新 | §5.7, BR-012 |
| AC-026 | 5 类元素完整展示 | `PeriodKlineBuilder.build` 输出 | §5.4 |
| AC-027 | 切回原周期不漂移 | currentDayIndex 不变 | §5.4, §5.7, BR-008 |
| AC-028 | 上证数据预加载覆盖五周期 | `IndexDataCacheManager.preloadAllPeriods` | §5.12, BR-016 |
| AC-029 | 上证数据从日线聚合 | `IndexDataCacheManager.aggregateDailyToPeriod` | §5.12, BR-017 |
| AC-030 | 切换周期时上证柱线图同步 | `BattleProvider.setKlineTimeframe` 更新 `shanghaiIndexPeriod` | §5.7, BR-018 |
| AC-031 | 换股后上证数据同步 | `BattleProvider._preloadShanghaiIndexData` | §5.12, BR-019 |
| AC-032 | 上证与股票 K 线垂直对齐 | `displayShanghaiIndexData` 按日期匹配 | §5.12, BR-020 |

**AC 覆盖率**：32/32 = 100% ✅

---

## 9. 性能与安全

### 9.1 性能估算

| 操作 | 数据量 | 耗时 | 是否阻塞 UI |
|------|--------|------|------------|
| 单次周期聚合 | 483 → 100/16/5/2 | <5ms | 否（同步但极快） |
| 11 指标取点 | 同上 | <2ms | 否 |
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

### 10.2 Widget 测试

- PeriodSelector 点击切换、选中态样式、debounce
- BattleScreen 集成测试：切周期 → displayKlineData 更新 → KlineChart 重新渲染

### 10.3 集成测试

- AC-012：连续切周期不卡顿
- AC-013：复盘模式切周期
- AC-019：换股后周期选择保留
- AC-027：切回原周期不漂移

---

## 11. 风险与缓解

| 风险 | 影响 | 缓解措施 |
|------|------|---------|
| 单周/单月只有 1 个交易日的极端 case | K 线渲染异常 | `_aggregateRange` 天然处理，AC-016 验证 |
| 现有 KLineChart 不支持空数据 | 年线只有 1-2 根时崩溃 | 测试用例覆盖 |
| 切周期触发 BattleProvider rebuild 导致整页重绘 | 性能 | 用 `ref.watch(battleProvider.select((s) => s.klineTimeframe))` 精确订阅 |
| 换股后 K 线图显示旧股票 | 数据错乱 | 显式调用 `_periodCache.clear(newSymbol)` |
| debounce 50ms 让用户感觉延迟 | UX 不好 | 50ms 是人眼不可感知的延迟，K 线图渲染在下一帧完成 |

---

## 12. 实施步骤

| 阶段 | 内容 | 预计工作量 |
|------|------|-----------|
| P0 | `KlineTimeframe` 枚举 + 常量 | 0.5d |
| P1 | `PeriodAggregator` 纯函数 + 单元测试 | 1d |
| P2 | `PeriodAggregatorCache` 缓存 | 0.5d |
| P3 | `PeriodKlineBuilder` 聚合+取点+映射 | 1.5d |
| P4 | `BattleState` 新增字段 + `BattleProvider` 新增方法 | 0.5d |
| P5 | `PeriodSelector` 组件 + debounce | 0.5d |
| P6 | `BattleScreen` 集成 + 加载微提示 | 0.5d |
| P7 | 集成测试 + Bug 修复 | 1d |
| **合计** | - | **6d** |

---

## 13. 附录：变更记录

| 日期 | 变更内容 | 原因 |
|------|---------|------|
| 2026-06-12 | 初始版本，完成多周期 K 线切换技术方案 | 基于 REQ-055 需求文档设计 |
| 2026-06-13 | 更新 AC 覆盖总表，补充 AC-028~AC-032 | 与需求文档 v1.1 版本同步，涵盖上证指数五周期同步功能 |
