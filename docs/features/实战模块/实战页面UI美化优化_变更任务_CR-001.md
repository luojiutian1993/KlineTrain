# 实战页面 UI 美化优化 — 变更任务 CR-001

## 变更信息

| 项目 | 内容 |
|------|------|
| CR 编号 | CR-001 |
| 关联功能 | 实战页面 UI 美化优化（已完成 2026-06-04） |
| 变更类型 | 微调（视觉一致性优化） |
| 变更原因 | K线区域和指标区域的"选择框/背景色/下拉箭头"造成视觉碎片化，与整体 K线图风格不协调 |
| 变更日期 | 2026-06-04 |

## 变更内容

### 背景

当前实现存在三处视觉不协调的"选择框/容器/图标"：

1. **K线图区域内**：`_buildPriceLegend` 渲染了一个白底圆角容器承载 MA5/MA10/MA20/MA30 数值（`Colors.white.withOpacity(0.8)` + `BorderRadius.circular(4)`），与下方 K线/MA曲线风格割裂
2. **指标区域下拉框**：`IndicatorPanel._buildIndicatorHeader` 给成交量 / MACD 等下拉框包了一层 `Container`（surface 背景 + 边线 + 圆角 6），与上方指标标题"成交量""MACD"形成两个独立"小盒子"
3. **指标区域右侧下拉箭头**：`Icon(Icons.expand_more)` 在指标区域最右侧重复出现，提示用户可点击切换，但实际用户并不能通过该图标触发交互（需点击下拉框本身），且视觉上显冗余

参考截图（中国专业行情软件风格）：MA 数值直接以彩色文字浮于 K线图上，指标选择器无外框、只有文字，与图表融为一体。

### 变更项

| 编号 | 文件 | 变更前 | 变更后 |
|------|------|--------|--------|
| 1.1 | `lib/features/training/widgets/kline_chart.dart` `_buildPriceLegend` | 白底圆角容器 `Colors.white.withOpacity(0.8)` + `BorderRadius.circular(4)` | 移除容器背景与圆角；MA 文字直接以彩色（保持黄/紫/橙/蓝）浮于 K线图上 |
| 2.1 | `lib/features/battle/widgets/indicator_panel.dart` `_buildIndicatorHeader` | 下拉框外层 `Container(width:70, height:30, padding..., color:surface, border, BorderRadius:6)` | 移除 Container；下拉直接以文字呈现（hover/点击时仍可触发下拉菜单） |
| 3.1 | `lib/features/battle/widgets/indicator_panel.dart` `_buildIndicatorHeader` 末尾 | `Icon(Icons.expand_more, size:16, color:AppTheme.fgMuted)` + `SizedBox(width:8)` | 移除箭头 Icon 及其后 SizedBox |

### 边界保留

- **不修改日线下拉框**（"日K/周K/月K"）的样式——该下拉是周期选择器，与"MA5/10/30 数值显示"是两个不同的交互入口
- **不修改下拉菜单的展开行为**（DropdownButton 仍可点选、菜单仍可展开）
- **不修改其他页面**（首页、选股、复盘、记录、我的）任何 UI

## 验收标准（新增 AC-CR-001）

| AC 编号 | 标准 | 验证方式 |
|---------|------|---------|
| **AC-CR-001-1** | K线图区域内的 MA5/MA10/MA20/MA30 数值不再有白底圆角容器包裹；文字以原始彩色直接呈现于 K线图上 | 实机截图 + `grep -n "Colors.white.withOpacity" lib/features/training/widgets/kline_chart.dart` 应不再出现在 `_buildPriceLegend` 内 |
| **AC-CR-001-2** | 指标区域（成交量 / MACD）的下拉选择组件无外框 Container 包裹；选择器宽度不再固定 70px，由内容自然撑开 | 实机截图 + 代码检查 `Container(width: 70, ...)` 移除 |
| **AC-CR-001-3** | 指标区域最右侧的 `Icons.expand_more` 箭头永久移除；不影响下拉点击 / 切换指标功能 | 实机截图 + 代码 `grep -n "Icons.expand_more" lib/features/battle/widgets/indicator_panel.dart` 应无匹配 |
| **AC-CR-001-4** | 下拉点击功能（成交量 ↔ MACD 切换）仍然正常 | 功能回归 |
| **AC-CR-001-5** | 整体视觉一致性：K线区与指标区的"色块/容器"减少，与参考风格（专业行情软件）一致 | 截图与参考对比 |

## 增量任务清单

### CR-001-T1: K线区域 MA5/10/30 视觉去容器化

**做什么**：
- 在 `kline_chart.dart` 中找到 `_buildPriceLegend`（约 89-134 行）
- 移除外层 `Container` 的 `decoration`（白底 + 圆角 4）
- 移除 `padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)`（或保留少量内边距，避免文字贴边）
- 每个 MA 项的内部 `Container(padding: horizontal: 4)` 同步移除（或保留用于项间分隔）
- MA 文字颜色保持 `Colors.yellow / purple / orange / blue`

**对应 AC**：AC-CR-001-1, AC-CR-001-5

**验证**：
- 实机截图：MA 数值无白底
- `flutter analyze` 通过

### CR-001-T2: 指标区域下拉选择组件去容器化

**做什么**：
- 在 `indicator_panel.dart` `_buildIndicatorHeader`（约 63-110 行）
- 移除包裹 `DropdownButton` 的外层 `Container`（width:70, height:30, padding, color, border, borderRadius）
- DropdownButton 直接渲染，保留 underline 移除
- DropdownButton 添加 `isDense: true` 压缩内边距，确保与相邻文字基线对齐

**对应 AC**：AC-CR-001-2, AC-CR-001-5

**验证**：
- 实机截图：下拉无外框
- 点击下拉可正常展开

### CR-001-T3: 移除指标区域右侧下拉箭头

**做什么**：
- 在 `indicator_panel.dart` `_buildIndicatorHeader` 末尾
- 删除 `const Icon(Icons.expand_more, size: 16, color: AppTheme.fgMuted)` 与紧随的 `const SizedBox(width: 8)`

**对应 AC**：AC-CR-001-3, AC-CR-001-4

**验证**：
- 实机截图：右侧无箭头
- 点击下拉仍可切换指标

### CR-001-T4: 视觉回归与功能回归

**做什么**：
- `flutter run` 重启 iPhone 17 Pro
- 截图亮色 / 暗色存档
- 验证下拉点击切换指标（成交量 ↔ MACD ↔ KDJ 等）功能
- 验证 K线/MA 曲线绘制正常
- 对比参考截图整体协调性

**对应 AC**：AC-CR-001-5, AC-CR-001-4

**验证**：
- 截图归档至 `docs/features/实战模块/prototype/verification/`
- 功能可正常切换

## 影响分析

| 维度 | 影响 |
|------|------|
| 需求层面 | 新增 5 条 AC（AC-CR-001-1~5），与原 15 条 AC 互补 |
| 技术层面 | 不修改任何 Provider 状态、数据库、API；仅 UI 容器/图标移除 |
| 代码层面 | 影响 2 个文件：`kline_chart.dart`（_buildPriceLegend）、`indicator_panel.dart`（_buildIndicatorHeader） |
| 任务层面 | 新增 4 个增量任务，独立于原 T-001~T-011 |
| 回归层面 | 不影响已通过的 AC-001~AC-015 |

## 完成定义

- [ ] CR-001-T1 / T2 / T3 全部完成
- [ ] CR-001-T4 视觉与功能回归通过
- [ ] 实机截图归档（亮色 + 暗色）
- [ ] 旧任务规划文档中追加 CR-001 引用与变更日志
- [ ] `flutter analyze` 无新增 error

---

报告完成于 2026-06-04 by feature-evolution executor
