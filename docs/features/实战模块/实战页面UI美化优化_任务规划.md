# 实战页面 UI 美化优化 — 开发任务计划

## 1. 任务概览

**总任务数**：11 个
**开发方法**：TDD — RED → GREEN → REFACTOR
**前置依赖**：现有 `实战页面布局优化` 已完成，弹性比例（`LayoutBuilder + Flexible`）+ `ClipRect` 防护已就位

### 依赖关系

```mermaid
graph TD
  T1[T1 新增 AppTheme token] --> T2[T2 新增 BattleTypography]
  T2 --> T3[T3 StockInfoBar 字号/间距]
  T2 --> T4[T4 PeriodSelector 字号/间距]
  T2 --> T5[T5 K线容器 padding 调整]
  T2 --> T6[T6 ControlButtons 字号/尺寸]
  T2 --> T7[T7 IndicatorPanel 字号/尺寸]
  T2 --> T8[T8 TradeButtons 字号/尺寸]
  T2 --> T9[T9 AssetInfoPanel 字号/间距]
  T3 --> T10[T10 亮色主题目视]
  T4 --> T10
  T5 --> T10
  T6 --> T10
  T7 --> T10
  T8 --> T10
  T9 --> T10
  T10 --> T11[T11 暗色 + iPad 适配验证]
```

### 可并行任务

- **T3 / T4 / T5 / T6 / T7 / T8 / T9** 都是单文件改动，可串行或并行（按风险优先级串行更安全）

---

## 2. 开发任务

### 阶段 1：基础设施（必须先做）

---

#### Task-001: 在 app_theme.dart 中新增色彩 token 🔒

**做什么**：
- 在 `AppTheme` 类内**新增** 6 个静态 Color 常量：`fgStrong / fgMedium / fgMuted / upRed / downGreen / warnAmber`
- 不修改任何已有 token
- 不修改 `lightTheme` / `darkTheme`

**涉及文件**：`lib/theme/app_theme.dart`

**对应 AC**：AC-002, AC-006

**验证**：
- [ ] 6 个新 token 可被 `AppTheme.fgStrong` 等访问
- [ ] `git diff` 显示仅新增、无删除
- [ ] 项目其它页面运行无报错

---

#### Task-002: 新建 battle_typography.dart 🔒

**做什么**：
- 新建 `lib/features/battle/theme/battle_typography.dart`
- 实现 §3.2 全部 TextStyle 常量（displayPrice / stockName / stockCode / label / dataSm / change / changePct / period / ma / indicator / indicatorInfo / trade / control / assetHeader / assetPrimary / assetSecondary / progress）
- 私有 `_withTabular` 工具方法

**涉及文件**：`lib/features/battle/theme/battle_typography.dart`（新建）

**对应 AC**：AC-001, AC-003, AC-005, AC-013

**验证**：
- [ ] 文件可被 `import 'package:kline_trainer/features/battle/theme/battle_typography.dart';` 引用
- [ ] 数值类 TextStyle 包含 `fontFeatures: [FontFeature.tabularFigures()]`
- [ ] `flutter analyze` 通过

---

### 阶段 2：组件视觉优化（按风险从低到高串行）

---

#### Task-003: 优化 StockInfoBar 字号、字重、间距

**做什么**：
- import `BattleTypography`
- 容器 padding: `h:8 v:4` → `h:12 v:8`
- 股票名 → `BattleTypography.stockName`
- 股票代码 → `BattleTypography.stockCode`
- 标签（高/低/开/换/量/额/流通/市值/上证）→ `BattleTypography.label`
- 标签对应数据 → `BattleTypography.dataSm`
- section gap `12` → `14`
- 行内 gap `4` → `6`
- 涨跌幅 `Colors.red/green` 保留（不替换）
- 当前价、变化值、变化百分比保持原 `Colors.red/green` 与对应字号（仅引入 tabular figures 由 BattleTypography 统一管理）

**涉及文件**：`lib/features/battle/widgets/stock_info_bar.dart`

**对应 AC**：AC-002, AC-003, AC-004, AC-005

**验证**：
- [ ] 股票名视觉加粗，字号 14
- [ ] 标签对比度 ≥ 4.5:1
- [ ] 数值宽度稳定（不同位数不抖动）

---

#### Task-004: 优化 _buildPeriodSelector

**做什么**：
- 容器 padding: `h:16 v:8` → `h:12 v:6`
- 周期 Dropdown text → `BattleTypography.period`
- MA 数值 → `BattleTypography.ma`
- 周期 Dropdown `fontSize: 12` 移除（由 BattleTypography 控制）

**涉及文件**：`lib/features/battle/battle_screen.dart`（`_buildPeriodSelector` / `_buildMaItem` 方法）

**对应 AC**：AC-003, AC-004

**验证**：
- [ ] 周期切换文字加粗
- [ ] MA 数值宽度等宽

---

#### Task-005: 调整 K线容器 padding

**做什么**：
- KlineChartContainer 内 `padding: EdgeInsets.all(4)` → `EdgeInsets.all(2)`

**涉及文件**：`lib/features/battle/widgets/kline_chart_container.dart`

**对应 AC**：AC-007, AC-008

**验证**：
- [ ] K线图纵向高度 +4px
- [ ] K 线图表无溢出

---

#### Task-006: 优化 ControlButtons 按钮尺寸与文字

**做什么**：
- 按钮 `44w 28h` → `48w 30h`
- icon size `14` → `16`
- 文字 → `BattleTypography.control`
- 背景色 `Colors.grey[200]` → `AppTheme.bg`
- 圆角 `4` → `6`

**涉及文件**：`lib/features/battle/widgets/control_buttons.dart`

**对应 AC**：AC-003, AC-014

**验证**：
- [ ] 按钮更易点击（高度 ≥ 30pt）
- [ ] 按钮下文字（10pt）肉眼可辨
- [ ] 触摸目标接近 44pt

---

#### Task-007: 优化 IndicatorPanel 选择器与文字

**做什么**：
- 选择器背景 `Colors.grey[100]` → `AppTheme.bg`
- 选择器圆角 `4` → `6`
- 选择器高度 `28` → `30`
- Dropdown text → `BattleTypography.indicator`
- `_buildIndicatorInfo` 内 text → `BattleTypography.indicatorInfo`
- "暂无数据" → `BattleTypography.indicatorInfo`，color: `AppTheme.fgMuted`

**涉及文件**：`lib/features/battle/widgets/indicator_panel.dart`

**对应 AC**：AC-003, AC-004

**验证**：
- [ ] 指标选择器风格与控制按钮统一
- [ ] 指标信息文字在 9pt 下加粗可读

---

#### Task-008: 优化 _buildTradeButtons 字号与 padding

**做什么**：
- 容器 padding: `h:4 v:2` → `h:6 v:4`
- 按钮 padding: `vertical: 6` → `vertical: 8`
- 按钮文字 → `BattleTypography.trade`
- 按钮 `BorderRadius` 默认 4 → 6（通过 `style.shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))` 覆盖）
- 进度条文字 → `BattleTypography.progress`

**涉及文件**：`lib/features/battle/battle_screen.dart`（`_buildTradeButtons` / `_buildProgressDisplay`）

**对应 AC**：AC-003, AC-004, AC-014

**验证**：
- [ ] 交易按钮高度提升（更易点击）
- [ ] 按钮圆角与控制按钮统一

---

#### Task-009: 优化 AssetInfoPanel 字号、字重、间距

**做什么**：
- 容器 padding: `h:6 v:3` → `h:8 v:6`
- 表头 `_HeaderCell` → `BattleTypography.assetHeader`
- 主数据 `_DataCell`（如持仓量、市值、盈亏额）→ `BattleTypography.assetPrimary`
- 副数据 `_DataCell`（盈亏率、现价、可用资产）→ `BattleTypography.assetSecondary`
- Row gap `3` → `4`

**涉及文件**：`lib/features/battle/widgets/asset_info_panel.dart`

**对应 AC**：AC-002, AC-003, AC-005, AC-013

**验证**：
- [ ] 表头对比度提升（11pt w500 fgMedium）
- [ ] 主数据视觉权重提升（13pt w600）
- [ ] 副数据等宽不抖动

---

### 阶段 3：适配与验证

---

#### Task-010: 亮色主题目视验收

**做什么**：
- `flutter run -d "iPhone 17 Pro"`
- 进入训练模块
- 逐项目视：股票名、标签、数据、MA、指标、资产表头/数据、按钮
- 与参考截图对比
- 截图保存至 `docs/开发记录/2026-06-04-实战页面UI美化验证_亮色.png`

**对应 AC**：AC-001, AC-003, AC-004, AC-005, AC-007, AC-008, AC-013, AC-014

**验证**：
- [ ] 标签对比度目视达标
- [ ] 字号阶梯清晰
- [ ] 数字宽度稳定
- [ ] 各模块比例与参考图一致

---

#### Task-011: 暗色主题 + iPad 适配验证

**做什么**：
- 切换暗色主题，重复 Task-010 流程
- 验证 `BattleScreen` 在 iPad 模拟器下不拉伸
- 实施 §3.6 `_responsiveBody`（如需）
- 截图保存至 `docs/开发记录/2026-06-04-实战页面UI美化验证_暗色.png` 与 `_iPad.png`

**对应 AC**：AC-009, AC-010

**验证**：
- [ ] 暗色下所有 token 对比度 ≥ 4.5:1
- [ ] iPad 下页面最大宽度受限不拉伸
- [ ] 暗色下涨跌色仍可识别

---

## 3. AC 覆盖总表

| AC 编号 | 验收标准 | 承接任务 | 验证方式 |
|---------|---------|---------|---------|
| AC-001 | 字号体系建立 | T1, T2 | 代码 grep 无散落 fontSize |
| AC-002 | 标签对比度 | T1, T3, T9 | 色值计算 + 目视 |
| AC-003 | 字体清晰度提升 | T2~T9 | 实机目视 |
| AC-004 | 模块层次 | T3~T9 | 实机目视 |
| AC-005 | 数字等宽 | T2, T3, T9 | 实机目视 |
| AC-006 | 涨跌色语义 | T3, T9 | 颜色 token 引用一致 |
| AC-007 | 比例协调 | T5, T10 | 实机目视 |
| AC-008 | 单屏完整显示 | T10 | 实机目视 |
| AC-009 | iPad 自适应 | T11 | iPad 模拟器 |
| AC-010 | 暗色主题不破坏 | T11 | 暗色目视 |
| AC-011 | 不影响功能 | T10 | 功能回归 |
| AC-012 | 不影响布局逻辑 | T5 | diff 检查 |
| AC-013 | 字号规则保留 | T1, T2 | grep fontSize |
| AC-014 | 触摸目标 | T6, T8 | 实测按钮高度 |
| AC-015 | 暗色兼容 | T11 | 暗色目视 |

---

## 4. 完成定义

- [ ] 11 个任务的验证标准全部通过
- [ ] AC 覆盖总表每条 AC 验证通过
- [ ] iPhone 17 Pro 亮色 / 暗色截图归档
- [ ] iPad（如模拟器可用）截图归档
- [ ] 买入 / 卖出 / 换股 / 下一步 / 缩放 / 平移 6 项功能回归
- [ ] `flutter analyze` 无错误
- [ ] 已更新 `docs/开发记录/实战页面UI美化优化开发记录.md`

---

## 附录：开发记录

| 日期 | 完成任务 | 问题记录 | 解决方案 |
|------|---------|---------|---------|
| 2026-06-04 | T-001~T-011 全部完成 | T-10 验收发现 StockInfoBar 右侧溢出 71px、AssetInfoPanel "100000.00" 换行 | 调整 padding 12→8 / gap 14→10；_DataCell 加 FittedBox.scaleDown |
| 2026-06-04 | 11/11 任务全部完成并通过实机目视 | iPad 模拟器不可用 | _responsiveBody 代码已就位，待 iPad 模拟器补充目视 |
| 2026-06-04 | CR-003 修正：恢复"1/150"步长显示但去除外层 Container | 之前_CR-002 误删步长；步长仅以文字形式回归 | `_buildTradeButtons` 中"卖出"与"下一步"之间插入 `_buildProgressDisplay()`；函数体重写为 `Padding(horizontal:6) + Text`，移除 Container/边框/背景 |

## 任务勾选

- [x] Task-001: 在 app_theme.dart 中新增色彩 token
- [x] Task-002: 新建 battle_typography.dart
- [x] Task-003: 优化 StockInfoBar 字号、字重、间距
- [x] Task-004: 优化 _buildPeriodSelector
- [x] Task-005: 调整 K线容器 padding
- [x] Task-006: 优化 ControlButtons 按钮尺寸与文字
- [x] Task-007: 优化 IndicatorPanel 选择器与文字
- [x] Task-008: 优化 _buildTradeButtons 字号与 padding
- [x] Task-009: 优化 AssetInfoPanel 字号、字重、间距
- [x] Task-010: 亮色主题目视验收
- [x] Task-011: 暗色主题 + iPad 适配验证

---

## 5. 关联变更（CR）

| CR 编号 | 标题 | 状态 | 文档 |
|---------|------|------|------|
| CR-001 | K线区 MA 容器 / 指标下拉框 / 指标右侧箭头 视觉去容器化 | 进行中 | [实战页面UI美化优化_变更任务_CR-001.md](实战页面UI美化优化_变更任务_CR-001.md) |
| CR-002 | 资产两行字号统一 / 移除交易按钮间进度显示 / MA5 颜色升级为金芥末黄 | 进行中 | [实战页面UI美化优化_变更任务_CR-002.md](实战页面UI美化优化_变更任务_CR-002.md) |

| CR-003 | 修正 CR-002-T2 误读：恢复步长显示但去除外层 Container | 已完成 | [实战页面UI美化优化_变更任务_CR-003.md](实战页面UI美化优化_变更任务_CR-003.md) |
