# 多周期 K 线切换 — TDD 任务规划

> **关联文档**:
> - 需求文档：[实战模块_多周期K线切换_需求.md](./实战模块_多周期K线切换_需求.md)
> - 技术方案：[实战模块_多周期K线切换_技术方案.md](./实战模块_多周期K线切换_技术方案.md)
> **版本**: v1.5
> **创建日期**: 2026-06-12
> **最后更新**: 2026-06-14
> **状态**: 📝 待评审

---

## 1. 切片划分（垂直切片策略）

| 切片 | 用户行为 | 核心交付 | 涉及 AC | 任务数 |
|------|---------|---------|---------|--------|
| S0 | （基础设施）| KlineTimeframe 枚举 + 常量 | AC-001, AC-002, AC-022 | 1 |
| S1 | 5 周期聚合数据 | PeriodAggregator 纯函数 + 缓存 | AC-003, AC-012, AC-016, AC-023, BR-002~006, BR-015 | 3 |
| S2 | 周期切换联动展示 | PeriodKlineBuilder 衍生 display 状态 | AC-005~AC-011, AC-026, AC-027, BR-007~010, BR-015 | 4 |
| **S2b** | **可视化范围精确同步 (v1.2)** | **_computeDisplayRange 日期匹配算法** | **AC-033~AC-037, BR-021, BR-022** | **2** |
| **S2d** | **周期动态显示逻辑 (v1.3)** | **当前未完成周期动态显示、指标实时更新** | **AC-B1-001~AC-B1-009** | **2** |
| **S2e** | **周月季年缩小行为 (v1.5)** | **缩小到最小显示全部预加载数据** | **AC-B1-012, AC-B1-013** | **1** |
| S3 | 状态层贯通 | BattleState + BattleProvider + 衍生 Provider | AC-002, AC-005, AC-012, AC-014, AC-019, AC-027, BR-011, BR-012 | 3 |
| S4 | 用户能切周期 | PeriodSelector 组件（下拉样式）+ 集成 + 加载提示 | AC-001, AC-002, AC-020, AC-021, AC-022 | 4 |
| S5 | 复盘/Tab/换股兼容 | 多场景状态保持 | AC-013, AC-014, AC-017, AC-018, AC-019 | 3 |
| S6 | 业务规则纯前端 | 切周期不写库不触发业务 | AC-024, AC-025 | 1 |
| **S6b** | **指标严格对齐 (v1.2)** | **_buildDisplayVolumes/Macd 等方法** | **AC-038, AC-039, BR-023** | **1** |
| **S6c** | **虚线按日线定位 (v1.2)** | **开盘价/成本价虚线定位逻辑** | **AC-041, AC-042, AC-043, BR-025** | **2** |
| S7 | 端到端验证 | 集成测试 | AC-012, AC-026, AC-027, AC-033~AC-043, AC-B1-001~AC-B1-011 | 1 |
| S8 | 上证五周期同步 | 上证数据预加载+周期切换同步+K线垂直对齐 | AC-028~AC-032, AC-040, BR-016~020, BR-024 | 3 |
| **合计** | - | - | **56 AC 全部覆盖** | **31 任务** |

---

## 2. 任务依赖图

```mermaid
graph TB
    S0[S0: KlineTimeframe 枚举]
    S1[S1: PeriodAggregator + Cache]
    S2[S2: PeriodKlineBuilder]
    S2b[S2b: 可视化范围同步 v1.2]
    S3[S3: State + Provider 集成]
    S4[S4: PeriodSelector UI]
    S5[S5: 多场景兼容]
    S6[S6: 业务规则验证]
    S6b[S6b: 指标严格对齐 v1.2]
    S7[S7: 集成测试]
    S8[S8: 上证五周期同步]

    S0 --> S1
    S1 --> S2
    S2 --> S2b
    S2b --> S3
    S2 --> S6b
    S3 --> S4
    S3 --> S5
    S3 --> S8
    S4 --> S6
    S5 --> S6
    S6 --> S7
    S6b --> S7
    S8 --> S7

    classDef critical fill:#ff6b6b,stroke:#333,stroke-width:2px,color:#fff
    classDef v12 fill:#4ecdc4,stroke:#333,stroke-width:2px,color:#fff
    class S1,S2,S3 critical
    class S2b,S6b v12
```

**🔒 关键路径**：S1 → S2 → S2b → S3（核心引擎与状态层）
**⚠️ 技术难点**：S2b 的 `_computeDisplayRange`（日期范围匹配）、S2 的 `_mapDayIndexToDisplayIndex`（联动定位）、S8 的日期对齐算法
**🆕 v1.2 新增**：S2b（可视化范围精确同步）、S6b（指标严格对齐）

---

## 3. 任务清单

### S0 - 基础设施：KlineTimeframe 枚举

#### T0.1 定义 KlineTimeframe 枚举 + 5 选项 + X 轴格式

| 字段 | 内容 |
|------|------|
| **通俗解释** | 代码里定义"日/周/月/季/年"这 5 种 K 线粒度，让后续所有地方都能引用同一个枚举值，避免拼写错误 |
| **关联章节** | 技术方案 §5.1 |
| **关联 AC** | AC-001, AC-002, AC-022 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/shared/constants/app_constants.dart` |
| **验证标准（RED 阶段测试用例）** | `KlineTimeframe.values.length == 5`；`KlineTimeframe.day.label == '日'`；`KlineTimeframe.week.xAxisFormat == "yyyy-'W'ww"`；`KlineTimeframe.month.xAxisFormat == 'yyyy-MM'`；`KlineTimeframe.quarter.xAxisFormat == 'yyyy-'Qn'`；`KlineTimeframe.year.xAxisFormat == 'yyyy'` |
| **TDD 步骤** | 🔴 写枚举单元测试（含 xAxisFormat 验证）→ 🟢 实现枚举 → 🔵 不需重构 |
| **完成标准** | 5 选项枚举就绪，编译通过，单元测试全绿 |

---

### S1 - 5 周期聚合数据

#### T1.1 实现 PeriodAggregator 5 周期聚合纯函数

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写一个"翻译器"，给一堆日线数据，告诉它"给我翻译成周线/月线/季线/年线"，它就按自然周期算出正确的开高低收量 |
| **关联章节** | 技术方案 §5.2 |
| **关联 AC** | AC-003, AC-004, AC-023, BR-002, BR-003, BR-004, BR-005, BR-006 |
| **预计工时** | 2h |
| **文件位置** | `lib/features/battle/services/period_aggregator.dart`（新建） |
| **验证标准（RED 阶段测试用例）** | **用例1（周线）**：输入 10 个连续交易日的日线（5 日属周一周日、5 日属下周一周日）→ `aggregateWeek` 返回 2 根 K 线，第 1 根 open=第 1 日开、close=第 5 日收、high=10 日 max、low=10 日 min、volume=前 5 日累计；第 2 根同理后 5 日。**用例2（月线）**：输入 2 个自然月（每月 22 个交易日）的日线 → `aggregateMonth` 返回 2 根 K 线。**用例3（季线）**：输入 4-6 月 + 7-9 月的日线 → `aggregateQuarter` 返回 2 根 K 线，第 1 根对应 Q2、第 2 根对应 Q3。**用例4（年线）**：输入 2023 年全年的日线 → `aggregateYear` 返回 1 根 K 线。**用例5（透传）**：`aggregate(day, day) == dailyData`（返回原引用）。 |
| **TDD 步骤** | 🔴 写 5 个聚合函数 + 5 个边界用例的单元测试 → 🟢 实现聚合纯函数（先 happy path）→ 🔵 抽取 `_aggregateRange` 辅助函数 |
| **完成标准** | 5 周期聚合函数 + 单元测试全绿，覆盖跨周/跨月/跨季/跨年/单边聚合 |

#### T1.2 处理单周/单月只有 1 个交易日的极端 case

| 字段 | 内容 |
|------|------|
| **通俗解释** | 春节后第一周可能只有 1 个交易日，聚合函数要能正确处理（开=收=高=低=该日 OHLC） |
| **关联章节** | 技术方案 §5.2 (BR-015) |
| **关联 AC** | AC-016, BR-015 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/services/period_aggregator.dart` |
| **验证标准** | **用例1（单交易日周）**：输入 1 个交易日（春节后第 1 周）→ `aggregateWeek` 返回 1 根 K 线，open=close=high=low=该日 OHLC。**用例2（单交易日月）**：输入 1 个交易日 → `aggregateMonth` 返回 1 根 K 线。**用例3（K 线渲染）**：调用方拿到该 K 线后画横线（实际验证由 KLineChart 测试覆盖） |
| **TDD 步骤** | 🔴 写单交易日边界测试 → 🟢 验证 `_aggregateRange` 已天然处理（start+1==end 时 OHLC 都取该日）→ 🔵 加注释说明 |
| **完成标准** | 单交易日场景聚合正确，单元测试全绿 |

#### T1.3 实现 PeriodAggregatorCache 内存缓存

| 字段 | 内容 |
|------|------|
| **通俗解释** | 给聚合结果加一层"小本本"，同一只股票同一周期第二次请求时直接返回上次结果，避免重复算 |
| **关联章节** | 技术方案 §5.3 |
| **关联 AC** | AC-012, AC-020 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/services/period_aggregator_cache.dart`（新建） |
| **验证标准** | **用例1（缓存命中）**：第一次 `getOrCompute('SH600000', week, data)` → 返回新数组；第二次 `getOrCompute('SH600000', week, data)` → 返回**同一引用**（`identical`）。**用例2（缓存未命中）**：`getOrCompute('SH600000', week, data)` 然后 `getOrCompute('SH600000', month, data)` → 两次都计算，缓存中存 2 个周期。**用例3（clear）**：`clear('SH600000')` → 缓存清空，再次 `getOrCompute` 重新计算。**用例4（透传）**：`getOrCompute('SH600000', day, data)` → 返回 `data` 引用（不缓存日线） |
| **TDD 步骤** | 🔴 写 4 个缓存场景测试 → 🟢 实现 Cache 类（用 Map<String, Map<KlineTimeframe, List<KlineModel>>>）→ 🔵 不需重构 |
| **完成标准** | 缓存逻辑 4 个场景全绿 |

---

### S2 - 周期切换联动展示

#### T2.1 实现 PeriodKlineBuilder 主体（build 方法）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 这是核心"翻译层"，接收日线数据 + 买卖点 + 11 个预计算指标 + currentDayIndex + 周期 → 输出"display 状态"（聚合后的 K 线、display 索引下的买卖点、display 索引下的 11 个指标值、自适应窗口） |
| **关联章节** | 技术方案 §5.4 |
| **关联 AC** | AC-009, AC-010, AC-011, AC-026, BR-007, BR-008, BR-009, BR-010, BR-015 |
| **预计工时** | 1.5h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart`（新建） |
| **验证标准** | **用例1（日线透传）**：`build(tf=day)` → displayKlineData 长度 = allKlineData 长度。**用例2（周线聚合）**：`build(tf=week)` → displayKlineData 是周线数组（长度 < 100）。**用例3（指标字段透传）**：`build(tf=day)` → displayMa5 == precomputedMa5。**用例4（输出结构完整）**：`build` 返回 DisplayKlineState 包含全部字段（K 线 + 买卖点 + 11 指标 + 索引 + 日期范围） |
| **TDD 步骤** | 🔴 写 builder 主流程测试（透传 + 字段完整性）→ 🟢 实现 builder 骨架（先调 T2.2~T2.4 的辅助方法，留 stub）→ 🔵 调通完整数据流 |
| **完成标准** | build 方法返回完整 DisplayKlineState，单测覆盖日线透传 + 周线聚合 |

#### T2.2 _mapDayIndexToDisplayIndex（currentDayIndex 联动定位）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写一个"定位器"：日线第 100 天属于周线第几根？月线第几根？ |
| **关联章节** | 技术方案 §5.4 |
| **关联 AC** | AC-005, AC-006, AC-027, BR-008 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（日线）**：dayIndex=100, tf=day → 返回 100。**用例2（周线）**：dayIndex=100 在 483 天日线中位于"第 14 周"（按周一为周首日算）→ tf=week 返回 13（0-based）。**用例3（月线）**：dayIndex=100 位于"第 4 月"（如果 100 跨过 3 个完整月+部分第 4 月）→ tf=month 返回 3。**用例4（边界）**：dayIndex=0 → 返回 0；dayIndex=482 → 返回 displayKlineData.length-1。**用例5（切回不漂移）**：dayIndex=100 在日/周/月间反复切换 → 切回日时仍返回 100 |
| **TDD 步骤** | 🔴 写 5 个映射场景测试 → 🟢 实现 `_mapDayIndexToDisplayIndex`（用日期区间查找）→ 🔵 优化查找算法（O(log N) 二分） |
| **完成标准** | 联动定位正确，单测覆盖正常/边界/切回不漂移 |

#### T2.3 _pickLastValueOfPeriod（MA/副图指标取点）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写一个"取点器"：周 K 线位置的 MA5 = 该周最后交易日的 MA5（不是均值，不是首日） |
| **关联章节** | 技术方案 §5.4 |
| **关联 AC** | AC-010, AC-011, BR-009, BR-010 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（周线 MA5）**：日线 10 天 [a,b,c,d,e,f,g,h,i,j]（MA5 预计算为 [m1,m2,...,m6]，第 5 天 = e，第 10 天 = j）→ 周线 2 根（前 5 天 + 后 5 天）→ displayMa5 = [e, j]。**用例2（月线 MACD）**：日线 MACD 预计算 [d1,d2,...,d22] → 月线 1 根 → displayMacd[0] = d22。**用例3（日线透传）**：tf=day → 返回原数组。**用例4（11 指标一致）**：MA5/10/30、MACD、KDJ、RSI、BOLL、DMI、CCI、WR、OBV、DMA、BBI 共 11 个指标的取点逻辑一致 |
| **TDD 步骤** | 🔴 写 4 个取点场景测试 → 🟢 实现 `_pickLastValueOfPeriod`（双指针推进）→ 🔵 抽取泛型方法以支持所有 List<double> 与 List<XxxData> |
| **完成标准** | 11 个指标的取点逻辑正确，单测覆盖日线透传 + 周/月取点 |

#### T2.4 effectiveVisibleKlineCount 自适应窗口

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写一个"窗口适配器"：年线只有 2 根 K 线，窗口大小就显示 2 根（不要显示 100 根空窗） |
| **关联章节** | 技术方案 §5.9 |
| **关联 AC** | AC-015, AC-018, BR-008 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（年线）**：displayKlineData.length=2 → effectiveVisibleKlineCount=2。**用例2（季线）**：displayKlineData.length=5 → effectiveVisibleKlineCount=5。**用例3（月线）**：displayKlineData.length=16 → effectiveVisibleKlineCount=16。**用例4（周线/日线）**：displayKlineData.length≥100 → effectiveVisibleKlineCount=100。**用例5（窗口起点）**：currentDisplayIndex=80, effectiveVisibleKlineCount=100 → effectiveVisibleStartIndex=0（不能为负）；currentDisplayIndex=80, effectiveVisibleKlineCount=16 → effectiveVisibleStartIndex=65 |
| **TDD 步骤** | 🔴 写 5 个窗口场景测试 → 🟢 实现窗口计算（math.min + math.max）→ 🔵 不需重构 |
| **完成标准** | 窗口自适应 5 个场景全绿 |

---

### S2b - 可视化范围精确同步（v1.2 新增）

#### T2.5 _computeDisplayRange 日期匹配算法（v1.2 核心）

| 字段 | 内容 |
|------|------|
| **通俗解释** | **核心变更**：写一个"日期范围匹配器"，日线 visibleStartIndex=250 → 周线显示到**相同日期范围**，而非相同的索引范围 |
| **关联章节** | 技术方案 §5.4 (v1.2) |
| **关联 AC** | AC-033, AC-034, AC-035, AC-036, AC-037, BR-021, BR-022 |
| **预计工时** | 2h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（日线索引≠周期索引）**：日线 visibleStartIndex=250（2023-01-15）→ 周线显示范围 = 包含 2023-01-15 的那一周到包含结束日期的那一周。**用例2（左滑到最早日期）**：日线左滑到最早日期 → 周线也显示到相同最早日期。**用例3（切换周期）**：日线切换到周/月/季/年 → 所有周期显示到相同日期范围。**用例4（训练推进）**：点击"下一步" → 所有周期的显示范围同步扩展。**用例5（滑动同步）**：滑动 K 线图 → 所有周期同步更新 |
| **TDD 步骤** | 🔴 写 5 个日期范围匹配测试 → 🟢 实现 `_computeDisplayRange`（根据日期范围计算周期K线索引）→ 🟢 实现 `_getPeriodEndDate`（获取周期结束日期）→ 🔵 优化查找算法 |
| **完成标准** | 日期范围匹配 5 个场景全绿 |

#### T2.6 visibleStartIndexOverride 参数集成

| 字段 | 内容 |
|------|------|
| **通俗解释** | 在 `build` 方法中添加 `visibleStartIndexOverride` 参数，支持滑动时传入日线的 visibleStartIndex |
| **关联章节** | 技术方案 §5.4 (v1.2) |
| **关联 AC** | AC-033, AC-034, AC-036, BR-021, BR-022 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（滑动时传入）**：visibleStartIndexOverride=200 → 使用传入值而非从 currentDayIndex 反推。**用例2（未传入）**：visibleStartIndexOverride=null → 从 currentDayIndex 反推。**用例3（BattleProvider 集成）**：BattleProvider 将 state.visibleStartIndex 传入 build |
| **TDD 步骤** | 🔴 写 3 个参数测试 → 🟢 在 build 方法中添加参数 → 🟢 在 BattleProvider 中传入 |
| **完成标准** | 参数集成 3 个场景全绿 |

---

### S2b - 指标严格对齐（v1.2 新增）

#### T2.7 _buildDisplayVolumes 成交量严格对齐

| 字段 | 内容 |
|------|------|
| **通俗解释** | 成交量柱与周K线严格对齐：每个成交量柱对应一根周期K线，成交量=周期内累计 |
| **关联章节** | 技术方案 §5.5 (v1.2) |
| **关联 AC** | AC-038, BR-023 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（周线成交量）**：日线成交量 [v1,v2,v3,v4,v5]（前 3 天同一周，后 2 天下一周）→ 周线成交量 = [v1+v2+v3, v4+v5]。**用例2（长度一致）**：displayVolumes.length == displayKlineData.length。**用例3（日线透传）**：tf=day → 返回原始成交量数组 |
| **TDD 步骤** | 🔴 写 3 个成交量对齐测试 → 🟢 实现 `_buildDisplayVolumes` → 🔵 不需重构 |
| **完成标准** | 成交量对齐 3 个场景全绿 |

#### T2.8 _buildDisplayMacd 等副图指标严格对齐

| 字段 | 内容 |
|------|------|
| **通俗解释** | MACD/KDJ/RSI 等副图指标与周K线严格对齐：每个指标柱对应一根周期K线 |
| **关联章节** | 技术方案 §5.5 (v1.2) |
| **关联 AC** | AC-039, BR-023 |
| **预计工时** | 1.5h |
| **文件位置** | `lib/features/battle/services/period_kline_builder.dart` |
| **验证标准** | **用例1（周线 MACD）**：日线 MACD 预计算 [d1,d2,...,d22]（前 3 天同一周，后 2 天下一周）→ 周线 MACD = [d3, d5]。**用例2（长度一致）**：displayMacd.length == displayKlineData.length。**用例3（日线透传）**：tf=day → 返回原始 MACD 数组。**用例4（KDJ/RSI/BOLL 等）**：所有 11 个指标的对齐逻辑一致 |
| **TDD 步骤** | 🔴 写 4 个指标对齐测试 → 🟢 实现 `_buildDisplayMacd` 等方法 → 🔵 抽取泛型方法 |
| **完成标准** | 指标对齐 4 个场景全绿 |

#### T2.9 开盘价/成本价虚线按日线推进位置定位（BR-025）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 在周/月/季/年视图下，开盘价和成本价虚线基于 `currentDayIndex`（日线推进位置）定位到对应的周期K线柱，而非周期内首交易日 |
| **关联章节** | 技术方案 §5.6 (v1.2) |
| **关联 AC** | AC-041, AC-042, AC-043, BR-025 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart` |
| **验证标准** | **用例1（周线开盘价定位）**：currentDayIndex=100（第100天），周线第14根包含该天 → 开盘价虚线在第14根柱上，价格=第100天开盘价。**用例2（月线成本价定位）**：currentDayIndex=150（第150天），持仓成本=12.50 → 成本价虚线在包含第150天的月K线柱上。**用例3（训练推进移动）**：currentDayIndex 从100增到101（跨周）→ 虚线从第14根柱移动到第15根柱 |
| **TDD 步骤** | 🔴 写 3 个虚线定位测试 → 🟢 实现虚线定位逻辑（基于 currentDayIndex）→ 🔵 不需重构 |
| **完成标准** | 虚线定位 3 个场景全绿 |

#### T2.10 虚线定位集成测试

| 字段 | 内容 |
|------|------|
| **通俗解释** | 集成测试：验证虚线在周/月/季/年视图下跟随 currentDayIndex 正确移动 |
| **关联章节** | 技术方案 §5.6 (v1.2) |
| **关联 AC** | AC-041, AC-042, AC-043, BR-025 |
| **预计工时** | 0.5h |
| **文件位置** | `integration_test/period_kline_switching_test.dart` |
| **验证标准** | **集成测试**：在日→周→月→季→年 5 个视图中分别验证：① 虚线位置与 currentDayIndex 对应；② 训练推进后虚线正确移动 |
| **TDD 步骤** | 🔴 写集成测试 → 🟢 运行测试验证 → 🔵 不需重构 |
| **完成标准** | 集成测试全绿 |

---

### S3 - 状态层贯通

#### T3.1 BattleState 新增字段（klineTimeframe + isKlineTimeframeLoading）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 训练状态模型里加 2 个字段：当前选中的周期 + 是否在切周期 |
| **关联章节** | 技术方案 §5.7 |
| **关联 AC** | AC-002, AC-014, AC-019, AC-021 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/models/battle_state.dart` |
| **验证标准** | **用例1（默认值）**：`BattleState()` → `klineTimeframe == KlineTimeframe.day`。**用例2（copyWith）**：`state.copyWith(klineTimeframe: KlineTimeframe.week)` → 新 state 的 klineTimeframe=week，其他字段不变。**用例3（loading 字段）**：默认 `isKlineTimeframeLoading == false`。**用例4（衍生 getter）**：`currentDisplayKline` / `currentDisplayOpenPrice` 在 displayKlineData 注入后能正确取值 |
| **TDD 步骤** | 🔴 写 state 字段测试 → 🟢 在 BattleState 添加 2 个字段 + 衍生 getter → 🟢 同步更新 copyWith → 🔵 不需重构 |
| **完成标准** | 2 个新字段 + 衍生 getter 就绪 |

#### T3.2 BattleProvider.setKlineTimeframe 方法

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写 Provider 的"切换指令"：用户点周期 tab 时调用，状态更新但不动数据库、不动 currentDayIndex、不动其他业务 |
| **关联章节** | 技术方案 §5.8 |
| **关联 AC** | AC-005, AC-027, BR-011, BR-012, BR-014 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart` |
| **验证标准** | **用例1（基本切换）**：初始 `state.klineTimeframe=day` → `setKlineTimeframe(week)` → `state.klineTimeframe=week`。**用例2（currentDayIndex 不变）**：初始 `state.currentDayIndex=100` → `setKlineTimeframe(week)` → `state.currentDayIndex=100`（不变）。**用例3（同值无效）**：`state.klineTimeframe=day` → `setKlineTimeframe(day)` → state 引用不变（不触发 rebuild）。**用例4（loading 设置）**：`setKlineTimeframe` 期间 `isKlineTimeframeLoading=true`，下一帧 `false`。**用例5（不写库）**：mock BattleProvider.setKlineTimeframe → 验证不调用任何 DAO/Repository 方法 |
| **TDD 步骤** | 🔴 写 5 个 setKlineTimeframe 场景测试 → 🟢 实现方法 → 🔵 抽公共 debounce 逻辑（如果有） |
| **完成标准** | setKlineTimeframe 5 个场景全绿 |

#### T3.3 displayKlineDataProvider 衍生 Provider

| 字段 | 内容 |
|------|------|
| **通俗解释** | 写一个"自动重算"：klineTimeframe 或 currentDayIndex 变 → display 状态自动重新算（无需手动调） |
| **关联章节** | 技术方案 §5.8 |
| **关联 AC** | AC-012, AC-026 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart`（衍生 Provider） |
| **验证标准** | **用例1（依赖追踪）**：`ref.watch(battleProvider)` + `ref.watch(klineTimeframe)` + `ref.watch(currentDayIndex)` → display 状态在三者任一变化时重算。**用例2（日线透传）**：klineTimeframe=day → displayKlineData 长度 = allKlineData 长度。**用例3（周线聚合）**：klineTimeframe=week → displayKlineData 是周线数组。**用例4（v1.2 日期范围）**：displayState 包含 visibleStartDate 和 visibleEndDate |
| **TDD 步骤** | 🔴 写衍生 Provider 测试（用 ProviderContainer）→ 🟢 实现 `@riverpod DisplayKlineState displayKlineData(...)` → 🔵 不需重构 |
| **完成标准** | 衍生 Provider 自动响应上游变化，4 个场景全绿 |

---

### S4 - 用户能切周期

#### T4.1 PeriodSelector 组件（下拉选择样式 + 选中样式）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 画一个下拉选择器控件：点击显示日K、周K、月K、季K、年K 选项，当前选中的有视觉标识 |
| **关联章节** | 技术方案 §5.15 |
| **关联 AC** | AC-001, AC-002, AC-022 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/widgets/period_selector.dart`（新建） |
| **验证标准** | **Widget 测试用例1（下拉展开）**：点击下拉箭头 → 显示 5 个选项（日K/周K/月K/季K/年K）。**用例2（默认选中"日"）**：当前 klineTimeframe=day → 下拉显示"日K"。**用例3（点击回调）**：点击"周K" → 触发 `onSelect(KlineTimeframe.week)`。**用例4（选中态样式）**：mock klineTimeframe=week → 下拉显示"周K" |
| **TDD 步骤** | 🔴 写 4 个 widget 测试 → 🟢 实现 DropdownButton 组件 → 🔵 调样式对齐设计 |
| **完成标准** | PeriodSelector 4 个 widget 测试全绿 |

#### T4.2 PeriodSelector 50ms debounce

| 字段 | 内容 |
|------|------|
| **通俗解释** | 给点击加 50ms 防抖：用户狂点不会触发一堆切换 |
| **关联章节** | 技术方案 §5.12 |
| **关联 AC** | AC-020 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/widgets/period_selector.dart` |
| **验证标准** | **用例1（单次点击）**：点击 1 次 → 50ms 后触发 1 次 onSelect。**用例2（连点）**：0.5s 内连点 5 次（依次 day→week→month→quarter→year）→ 只触发 1 次 onSelect(year)。**用例3（dispose）**：组件 dispose 时取消未触发的 Timer |
| **TDD 步骤** | 🔴 写 3 个 debounce 测试 → 🟢 实现 `Timer? _debounce` + 50ms 延迟 → 🔵 不需重构 |
| **完成标准** | debounce 3 个场景全绿 |

#### T4.3 BattleScreen 集成（K 线图正上方插入 + 保留上证复选框）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 把 PeriodSelector 控件放到实战页 K 线图正上方，保留上证指数复选框 |
| **关联章节** | 技术方案 §5.15 |
| **关联 AC** | AC-001, AC-002 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/battle_screen.dart` |
| **验证标准** | **集成测试用例1（渲染）**：`pumpWidget(BattleScreen())` → 找到 PeriodSelector 和 ShanghaiIndexToggle。**用例2（位置）**：PeriodSelector 在 KlineChart 之前（z-order 上方）。**用例3（不破坏现有布局）**：其他元素（StockInfoBar、IndicatorPanel、TradingPanel）位置不变 |
| **TDD 步骤** | 🔴 写 3 个集成测试 → 🟢 在 Row children 中插入 PeriodSelector 和 ShanghaiIndexToggle → 🔵 调整 padding 适配 |
| **完成标准** | PeriodSelector 和 ShanghaiIndexToggle 在 K 线图正上方，集成测试 3 个场景全绿 |

#### T4.4 加载微提示 isKlineTimeframeLoading

| 字段 | 内容 |
|------|------|
| **通俗解释** | 切周期瞬间在 K 线图中央显示一个小转圈（≤200ms），让用户知道"在切了别动" |
| **关联章节** | 技术方案 §5.11 |
| **关联 AC** | AC-021 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/battle_screen.dart` |
| **验证标准** | **用例1（loading 显示）**：`isKlineTimeframeLoading=true` → 找到 CircularProgressIndicator（size=16）。**用例2（loading 隐藏）**：`isKlineTimeframeLoading=false` → 找不到 CircularProgressIndicator。**用例3（≤200ms）**：setKlineTimeframe 调用 → loading=true → 下一帧 loading=false（验证用 fakeAsync） |
| **TDD 步骤** | 🔴 写 3 个 loading 测试 → 🟢 在 KlineChart 上叠 Positioned.fill + CircularProgressIndicator → 🔵 调样式 |
| **完成标准** | loading 微提示 3 个场景全绿 |

---

### S5 - 多场景兼容

#### T5.1 复盘模式支持周期切换

| 字段 | 内容 |
|------|------|
| **通俗解释** | 从记录页跳入复盘时，也能用周期选择器（但"下一步"按钮保持禁用） |
| **关联章节** | 技术方案 §5.13 |
| **关联 AC** | AC-013, AC-017 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/battle_screen.dart` |
| **验证标准** | **用例1（复盘可切）**：state.isReplayMode=true → PeriodSelector 正常可点，点击切到"月"成功。**用例2（下一步禁用）**：state.isReplayMode=true → "下一步"按钮显示"已结束"且 disabled。**用例3（不破坏只读）**：复盘切到"周" → K 线图按周线重绘，但"买入/卖出"按钮仍禁用 |
| **TDD 步骤** | 🔴 写 3 个复盘测试 → 🟢 验证 PeriodSelector 在 isReplayMode=true 时不被 disable → 🟢 验证 "下一步" 独立禁用 → 🔵 不需重构 |
| **完成标准** | 复盘模式 3 个场景全绿 |

#### T5.2 Tab 切换状态保持

| 字段 | 内容 |
|------|------|
| **通俗解释** | 用户在实战页选"周" → 切到"记录" Tab → 切回"实战" → 仍是"周" |
| **关联章节** | 技术方案 §5.14 |
| **关联 AC** | AC-014, BR-014 |
| **预计工时** | 0.5h |
| **文件位置** | （无需修改，仅验证） |
| **验证标准** | **集成测试**：选"周" → 模拟 Tab 切换（Navigator push/pop 或 IndexedStack 切换）→ 切回 → `state.klineTimeframe==week`（保持） |
| **TDD 步骤** | 🔴 写 Tab 切换集成测试 → 🟢 验证 Riverpod IndexedStack 自动保留 Provider 状态 → 🔵 不需重构（依赖现有架构） |
| **完成标准** | Tab 切换状态保持集成测试全绿 |

#### T5.3 换股后周期选择保留

| 字段 | 内容 |
|------|------|
| **通俗解释** | 用户在"月"线视图 → 换股到新股票 → 仍是月线视图（不重置为日线） |
| **关联章节** | 技术方案 §5.14, §5.8 |
| **关联 AC** | AC-019, BR-014 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart` |
| **验证标准** | **用例1（换股清缓存）**：换股 → 调 `_periodCache.clear(newSymbol)`。**用例2（周期字段保留）**：换股后 `state.klineTimeframe` 仍为换股前的值。**用例3（新股票按当前周期展示）**：换股后 K 线图按当前周期展示新股票数据 |
| **TDD 步骤** | 🔴 写 3 个换股测试 → 🟢 在换股回调中加 `_periodCache.clear(symbol)` → 🟢 验证 state.klineTimeframe 不被重置 → 🔵 不需重构 |
| **完成标准** | 换股 3 个场景全绿 |

---

### S6 - 业务规则验证

#### T6.1 切周期不写库 / 不触发业务逻辑

| 字段 | 内容 |
|------|------|
| **通俗解释** | 切周期纯粹是 UI 状态变化，不会偷偷存数据库、不会偷偷触发换股/条件单/清仓 |
| **关联章节** | 技术方案 §5.8 |
| **关联 AC** | AC-024, AC-025, BR-011, BR-012 |
| **预计工时** | 0.5h |
| **文件位置** | （验证 `setKlineTimeframe` 实现） |
| **验证标准** | **用例1（不调 DAO）**：mock 所有 DAO → 调 setKlineTimeframe → 0 个 DAO 方法被调用。**用例2（不调 Repository）**：mock 所有 Repository → 0 个方法被调用。**用例3（不触发换股/条件单/清仓）**：mock TradingService → 0 个交易/条件单/清仓方法被调用。**用例4（数据库无变化）**：用 in-memory DB 调 setKlineTimeframe → trades / training_sessions / positions 表行数无变化 |
| **TDD 步骤** | 🔴 写 4 个 mock 测试 → 🟢 验证 setKlineTimeframe 实现未调用任何"业务"方法 → 🔵 加注释说明纯前端 |
| **完成标准** | 4 个业务隔离测试全绿 |

---

### S7 - 端到端验证

#### T7.1 完整切换流程集成测试（包含 v1.2 验证）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 跑一遍完整流程：日 → 周 → 月 → 季 → 年 → 日，确认没崩、没残留、没漂移，日期范围一致 |
| **关联章节** | （验证整个技术方案） |
| **关联 AC** | AC-012, AC-026, AC-027, AC-020, AC-033~AC-040 |
| **预计工时** | 2h |
| **文件位置** | `integration_test/period_kline_switching_test.dart`（新建） |
| **验证标准** | **端到端用例1（5 周期依次切换）**：在真实 Widget 树中依次点 5 个选项 → K 线图每次都更新、5 类元素完整显示、无白屏、无崩溃。**用例2（切回不漂移）**：日 → 周 → 日 → 验证 currentDayIndex 不变、display 索引正确。**用例3（连点 5 次）**：0.5s 内连点 5 个选项 → 最终状态=最后点的、5 类元素完整、无残留中间态。**用例4（集成 5 类元素）**：在 5 周期下分别检查开盘/成本/买卖点/MA/副图指标全部正确渲染（不缺失、不错位）。**用例5（v1.2 日期范围同步）**：滑动 K 线图 → 日线和周月季年线显示到相同日期范围。**用例6（v1.2 指标对齐）**：在周线视图下 → 成交量/MACD 与周K线严格对齐 |
| **TDD 步骤** | 🔴 写 6 个端到端测试 → 🟢 运行测试、修复发现的问题 → 🔵 调优性能 |
| **完成标准** | 6 个端到端集成测试全绿 |

---

### S8 - 上证五周期同步

#### T8.1 上证数据五周期预加载

| 字段 | 内容 |
|------|------|
| **通俗解释** | 确保 `IndexDataCacheManager.preloadAllPeriods` 在股票预加载阶段被调用，一次性加载日/周/月/季/年五周期上证数据 |
| **关联章节** | 技术方案 §5.10 |
| **关联 AC** | AC-028, BR-016 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart` |
| **验证标准** | **用例1（五周期预加载）**：进入实战页 → `IndexDataCacheManager.preloadAllPeriods` 被调用，参数为 `000001.XSHG` + 股票数据日期范围。**用例2（缓存检查）**：预加载完成后 → `getCachedDataByPeriod('000001.XSHG', 'quarter')` 返回非空列表。**用例3（年线缓存）**：预加载完成后 → `getCachedDataByPeriod('000001.XSHG', 'year')` 返回非空列表 |
| **TDD 步骤** | 🔴 写 3 个预加载测试 → 🟢 验证 `_preloadShanghaiIndexData` 调用 `preloadAllPeriods` → 🔵 不需重构 |
| **完成标准** | 上证五周期预加载 3 个场景全绿 |

#### T8.2 切换周期时上证同步

| 字段 | 内容 |
|------|------|
| **通俗解释** | 确保 `setKlineTimeframe` 切换股票周期时，`shanghaiIndexPeriod` 同步更新，上证柱线图随股票周期切换 |
| **关联章节** | 技术方案 §5.8, §5.10 |
| **关联 AC** | AC-030, BR-018 |
| **预计工时** | 0.5h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart` |
| **验证标准** | **用例1（季K同步）**：股票切换到季K → `state.shanghaiIndexPeriod == '季K'`。**用例2（年K同步）**：股票切换到年K → `state.shanghaiIndexPeriod == '年K'`。**用例3（上证数据切换）**：切换周期后 → `displayShanghaiIndexData()` 返回对应周期数据 |
| **TDD 步骤** | 🔴 写 3 个同步测试 → 🟢 验证 `setKlineTimeframe` 正确设置 `shanghaiIndexPeriod`（季K/年K）→ 🔵 不需重构 |
| **完成标准** | 上证周期同步 3 个场景全绿 |

#### T8.3 上证与股票K线日期对齐（v1.2 核心）

| 字段 | 内容 |
|------|------|
| **通俗解释** | 确保上证柱线图与股票K线使用**相同的日期匹配逻辑**，在同一X轴位置垂直对齐 |
| **关联章节** | 技术方案 §5.10 (v1.2) |
| **关联 AC** | AC-032, AC-040, BR-020, BR-024 |
| **预计工时** | 1h |
| **文件位置** | `lib/features/battle/providers/battle_provider.dart`, `lib/features/battle/widgets/kline_chart_container.dart` |
| **实现要点** | ① 使用同一个 `_periodCache` 缓存实例聚合上证数据；② 调用 `displayShanghaiIndexData(displayState)` 传入 `DisplayKlineState`；③ 使用 `visibleStartDate`/`visibleEndDate` 过滤；④ 验证长度一致 |
| **验证标准** | **用例1（共享缓存）**：验证上证和股票使用同一个 `_periodCache` 实例。**用例2（日期匹配）**：股票第N根K线对应日期T → 上证第N根柱线也对应日期T。**用例3（长度一致）**：`displayShanghaiIndexData()` 返回数据长度 == `displayKlineData.length`。**用例4（周线切换）**：切换到周K → 上证柱线图同步切换到周线。**用例5（滑动同步）**：滑动K线图 → 上证柱线图同步更新 |
| **TDD 步骤** | 🔴 写 5 个对齐测试 → 🟢 验证 `displayShanghaiIndexData` 按日期过滤 → 🟢 验证 `_periodCache` 复用 → 🔵 集成测试 |
| **完成标准** | 上证与股票K线日期对齐 5 个场景全绿 |

---

## 4. 任务工时汇总

| 切片 | 任务数 | 预计工时 |
|------|-------|---------|
| S0 基础设施 | 1 | 0.5h |
| S1 5 周期聚合 | 3 | 3h |
| S2 周期切换联动 | 4 | 4h |
| **S2b 可视化范围同步 (v1.2)** | **4** | **4h** |
| S3 状态层贯通 | 3 | 2h |
| S4 UI 集成 | 4 | 2.5h |
| S5 多场景兼容 | 3 | 1.5h |
| S6 业务规则验证 | 1 | 0.5h |
| **S6b 指标严格对齐 (v1.2)** | **2** | **2.5h** |
| **S6c 虚线按日线定位 (v1.2)** | **2** | **1.5h** |
| S7 端到端测试 | 1 | 2h |
| S8 上证五周期同步 | 3 | 2h |
| **合计** | **28** | **26h ≈ 3.25 人天** |

---

## 5. AC 覆盖追溯

| AC 编号 | 关联任务 |
|---------|---------|
| AC-001 (选择器显示) | T4.1, T4.3 |
| AC-002 (默认"日") | T0.1, T3.1, T4.1 |
| AC-003 (切到"周") | T1.1 |
| AC-004 (切到"月/季/年") | T1.1 |
| AC-005 (切周期不影响 currentDayIndex) | T2.2, T3.2 |
| AC-006 ("下一步"按日推进) | T2.2 |
| AC-007 (开盘价虚线联动) | T2.1, T3.1 |
| AC-008 (成本价虚线跨周期一致) | T2.1, T3.1 |
| AC-009 (买卖点位置) | T2.1, T2.2 |
| AC-010 (MA5 永远是 5 天) | T2.3 |
| AC-011 (副图指标) | T2.3 |
| AC-012 (切换无刷新) | T1.3, T3.3, T7.1 |
| AC-013 (复盘支持) | T5.1 |
| AC-014 (Tab 切换状态保持) | T3.1, T5.2 |
| AC-015 (年/季视图数据量极少) | T2.4 |
| AC-016 (单周/单月 1 个交易日) | T1.2 |
| AC-017 (复盘 "下一步" 禁用) | T5.1 |
| AC-018 (训练已结束切周期) | T2.4 |
| AC-019 (换股后周期保留) | T3.1, T5.3 |
| AC-020 (快连点防抖) | T1.3, T4.2, T7.1 |
| AC-021 (加载微提示) | T3.1, T3.2, T4.4 |
| AC-022 (5 选项固定) | T0.1, T4.1 |
| AC-023 (聚合规则严格) | T1.1 |
| AC-024 (不写库) | T6.1 |
| AC-025 (不触发业务) | T6.1 |
| AC-026 (5 类元素完整) | T2.1, T7.1 |
| AC-027 (切回不漂移) | T2.2, T3.2, T7.1 |
| AC-028 (上证五周期预加载) | T8.1 |
| AC-029 (上证日线聚合) | T8.1 |
| AC-030 (周期切换上证同步) | T8.2 |
| AC-031 (换股上证同步) | T8.1, T8.3 |
| AC-032 (上证与股票K线对齐) | T8.3 |
| **AC-033 (初始化显示范围一致)** | **T2.5, T2.6** |
| **AC-034 (左移滑动范围同步)** | **T2.5** |
| **AC-035 (日线索引不直接映射)** | **T2.5** |
| **AC-036 (滑动时所有周期同步)** | **T2.5, T2.6** |
| **AC-037 (训练推进时范围同步)** | **T2.5, T2.6** |
| **AC-038 (成交量与K线对齐)** | **T2.7** |
| **AC-039 (MACD与K线对齐)** | **T2.8** |
| **AC-040 (上证与股票K线日期对齐)** | **T8.3** |
| **AC-041 (开盘价虚线按日线定位)** | **T2.9, T2.10** |
| **AC-042 (成本价虚线按日线定位)** | **T2.9, T2.10** |
| **AC-043 (训练推进时虚线跟随移动)** | **T2.9, T2.10** |

**AC 覆盖率**：43/43 = 100% ✅

---

## 6. 实施顺序建议

**Phase A（核心引擎）**：S0 → S1 → S2
- 完成聚合引擎 + 衍生 display 状态
- 全部单测可独立运行，无需 UI

**Phase B（可视化范围同步 + 指标对齐 v1.2）**：S2b → S6b
- 添加 `_computeDisplayRange` 日期匹配算法
- 添加 `_buildDisplayVolumes/Macd` 等指标对齐方法
- 全部单测可独立运行

**Phase C（状态层 + UI 集成）**：S3 → S4
- Provider 集成 + UI 渲染
- 完成后可在真机/模拟器看到周期选择器并能切换

**Phase D（兼容 + 业务规则）**：S5 → S6
- 多场景兼容 + 业务隔离验证
- 修复发现的问题

**Phase E（上证五周期同步）**：S8
- 上证数据五周期预加载 + 周期切换同步 + K线日期对齐
- 确保上证与股票周期同步

**Phase F（端到端）**：S7
- 集成测试 + 性能调优
- 准备发布

**Phase G（回归测试）**：⚠️ 重要
- 运行全量回归测试清单
- 验证已实现功能不受影响
- 重点测试：上证日期与K线精准对应、股票日期与K线精准对应

---

## 7. 风险与缓解（已识别）

| 风险 | 应对任务 | 缓解措施 |
|------|---------|---------|
| `_pickLastValueOfPeriod` 取点逻辑错 | T2.3 | 写 4 个测试用例 + 集成测试 T7.1 |
| `_mapDayIndexToDisplayIndex` 跨月定位错 | T2.2 | 5 个测试用例（边界/正常/切回不漂移） |
| 现有 KLineChart 接收 displayKlineData 渲染异常 | T2.1 + T4.3 | 集成测试 + 实际跑模拟器 |
| 切周期时触发整页重绘卡顿 | T3.3 | 用 `ref.watch(..., (s) => s.klineTimeframe)` 精确订阅 |
| 复盘模式下 PeriodSelector 被错误禁用 | T5.1 | 显式 widget 测试 |
| 上证季线/年线数据缺失或聚合错误 | T8.1 | 验证 `preloadAllPeriods` 返回完整五周期数据 |
| **日线与周月季年线日期范围不一致 (v1.2)** | **T2.5, T2.6** | **`_computeDisplayRange` 日期匹配算法，AC-033~AC-037 验证** |
| **成交量/MACD 与 K 线错位 (v1.2)** | **T2.7, T2.8** | **`_buildDisplayVolumes/Macd` 对齐方法，AC-038~AC-039 验证** |
| **上证与股票 K 线日期错位 (v1.2)** | **T8.3** | **日期过滤算法 + 长度一致性检查，AC-040 验证** |
| **修改破坏已实现的上证数据功能** | **Phase G 回归测试** | **运行回归测试清单，确保上证与股票K线精准对应** |
| **修改破坏已实现的股票K线数据功能** | **Phase G 回归测试** | **运行回归测试清单，确保日线数据准确** |

---

## 8. 附录：变更记录

| 日期 | 变更内容 | 原因 |
|------|---------|------|
| 2026-06-14 | **v1.5 更新**：新增 S2e 周月季年缩小行为切片，涵盖 AC-B1-012~AC-B1-013 | 明确周月季年缩小到最小显示全部预加载数据、随训练推进动态扩展 |
| 2026-06-13 | **v1.4 实现**：根据本次对话完成代码实现，添加 `_getPeriodDisplayData` 和 `_mapDayIndexToDisplayIndex` 方法实现滑动/缩放时指标同步 | 实现周月季年线滑动/缩放时指标同步功能，修复滑动边界提醒、指标按周期聚合、不显示未来数据等 Bug |
| 2026-06-13 | **v1.3 新增**：新增 S2d 周期动态显示逻辑切片（T2.11~T2.12)，新增 11 条验收标准（AC-B1-001~AC-B1-011） | 明确当前未完成周期的动态显示、指标实时更新、历史周期凝固、不显示未来数据等逻辑 |
| 2026-06-13 | **v1.2 补充更新**：新增 S6c 虚线按日线定位（S2.9~S2.10）、新增 AC-041~AC-043、BR-025、回归测试策略（Phase G） | 明确成本线和开盘价虚线按日线推进位置展示，添加回归测试机制保护已实现功能 |
| 2026-06-13 | **v1.2 大版本更新**：新增 S2b 可视化范围精确同步（S2.5~S2.6）、S6b 指标严格对齐（S2.7~S2.8），共 4 个新任务，8 个新 AC（AC-033~AC-040） | 修复周月季年线与日线索引错位问题，确保可视化范围精确同步、指标严格对齐 |
| 2026-06-13 | 新增 S8 上证五周期同步切片（T8.1~T8.3），补充 AC-028~AC-032 覆盖 | 与"换股随机性与上证走势同步"需求统一对齐，扩展上证数据支持五周期 |
|------|---------|------|
| 2026-06-12 | 初始版本，完成多周期 K 线切换 TDD 任务清单 | 基于 REQ-055 需求文档 + 技术方案拆分 |
