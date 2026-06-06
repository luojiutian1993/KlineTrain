# 条件单功能（网格交易） — TDD 开发任务清单

> **文档版本**: v1.0
> **创建日期**: 2026-06-06
> **关联 REQ**: [REQ-054](../../project/需求总览.md#req-054)
> **关联需求文档**：[条件单功能-网格交易-需求.md](./条件单功能-网格交易-需求.md)
> **关联技术方案**：[条件单功能-网格交易-技术方案.md](./条件单功能-网格交易-技术方案.md)
> **关联 AC 总数**: 29 条

---

## 切片策略说明

本任务清单按**垂直切片**原则组织：每个切片对应一个完整的用户行为，**穿透所有技术层**（数据 → 服务 → UI），完成后即可端到端验证。共 7 个切片（含 1 个基础设施层）。

## 任务统计

| 切片 | 切片名称 | 任务数 | 关联 AC | 关键路径 |
|------|---------|-------|---------|---------|
| Phase 0 | 基础设施：网格数据模型与工具 | 4 | 跨切片 | 🔒 |
| Phase 1 | 创建网格条件单（弹框+表单+提交） | 6 | AC-CO-001~005, 027 | 🔒 |
| Phase 2 | 网格可视化（K线图叠加层） | 3 | AC-CO-006~009 | |
| Phase 3 | 监控与触发（下一步自动成交） | 5 | AC-CO-010~017 | 🔒 ⚠️ |
| Phase 4 | 管理条件单（我的条件单列表） | 4 | AC-CO-018~020 | |
| Phase 5 | 训练结束/换股联动 | 4 | AC-CO-021~022, 026 | |
| Phase 6 | 复盘只读 + 训练报告 | 3 | AC-CO-025 | |
| Phase 7 | 性能与端到端测试 | 3 | AC-CO-024, 028~029 | |
| **合计** | | **32** | **29** | |

> **图例**：🔒 关键路径（被多切片依赖） ⚠️ 技术难点

## 依赖关系图

```mermaid
graph TD
    P0[Phase 0: 基础设施]:::critical
    P1[Phase 1: 创建网格]:::critical
    P2[Phase 2: 网格可视化]
    P3[Phase 3: 监控与触发]:::critical
    P4[Phase 4: 管理条件单]
    P5[Phase 5: 训练结束联动]
    P6[Phase 6: 复盘只读]
    P7[Phase 7: 性能与端到端]

    P0 --> P1
    P1 --> P2
    P1 --> P3
    P1 --> P4
    P3 --> P5
    P4 --> P5
    P4 --> P6
    P3 --> P7
    P5 --> P7
    P6 --> P7

    classDef critical fill:#ffebee,stroke:#d32f2f,stroke-width:2px
```

---

## Phase 0：基础设施（数据模型与工具）

> **切片目标**：建立网格交易底层数据模型与算法工具，所有后续切片都依赖此层。
> **完成标准**：网格参数计算、校验、JSON 编解码可独立测试，无 UI 依赖。

### 任务 P0-1：创建 GridOrderConfig 与 GridLevel 模型

- **文件**：`lib/features/battle/models/grid_order_config.dart` / `grid_level.dart`
- **通俗解释**：建一个"网格参数容器"，把"价格区间、涨跌比例、委托股数"等参数打包成一个对象。
- **关联**：技术方案 §3.2 / AC-CO-003
- **验证标准**（TDD-RED 阶段输入）：
  - ✅ `GridOrderConfig(symbol, basePrice, upperPrice, lowerPrice, upliftType, upliftValue, ...)` 构造成功
  - ✅ 访问任意字段返回预期值
  - ✅ `GridLevel(index, side: buy, price, quantity, state: pending)` 构造成功
  - ✅ `GridLevel.copyWith(state: triggered)` 返回新对象且 `original.state == pending`
  - ✅ `GridLevel.markFailed(reason: 'empty_position', atDayIndex: 50)` 返回失败状态对象
  - ✅ `GridLevel.isBoundary == true` 当且仅当 `index == 0` 或 `price == upperPrice/lowerPrice`

### 任务 P0-2：实现 GridOrderCalculator 档位计算

- **文件**：`lib/features/battle/services/grid_order_calculator.dart`
- **通俗解释**：根据用户输入的"基准价/上下限/涨跌比例"，算出所有要触发买卖的价格档位（如 18.92、19.91、20.90）。
- **关联**：技术方案 §3.3 / AC-CO-003
- **验证标准**：
  - ✅ basePrice=19.91, uplift=5% ratio, 上涨 1 档 → sellPrice ≈ 20.9055（精度 4 位）
  - ✅ basePrice=19.91, downlift=5% ratio, 下跌 1 档 → buyPrice ≈ 18.9145
  - ✅ 上涨档 sellPrice > upperPrice 时停止，不再生成
  - ✅ 下跌档 buyPrice < lowerPrice 时停止
  - ✅ 上涨/下跌最多各 6 档（硬上限）
  - ✅ 价格上涨类型为 `price` 时，sellPrice = previous + upliftValue（不是百分比）
  - ✅ multiplierEnabled=true 时，第 i 档 quantity = baseQuantity × min(i+1, 5)
  - ✅ multiplierEnabled=false 时，所有档 quantity = baseQuantity

### 任务 P0-3：实现 GridParamValidator 参数校验

- **文件**：`lib/features/battle/services/grid_param_validator.dart`
- **通俗解释**：在用户提交前自动检查"区间写反了"、"股数不是 100 的倍数"、"比例超出范围"等错误。
- **关联**：技术方案 §3.4 / AC-CO-004
- **验证标准**：
  - ✅ lowerPrice=10, upperPrice=20 → valid
  - ✅ lowerPrice=20, upperPrice=10 → errors['range'] = '最低价必须小于最高价'
  - ✅ basePrice=15, range=[10,20] → valid
  - ✅ basePrice=5, range=[10,20] → errors['base'] = '基准价必须在价格区间内'
  - ✅ quantity=100 → valid
  - ✅ quantity=50 → errors['quantity'] = '委托股数必须为 100 的正整数倍'
  - ✅ quantity=0 → errors['quantity']
  - ✅ quantity=-100 → errors['quantity']
  - ✅ upliftValue=0.0001 (ratio) → valid（边界）
  - ✅ upliftValue=0.5 (ratio) → valid（边界）
  - ✅ upliftValue=0.5+0.0001 (ratio) → errors['uplift']
  - ✅ upliftValue=100 (price) → valid（边界）
  - ✅ upliftValue=100.01 (price) → errors['uplift']
  - ✅ pullbackValue=0.05, enabled=true → valid（边界）
  - ✅ pullbackValue=0.06, enabled=true → errors['pullback']

### 任务 P0-4：实现 GridJsonCodec 编解码

- **文件**：`lib/features/battle/services/grid_json_codec.dart`
- **通俗解释**：把"网格档位列表"和"失败信息"打包成 JSON 字符串存数据库，读取时还原。
- **关联**：技术方案 §2.2 / AC-CO-029
- **验证标准**：
  - ✅ `encodeLevels([l1, l2, l3])` 返回合法 JSON 字符串
  - ✅ `decodeLevels(encoded)` 返回的对象列表与原始列表 `==` 字段相等
  - ✅ `decodeLevels('invalid json')` 抛出 `FormatException` 而非崩溃
  - ✅ `decodeLevels('')` 返回空列表
  - ✅ `encodeFailedReason('empty_position', 50)` → `{"levelIndex":-1,"reason":"empty_position","atDayIndex":50}`
  - ✅ `decodeFailedReasons(reasons)` 反向解析

---

## Phase 1：创建网格条件单

> **切片目标**：用户可点击"条件单"按钮 → 弹框 → 填表 → 提交 → 条件单入库。
> **完成标准**：完整走通"创建条件单"用户行为，K线图叠加层基础结构搭建。
> **依赖**：Phase 0

### 任务 P1-1：创建 TradeDao 新增方法

- **文件**：`lib/data/database/daos/trade_dao.dart`
- **通俗解释**：在数据库操作层加 2 个方法（按 session+type 查询、更新条件单），让上层代码能正确读写。
- **关联**：技术方案 §4.4 / AC-CO-018
- **验证标准**：
  - ✅ `getSessionOrdersByType(1, 'grid')` → 返回该 session 的 grid 类型条件单列表
  - ✅ `getSessionOrdersByType(1, 'grid')` 按 createdAt 倒序
  - ✅ `getSessionOrdersByType(1, 'take_profit')` → 返回空列表
  - ✅ `updateConditionalOrder(1, ConditionalOrdersCompanion(...))` → 返回 1
  - ✅ `updateConditionalOrder(999, ...)` → 返回 0（不存在的 id）
  - ✅ `getUserOrders(1, status: 'active')` → 现有逻辑保留，向后兼容

### 任务 P1-2：实现 ConditionalOrderNotifier Riverpod 状态

- **文件**：`lib/features/battle/providers/conditional_order_provider.dart`
- **通俗解释**：建一个"条件单管家"，统一管理当前 session 所有条件单的状态（活跃/已触发/失败/过期），弹框、K线图都用它。
- **关联**：技术方案 §3.6 / AC-CO-018
- **验证标准**：
  - ✅ 创建 `ConditionalOrderNotifier` 后，初始 state 包含空列表
  - ✅ `createGridOrder(config)` → 写 DB + 触发 refresh，state.activeOrders + 1
  - ✅ `cancelOrder(1)` → DB status='cancelled' + state 中该订单移到 expiredOrders
  - ✅ `refresh(sessionId)` → 重新从 DB 加载全部分类
  - ✅ `levelsByOrderId` getter 返回 `Map<int, List<GridLevel>>`，可被 K线图监听
  - ✅ 同时存在 2 个 orderId 时，map 包含 2 个 key

### 任务 P1-3：创建 ConditionalOrderSheet 弹框 + Tabs 骨架

- **文件**：`lib/features/battle/widgets/conditional_order/conditional_order_sheet.dart`
- **通俗解释**：弹出条件单面板，顶部 3 个 Tabs（网格交易/止盈止损/条件买卖），点击后两个 Tab 无效并提示"敬请期待"。
- **关联**：技术方案 §5.2 / AC-CO-001, 002, 023
- **验证标准**：
  - ✅ 弹框高度 70% 屏高，下拉可关闭
  - ✅ 默认进入"网格交易" Tab
  - ✅ 三个 Tab 文本/顺序与需求截图一致
  - ✅ 点击"止盈止损" Tab → 不切换内容，仍显示"网格交易"，并 Toast 提示"敬请期待"
  - ✅ 点击"条件买卖" Tab → 同上
  - ✅ 弹框关闭后，K线图状态不变

### 任务 P1-4：实现 PlaceholderTab 占位组件

- **文件**：`lib/features/battle/widgets/conditional_order/tabs/placeholder_tab.dart`
- **通俗解释**：为"止盈止损/条件买卖"两个 Tab 提供"敬请期待"占位内容。
- **关联**：技术方案 §5.1 / AC-CO-023
- **验证标准**：
  - ✅ 渲染时显示居中插画 + "该策略即将上线，敬请期待"
  - ✅ Tab 角标显示 🔒 图标
  - ✅ Tab 点击事件被父级拦截，不切换到此 Tab

### 任务 P1-5：实现 GridForm 表单组件

- **文件**：`lib/features/battle/widgets/conditional_order/grid/grid_form.dart` + `grid_form_controller.dart`
- **通俗解释**：网格交易条件单的所有输入字段（价格区间、基准价、涨跌类型、回落/反弹、委托股数、倍数）。
- **关联**：技术方案 §5.3 / AC-CO-003, 004
- **验证标准**：
  - ✅ 字段顺序与需求 §8.1 完全一致
  - ✅ 默认值：basePrice=当前价、uplift=downlift=5%、quantity=100、回落/反弹/倍数=关闭
  - ✅ 输入 lowerPrice > upperPrice → 显示红色错误："最低价必须小于最高价"
  - ✅ 输入 quantity=50 → 显示红色错误："委托股数必须为 100 的正整数倍"
  - ✅ 输入有效时，"提交"按钮启用
  - ✅ 输入任一无效时，"提交"按钮禁用
  - ✅ "按比例" / "按价格" 单选切换时，输入框后缀从 "%" 切换为 "元"
  - ✅ 回落卖出开启 → 出现 0%~5% 阈值输入框

### 任务 P1-6：在 TradingPanel 接入"条件单"按钮

- **文件**：`lib/features/battle/battle_screen.dart`（TradingPanel 区域）
- **通俗解释**：在实战页面交易操作区找到"条件单"按钮，挂上点击事件，弹 ConditionalOrderSheet。
- **关联**：技术方案 §7.3 / AC-CO-001, 025
- **验证标准**：
  - ✅ 训练模式（非复盘）下显示"条件单"按钮
  - ✅ 复盘模式下不显示该按钮
  - ✅ 训练结束后（isFinalized=true）按钮禁用
  - ✅ 点击按钮 → 弹 ConditionalOrderSheet
  - ✅ 弹框关闭后，TradingPanel 仍正常显示

---

## Phase 2：网格可视化（K线图叠加层）

> **切片目标**：用户创建条件单后，K线图立即展示上下边界横线、网格步长虚线、档位状态标记。
> **完成标准**：网格叠加层实时跟随状态变化，**不修改** `_drawTradePoints` 函数。
> **依赖**：Phase 0, 1

### 任务 P2-1：实现 GridOverlayPainter 基础绘制

- **文件**：`lib/features/battle/widgets/conditional_order/grid_chart_overlay.dart`
- **通俗解释**：在 K线图上层画"网格价格区间"的横线和虚线，像不像券商软件的网格交易图。
- **关联**：技术方案 §5.4 / AC-CO-006, 007
- **验证标准**：
  - ✅ 输入空 levelsMap → 绘制空（无视觉）
  - ✅ 输入 1 个 orderId 含 6 档 levels → 绘制 2 条边界实线 + 4 条中间虚线
  - ✅ 上/下边界线为 `AppColors.chartBlue` 实线，宽度 1px
  - ✅ 中间网格线为浅灰虚线，宽度 0.5px
  - ✅ 虚线贯穿整个图表宽度
  - ✅ price=20.90 转换为 Y 坐标时使用对数坐标（与 K线图一致）

### 任务 P2-2：实现档位状态标记（✓/⊘）

- **文件**：`lib/features/battle/widgets/conditional_order/grid_chart_overlay.dart`（续）
- **通俗解释**：当某档位触发成功画 ✓ 绿色，失败画 ⊘ 红色，让用户一眼看出"哪些档已经成交/失败"。
- **关联**：技术方案 §5.4 / AC-CO-008
- **验证标准**：
  - ✅ level.state=triggered → 该档虚线变实线绿色 + 右端 ✓
  - ✅ level.state=failed → 该档虚线变实线红色 + 右端 ⊘
  - ✅ level.state=pending → 保持浅灰虚线
  - ✅ 标记位置在 K线图右侧 5px 内
  - ✅ 字体 8pt、加粗

### 任务 P2-3：与 K线图 Stack 集成 + IgnorePointer 隔离

- **文件**：`lib/features/battle/battle_screen.dart`（KLineChartContainer 区域）
- **通俗解释**：把网格叠加层盖在 K线图上，但保证不阻挡用户的拖动/缩放/点击操作。
- **关联**：技术方案 §5.4 / AC-CO-009
- **验证标准**：
  - ✅ 叠加层覆盖在 K线图上层（z-order 正确）
  - ✅ 叠加层使用 `IgnorePointer` 包裹，K线图拖动/缩放不受影响
  - ✅ 取消条件单后，叠加层立即消失（监听 conditionalOrderProvider）
  - ✅ 换股/训练清算时，叠加层清除

---

## Phase 3：监控与触发（核心）

> **切片目标**：用户点"下一步"后，系统自动检查所有 active 网格条件单，符合的档位按规则触发买卖。
> **完成标准**：网格触发的成交复用 TradePoint 渲染，K线图视觉与手动买卖**像素级一致**。
> **依赖**：Phase 0, 1, 2

### 任务 P3-1：实现 ConditionOrderChecker 档位检查核心逻辑

- **文件**：`lib/features/battle/services/condition_order_checker.dart`
- **通俗解释**：检查引擎，根据当日 K 线的最高/最低价判断哪些网格档位应该触发。
- **关联**：技术方案 §3.5 / AC-CO-010, 011, 012
- **验证标准**：
  - ✅ 输入 1 条 active 网格含 4 档（2 卖 2 买），当日 K线 high=21, low=18 → 卖档 1 触达（price=20.90 ≤ 21）
  - ✅ 当日 K线 high=20.5 → 卖档 1 不触达（20.90 > 20.5）
  - ✅ 当日 K线 low=19 → 买档 1 不触达（19.5 > 19, 假设 price=19.5）
  - ✅ 上涨档 type=ratio 时，5% 触达价为 basePrice × 1.05
  - ✅ 上涨档 type=price 时，5 元 触达价为 basePrice + 5
  - ✅ 同一 K线多次调用 checkAll()，第二次返回空结果（同根 K线不重复检查）

### 任务 P3-2：实现资源校验与失败标记

- **文件**：`lib/features/battle/services/condition_order_checker.dart`（续）
- **通俗解释**：当某档触发时，自动检查"有没有持仓可卖"、"有没有钱可买"，不满足时跳过该档并标记失败。
- **关联**：技术方案 §3.5 / AC-CO-016, 017
- **验证标准**：
  - ✅ 卖档触达，但持仓=0 → 该档状态变 failed，failedReasons 追加 `{levelIndex, reason:'empty_position', atDayIndex}`
  - ✅ 卖档触达，持仓=50，quantity=100 → 触发条件：status 仍 failed（不足 100）
  - ✅ 买档触达，余额=1000，price=10×100×1.0003=1000.3 → failed
  - ✅ 买档触达，余额=2000 → 正常触发
  - ✅ 失败时不抛异常、不卡死，checkAll 继续处理下一档
  - ✅ 失败信息存到 `parameters.failedReasons` JSON
  - ✅ K线图该档位立即显示 ⊘ 标记

### 任务 P3-3：实现交易执行 + TradePoint 生成

- **文件**：`lib/features/battle/services/condition_order_checker.dart`（续）
- **通俗解释**：满足条件的档位自动下单，复用现有买卖入口，自动在 K线图上画出 B/S 标记。
- **关联**：技术方案 §3.5 / AC-CO-010, 011, 012, 028
- **验证标准**：
  - ✅ 触发的买档调用 `BattleTradingService.buy(state, levelPrice, levelQty)`，成功时返回 `newTradePoint`
  - ✅ 触发的卖档调用 `BattleTradingService.sell(state, levelPrice, levelQty)`，成功时返回 `newTradePoint`
  - ✅ `newTradePoint` 被加入 `state.tradePoints`（BattleProvider 处理）
  - ✅ trades 表写入：`type='buy'/'sell'`, `orderType='limit'`, `triggerSource='grid'`
  - ✅ 同一 K线上同一档位不会成交两次（state 立即更新为 triggered）
  - ✅ **不修改** `_drawTradePoints` 函数（代码审查验证）
  - ✅ K线图渲染调用同一个 `_drawTradePoints`，条件单触发与手动触发的 B/S 标记**像素级一致**

### 任务 P3-4：实现回落/反弹校验

- **文件**：`lib/features/battle/services/condition_order_checker.dart`（续）
- **通俗解释**：用户开启"回落卖出"时，价格涨到档位后还要回落到指定幅度才真正成交，防止"刚涨就卖被打脸"。
- **关联**：技术方案 §3.5 / AC-CO-013, 014
- **验证标准**：
  - ✅ pullbackEnabled=true, pullbackValue=0.01, 当日 high=21, close=20.95 → 回落 0.0024 < 1% → 不成交
  - ✅ pullbackEnabled=true, pullbackValue=0.01, 当日 high=21, close=20.79 → 回落 0.01 → 成交
  - ✅ pullbackEnabled=false → 触达即成交（无论 close）
  - ✅ 不成交时该档保持 pending，下一日 high ≥ 档位时重新检查
  - ✅ bounceEnabled=true, bounceValue=0.01 当日 low=18, close=18.18 → 反弹 0.01 → 成交
  - ✅ 成交时按档位价（不是 close）执行

### 任务 P3-5：BattleProvider.nextDay 末尾接入监控

- **文件**：`lib/features/battle/providers/battle_provider.dart`
- **通俗解释**：在"下一步"按钮推进完成后，调用监控引擎检查所有条件单，并在 K线图上显示 B/S 标记。
- **关联**：技术方案 §4.1 / AC-CO-010, 028
- **验证标准**：
  - ✅ `_checkConditionalOrders` 在 `nextDay()` 末尾调用
  - ✅ 调用时机：`state.phase == TrainingPhase.closing` 时才触发
  - ✅ 复盘模式不触发（`isReplayMode=true` 时直接 return）
  - ✅ 训练已清算不触发（`isFinalized=true` 时 return）
  - ✅ 异步执行（`Future.microtask`），不阻塞 nextDay
  - ✅ 触发结果 Toast 提示："网格触发：买入 X 股 / 卖出 Y 股 / 失败 Z 档"
  - ✅ **不修改** `_drawTradePoints` 函数（代码审查验证）

---

## Phase 4：管理条件单

> **切片目标**：用户可查看"我的条件单"列表，了解每条条件单的状态、进度，进行取消操作。
> **完成标准**：完整走通"查看 + 取消"用户行为。
> **依赖**：Phase 1

### 任务 P4-1：实现 MyOrdersTab 主框架

- **文件**：`lib/features/battle/widgets/conditional_order/tabs/my_orders_tab.dart`
- **通俗解释**："我的条件单"列表页，展示当前 session 所有条件单。
- **关联**：技术方案 §5.1 / AC-CO-018
- **验证标准**：
  - ✅ 默认进入时显示"全部"分类
  - ✅ 列表按 createdAt 倒序
  - ✅ 列表为空时显示空状态插画
  - ✅ 每次打开弹框都重新从 DB 加载（不依赖缓存）
  - ✅ 触发/取消后列表实时刷新（监听 conditionalOrderProvider）

### 任务 P4-2：实现状态筛选 Chips

- **文件**：`lib/features/battle/widgets/conditional_order/tabs/my_orders_tab.dart`（续）
- **通俗解释**：5 个分类筛选（全部/活跃/已触发/失败/已过期），点击切换。
- **关联**：AC-CO-018
- **验证标准**：
  - ✅ 5 个 Chips 顺序与需求 §8.2 一致
  - ✅ 切换 Chips 时列表过滤
  - ✅ 当前选中 Chip 有高亮样式
  - ✅ 每个 Chip 后显示对应状态数量（如"活跃 (1)"）
  - ✅ 无该状态订单时显示 "(0)"

### 任务 P4-3：实现 GridOrderCard 卡片

- **文件**：`lib/features/battle/widgets/conditional_order/grid/grid_order_card.dart`
- **通俗解释**：单条条件单卡片，展示类型、状态、时间、价格区间、进度、操作按钮。
- **关联**：AC-CO-019
- **验证标准**：
  - ✅ 渲染字段：类型图标📊网格、状态标签（彩色）、创建时间、价格区间、委托股数、进度条、操作按钮
  - ✅ 进度条：已触发 X / 共 Y 档，可视化条填充 X/Y
  - ✅ status='active' → 显示"取消"按钮
  - ✅ status='triggered' → 显示"查看详情"按钮（本期弹详情，可后续扩展为抽屉）
  - ✅ status='cancelled'/'expired' → 不显示操作按钮
  - ✅ 状态标签颜色：active=蓝、triggered=绿、failed=橙、expired=灰、cancelled=红

### 任务 P4-4：实现取消条件单交互

- **文件**：`lib/features/battle/widgets/conditional_order/grid/grid_order_card.dart`（续） + `conditional_order_provider.dart`
- **通俗解释**：用户点"取消"后弹确认对话框，确认后条件单变 cancelled，K线图叠加层清除。
- **关联**：AC-CO-020
- **验证标准**：
  - ✅ 点击"取消" → 弹确认对话框："确定取消该网格条件单？"
  - ✅ 确认 → `ConditionalOrderNotifier.cancelOrder(orderId)` 调用
  - ✅ DB status='cancelled'，K线图叠加层立即清除该网格
  - ✅ 已触发的成交**不撤销**（trades 表不变）
  - ✅ 取消后"我的条件单"列表显示在"已过期"或"全部"分类
  - ✅ 取消操作不可恢复（无撤销功能）

---

## Phase 5：训练结束/换股联动

> **切片目标**：训练清算和换股时，active 条件单自动 expired；训练报告统计条件单使用情况。
> **完成标准**：训练记录包含条件单统计，K线图叠加层随状态变更。
> **依赖**：Phase 0, 1, 3, 4

### 任务 P5-1：训练清算时事务内 expired

- **文件**：`lib/features/battle/providers/battle_provider.dart`（_executeAutoLiquidation 内）
- **通俗解释**：训练结束时，账户清算是原子操作，条件单 expired 必须同时执行，不能"账户清了但条件单还活着"。
- **关联**：技术方案 §4.2 / AC-CO-021
- **验证标准**：
  - ✅ `_executeAutoLiquidation` 内的 DB 事务追加：`UPDATE conditional_orders SET status='expired' WHERE session_id=? AND status='active'`
  - ✅ 该 UPDATE 在同一事务内执行
  - ✅ 事务回滚时 expired 状态也回滚
  - ✅ 该 session 所有 active 条件单（不限 type）都变 expired
  - ✅ 已 triggered/cancelled/expired 条件单不受影响

### 任务 P5-2：换股时事务内 expired

- **文件**：`lib/features/battle/providers/battle_provider.dart`（_switchStock 内）
- **通俗解释**：用户换股时，旧的网格条件单属于旧股票，切换前必须清空。
- **关联**：技术方案 §4.3 / AC-CO-026
- **验证标准**：
  - ✅ `_switchStock` 内的 DB 事务追加同样的 expired UPDATE
  - ✅ K线图叠加层随新股票一起重置
  - ✅ 换股后"我的条件单"列表显示"已过期"分类
  - ✅ 换股后用户可立即创建新股票的条件单

### 任务 P5-3：saveTrainingRecord 统计字段

- **文件**：`lib/features/battle/providers/battle_provider.dart`（saveTrainingRecord 内）
- **通俗解释**：训练记录保存时，统计"用了几个条件单、触发了几个、失败了几个"，写入 training_sessions 表。
- **关联**：技术方案 §6.1 / AC-CO-022
- **验证标准**：
  - ✅ `conditionOrderCount = 该 session 所有条件单数`
  - ✅ `conditionOrderTriggered = status='triggered' 的数量`
  - ✅ `conditionOrderFailed = 解析 parameters 包含 'failed' 的数量`
  - ✅ 写入 `training_sessions.conditionOrderCount` / `conditionOrderTriggered` 字段
  - ✅ 统计完成后立即返回训练详情页

### 任务 P5-4：训练报告 UI 扩展（条件单贡献区块）

- **文件**：`lib/features/mine/training_history/training_detail_screen.dart`
- **通俗解释**：复盘页/训练报告新增"条件单贡献"区块，让用户看到条件单在这次训练中的表现。
- **关联**：AC-CO-022
- **验证标准**：
  - ✅ 在训练报告合适位置新增"条件单贡献"区块
  - ✅ 显示字段：使用数、触发数、失败数、网格盈亏
  - ✅ 网格盈亏 = ∑ grid 触发的 (sell.profit - buy.profit)
  - ✅ 使用数为 0 时隐藏该区块
  - ✅ 失败数 > 0 时显示橙色标签"X 档失败"

---

## Phase 6：复盘只读

> **切片目标**：用户复盘历史训练时，条件单按钮隐藏，但 K线图叠加层和 B/S 标记正常显示。
> **完成标准**：复盘模式不创建/编辑条件单，但可视化完整保留。
> **依赖**：Phase 0, 1, 2, 4

### 任务 P6-1：复盘模式条件单按钮隐藏

- **文件**：`lib/features/battle/battle_screen.dart`（TradingPanel 区域）
- **通俗解释**：复盘模式不支持创建新条件单，所以"条件单"按钮要藏起来。
- **关联**：技术方案 §7.3 / AC-CO-025
- **验证标准**：
  - ✅ `state.isReplayMode == true` 时，"条件单"按钮不渲染
  - ✅ 训练模式（非复盘）正常显示
  - ✅ 切换到复盘模式后，按钮立即消失

### 任务 P6-2：复盘页 K线图叠加层渲染

- **文件**：`lib/features/mine/training_history/training_detail_screen.dart`（_buildKlineChart 内）
- **通俗解释**：用户在复盘页看历史训练时，当时创建的网格叠加层（包括已触发/失败状态）应该正常显示。
- **关联**：技术方案 §7.2 / AC-CO-025
- **验证标准**：
  - ✅ 加载训练详情时，从 DB 读取该 session 所有 grid 条件单
  - ✅ 解码 `parameters` JSON 还原 `levelsByOrderId`
  - ✅ K线图覆盖 `GridChartOverlay`，展示当时的网格
  - ✅ 已触发的 ✓ 标记和失败的 ⊘ 标记都保留
  - ✅ 复盘页不支持点击/拖动叠加层

### 任务 P6-3：复盘时 TradePoint 复用

- **文件**：`lib/features/mine/training_history/training_detail_screen.dart`（_getDisplayTradePoints）
- **通俗解释**：复盘页的"买/卖"标记应该把条件单触发的成交也算进去，让用户看到完整的交易历史。
- **关联**：AC-CO-029
- **验证标准**：
  - ✅ `_getDisplayTradePoints` 包含 `triggerSource='grid'` 的 trades
  - ✅ **不修改** TradePoint 模型本身
  - ✅ B/S 标记在复盘页与训练时完全一致
  - ✅ 复盘详情页的交易列表（如果有）区分 triggerSource

---

## Phase 7：性能与端到端测试

> **切片目标**：验证整个功能在压力下流畅运行，覆盖核心 AC。
> **完成标准**：所有 29 条 AC 都有对应测试用例，关键路径全绿。
> **依赖**：Phase 0~6

### 任务 P7-1：性能基准测试

- **文件**：`test/features/battle/grid_performance_test.dart`
- **通俗解释**：测一下"200 笔成交时 K线图是否还流畅"，确保网格交易不会让 App 卡死。
- **关联**：AC-CO-024
- **验证标准**：
  - ✅ 模拟 200 个 TradePoint，K线图滑动帧率 ≥ 50fps（用 `flutter_test` 的 `WidgetTester.runAsync` 测量）
  - ✅ 模拟 3 个网格条件单 × 12 档 = 36 个虚拟档位，`checkAll` 耗时 < 50ms
  - ✅ 内存占用增量 < 30MB
  - ✅ 测试结果在 CI 中可通过 `flutter test` 验证

### 任务 P7-2：视觉一致性回归测试

- **文件**：`test/features/training/kline_chart_test.dart`（追加）
- **通俗解释**：确保条件单触发的 B/S 标记和手动触发的一模一样，**像素级**。
- **关联**：AC-CO-028, 029
- **验证标准**：
  - ✅ 渲染 K线图，1 个手动买入 TradePoint + 1 个网格触发卖出 TradePoint
  - ✅ 截图对比（golden test）两张图无差异
  - ✅ 代码审查：`kline_chart.dart` 的 `_drawTradePoints` 函数 git diff **为空**
  - ✅ 代码审查：`trade_point_model.dart` 的 git diff **为空**

### 任务 P7-3：端到端集成测试

- **文件**：`test/features/battle/conditional_order_e2e_test.dart`
- **通俗解释**：模拟用户完整走一遍：创建条件单→推进 K线→成交→取消→训练结束，覆盖核心 AC。
- **关联**：AC-CO-005, 010, 016, 020, 021, 026
- **验证标准**：
  - ✅ 用户路径 1：创建 6 档网格 → 推进 3 步 → 2 档触达 → 1 档持仓不足失败 → 1 档资金不足失败 → 验证 trades 表 2 条 grid 记录 + parameters.failedReasons 含 2 条
  - ✅ 用户路径 2：创建网格 → 推进到训练结束 → 验证 status='expired'
  - ✅ 用户路径 3：创建网格 → 取消 → 验证 status='cancelled' 且叠加层清除
  - ✅ 用户路径 4：创建 3 个网格 → 创建第 4 个 → 弹框提示超限
  - ✅ 用户路径 5：条件单触发后，K线图 B/S 标记位置与手动触发 TradePoint 位置**完全相同**

---

## 任务总数与依赖总览

| 切片 | 任务数 | 累计 | 是否可并行 |
|------|-------|------|----------|
| Phase 0 | 4 | 4 | ❌ 必须先完成 |
| Phase 1 | 6 | 10 | ❌ 依赖 Phase 0 |
| Phase 2 | 3 | 13 | ❌ 依赖 Phase 1 |
| Phase 3 | 5 | 18 | ❌ 依赖 Phase 1, 2 |
| Phase 4 | 4 | 22 | ✅ 可与 Phase 3 并行（独立 UI 切片） |
| Phase 5 | 4 | 26 | ❌ 依赖 Phase 0, 1, 3, 4 |
| Phase 6 | 3 | 29 | ✅ 可与 Phase 5 并行（独立 UI 切片） |
| Phase 7 | 3 | 32 | ❌ 必须最后完成 |

## 关键路径

```
P0-1 → P0-2 → P0-3 → P0-4 → P1-1 → P1-2 → P1-3 → P1-5 → P1-6 → P2-1 → P3-1 → P3-3 → P3-5 → P5-1 → P7-3
```

预计关键路径任务数：15 个，按每任务 1.5h 估算 ≈ 22.5h。

## Mock 闭环说明

本功能**不涉及** Mock 数据。所有数据来源：
- 网格参数：用户表单输入
- K线数据：现有 `state.allKlineData`（真实历史数据）
- 持仓/资金：现有 `state.positionQuantity` / `state.accountBalance`
- 训练会话：现有 `TrainingSession`

所有逻辑直接对接真实数据，无需 Mock 对接任务。

---

## 验证计划

| 阶段 | 验证任务 | 关联 AC |
|------|---------|---------|
| P0 完成 | 运行 `flutter test test/features/battle/models/grid_*` | 跨切片 |
| P1 完成 | 运行 `flutter test test/features/battle/conditional_order_*` + 手动 UI 验证 | AC-CO-001~005, 027, 023 |
| P2 完成 | 手动验证 K线图叠加层 + 单元测试 | AC-CO-006~009 |
| P3 完成 | 单元测试 + 集成测试 + 手动验证 | AC-CO-010~017, 028~029 |
| P4 完成 | UI 测试 | AC-CO-018~020 |
| P5 完成 | 集成测试 | AC-CO-021~022, 026 |
| P6 完成 | UI 测试 + 手动验证 | AC-CO-025 |
| P7 完成 | 性能测试 + e2e 测试 | AC-CO-024 |

## 附录 A：变更记录

| 日期 | 变更内容 | 原因 |
|------|---------|------|
| 2026-06-06 | 初始版本 v1.0 | 配合 REQ-054 条件单功能需求+技术方案定稿 |

## 附录 B：文件清单

本任务清单将创建/修改以下文件：

### 新建（19 个）
- `lib/features/battle/models/grid_order_config.dart`
- `lib/features/battle/models/grid_level.dart`
- `lib/features/battle/models/grid_execution_result.dart`
- `lib/features/battle/services/grid_order_calculator.dart`
- `lib/features/battle/services/grid_param_validator.dart`
- `lib/features/battle/services/grid_json_codec.dart`
- `lib/features/battle/services/condition_order_checker.dart`
- `lib/features/battle/providers/conditional_order_provider.dart`
- `lib/features/battle/widgets/conditional_order/conditional_order_sheet.dart`
- `lib/features/battle/widgets/conditional_order/tabs/grid_order_tab.dart`
- `lib/features/battle/widgets/conditional_order/tabs/placeholder_tab.dart`
- `lib/features/battle/widgets/conditional_order/tabs/my_orders_tab.dart`
- `lib/features/battle/widgets/conditional_order/grid/grid_form.dart`
- `lib/features/battle/widgets/conditional_order/grid/grid_form_controller.dart`
- `lib/features/battle/widgets/conditional_order/grid/grid_order_card.dart`
- `lib/features/battle/widgets/conditional_order/grid_chart_overlay.dart`
- `test/features/battle/grid_*.dart`（多个测试文件）
- `test/features/training/kline_chart_test.dart`（追加）

### 修改（5 个）
- `lib/data/database/daos/trade_dao.dart`（新增 2 个方法）
- `lib/features/battle/providers/battle_provider.dart`（nextDay 末尾 + 清算/换股/统计）
- `lib/features/battle/battle_screen.dart`（条件单按钮接入 + 复盘模式隐藏）
- `lib/features/mine/training_history/training_detail_screen.dart`（复盘叠加层 + 报告扩展）
- `docs/project/需求总览.md`（REQ-054 登记）
- `docs/features/实战模块/条件单功能-网格交易-需求.md`（已存在）
- `docs/features/实战模块/条件单功能-网格交易-技术方案.md`（已存在）

## 附录 C：与现有 skill 的衔接

本任务清单完成后，开发者（人或 AI）可使用 `feature-implementation` skill 进入实际编码阶段：
- 每个任务执行时按 TDD 循环（RED → GREEN → REFACTOR）
- 验证标准直接作为测试用例输入
- 通关检查：所有任务完成 → 性能测试达标 → 29 条 AC 全部覆盖 → 提交审查
