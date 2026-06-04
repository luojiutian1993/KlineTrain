# 实战页面 UI 美化优化 — 变更任务 CR-002

## 变更信息

| 项目 | 内容 |
|------|------|
| CR 编号 | CR-002 |
| 关联功能 | 实战页面 UI 美化优化（已完成 2026-06-04） |
| 关联变更 | CR-001（K线区 MA / 指标下拉去容器化） |
| 变更类型 | 微调（视觉一致性 + 交互简化） |
| 变更原因 | 资产两行字号不一致、进度展示位置不合理、MA5 亮黄与页面棕色主调不协调 |
| 变更日期 | 2026-06-04 |

## 变更内容

### 变更项

| 编号 | 文件 | 变更前 | 变更后 |
|------|------|--------|--------|
| 1.1 | `lib/features/battle/theme/battle_typography.dart` | `assetPrimary` 13w600 / `assetSecondary` 12w500 | `assetPrimary` 12w500；**移除 `assetSecondary`**，两行统一使用 `assetPrimary` |
| 1.2 | `lib/features/battle/widgets/asset_info_panel.dart` `_DataCell` | `level: primary → 13w600`，`level: secondary → 12w500` | 统一为 12w500 tabular，移除 `_Level` 枚举与 `level` 参数 |
| 2.1 | `lib/features/battle/battle_screen.dart` `_buildTradeButtons` | 卖出 → `_buildProgressDisplay()` (1/283) → 下一步 | **移除 `_buildProgressDisplay()` 及其两侧 SizedBox**；卖出 → 下一步 直接相邻 |
| 3.1 | `lib/features/battle/theme/app_theme.dart` | — | 新增 `static const Color ma5 = Color(0xFFC9A227);`（金黄/芥末黄，替代亮黄） |
| 3.2 | `lib/features/training/widgets/kline_chart.dart` 第 100 行 | MA5 文字 `color: Colors.yellow` | `color: AppTheme.ma5` |
| 3.3 | `lib/features/training/widgets/kline_chart.dart` 第 437 行 | MA5 曲线 `Colors.yellow` | `AppTheme.ma5` |
| 3.4 | `lib/features/battle/battle_screen.dart` 第 378 行 | 周期区 MA5 文字 `Colors.yellow` | `AppTheme.ma5` |

### 颜色选型依据

| 旧色 | 新色 | 评估 |
|------|------|------|
| `Colors.yellow` (#FFEB3B) | `Color(0xFFC9A227)` (金芥末) | 旧色过亮，刺眼，与页面棕色主调冲突；新色保留"黄"语义，亮度降至约 50%，饱和度仍足够在白底/暗底识别，符合"专业行情软件"风格 |

### 边界保留

- **不修改 MA10/MA20/MA30 颜色**（紫/橙/蓝）
- **不修改 `_buildProgressDisplay` 函数本身**——保留以备将来需要恢复
- **不修改其它 4 个 MA 文字位置**（仅 MA5 受影响）
- **不修改资产表表头**（保持 `assetHeader` 11w500 fgMedium）

## 验收标准（新增 AC-CR-002）

| AC 编号 | 标准 | 验证方式 |
|---------|------|---------|
| **AC-CR-002-1** | 资产表两行数据的字体大小、字重完全一致；视觉上无明显层级差异 | 实机截图 + 代码检查（`assetSecondary` 不再被引用） |
| **AC-CR-002-2** | "卖出"与"下一步"按钮之间不再有任何容器 / 进度文字 / 边框 | 实机截图 + 代码 `grep -n "_buildProgressDisplay" lib/features/battle/battle_screen.dart` 不再出现于 `_buildTradeButtons` 中 |
| **AC-CR-002-3** | MA5 曲线（K线图上黄色平滑曲线）颜色为新色 #C9A227（金芥末黄），亮度低于原 `Colors.yellow` | 实机截图肉眼识别 + 色值校验 |
| **AC-CR-002-4** | MA5 文字标签（K线图左下角 + 周期选择器右侧）颜色统一为新色 | 实机截图 |
| **AC-CR-002-5** | MA5 曲线与文字在不同光线（亮色 / 暗色）下均清晰可辨 | 亮/暗色双截图 |
| **AC-CR-002-6** | 进度展示功能整体移除不影响下一步交易功能 | 功能回归（点击"下一步"仍能推进训练日） |

## 增量任务清单

### CR-002-T1: 资产两行字号统一

**做什么**：
- 在 `battle_typography.dart` 中：
  - `assetPrimary` 调整为 12pt w500（统一两行用同一字号）
  - `assetSecondary` 删除（不再使用）
- 在 `asset_info_panel.dart` 中：
  - `_DataCell` 移除 `level` 字段与 `_Level` 枚举
  - `build` 方法统一使用 `BattleTypography.assetPrimary`
  - 调整两行的 `Row` 结构保持 FittedBox 防溢出

**对应 AC**：AC-CR-002-1

**验证**：
- 截图：两行字号一致
- `flutter analyze` 通过
- 数字仍为 tabular figures

### CR-002-T2: 移除交易按钮间进度显示

**做什么**：
- 在 `battle_screen.dart` `_buildTradeButtons` 中：
  - 移除 `_buildProgressDisplay()` 调用与两侧 `SizedBox(width: 4)`
  - 保留 `_buildProgressDisplay` 函数定义（不删除，便于将来恢复）
- 确认"卖出"→"下一步"直接相邻

**对应 AC**：AC-CR-002-2, AC-CR-002-6

**验证**：
- 截图：两按钮紧密相邻
- 点击"下一步"仍能推进 currentTrainingDay

### CR-002-T3: MA5 颜色升级为金芥末黄

**做什么**：
- 在 `app_theme.dart` 中新增 `static const Color ma5 = Color(0xFFC9A227);`
- 修改 3 处 `Colors.yellow`：
  - `kline_chart.dart:100` 文字 → `AppTheme.ma5`
  - `kline_chart.dart:437` 曲线 → `AppTheme.ma5`
  - `battle_screen.dart:378` 周期区文字 → `AppTheme.ma5`

**对应 AC**：AC-CR-002-3, AC-CR-002-4, AC-CR-002-5

**验证**：
- 截图：MA5 曲线为金芥末黄
- 亮/暗色均清晰
- 与 MA10 紫、MA30 蓝的对比度足够

### CR-002-T4: 视觉与功能回归

**做什么**：
- `flutter run` 重启 iPhone 17 Pro
- 截图亮色 / 暗色
- 验证点击"下一步"仍能推进训练
- 验证 MA5/10/30 曲线与文字均渲染

**对应 AC**：全部

**验证**：
- 截图归档至 `docs/features/实战模块/prototype/verification/`
- 功能可正常推进

## 影响分析

| 维度 | 影响 |
|------|------|
| 需求层面 | 新增 6 条 AC（AC-CR-002-1~6） |
| 技术层面 | 不修改 Provider 状态、API、数据库；仅 UI token 与组件参数 |
| 代码层面 | 影响 4 个文件：`battle_typography.dart`、`asset_info_panel.dart`、`battle_screen.dart`、`kline_chart.dart`、`app_theme.dart` |
| 任务层面 | 新增 4 个增量任务，独立于 T-001~T-011 与 CR-001-T1~T4 |
| 回归层面 | 资产表 6 列 + 2 行布局不变；交易按钮顺序与功能不变；MA5 文字 + 曲线变色调，不影响数据 |

## 完成定义

- [ ] CR-002-T1 / T2 / T3 全部完成
- [ ] CR-002-T4 视觉与功能回归通过
- [ ] 实机截图归档（亮色 + 暗色）
- [ ] 旧任务规划文档中追加 CR-002 引用与变更日志
- [ ] `flutter analyze` 无新增 error

---

报告完成于 2026-06-04 by feature-evolution executor
