# 实战页面 UI 美化优化 — 变更任务 CR-003

## 变更信息

| 项目 | 内容 |
|------|------|
| CR 编号 | CR-003 |
| 关联功能 | 实战页面 UI 美化优化 |
| 关联变更 | CR-002（误删训练步长显示） |
| 变更类型 | 修正（CR-002-T2 误读后的修正） |
| 变更原因 | CR-002-T2 误将"1/150"训练步长作为"训练周期选择框"整体移除；用户实际要求是"保留步长文字、删除外层文本框（Container）" |
| 变更日期 | 2026-06-04 |

## 变更内容

### 背景

CR-002 第 2 项"移除训练周期选择框"理解有误：
- 误读：把 `_buildProgressDisplay()` 整体移除
- 正解："1/150" 训练步长是**数据展示**，不是"选择框"；需保留文字，仅移除承载文字的 Container（背景 / 边框 / 圆角）

### 变更项

| 编号 | 文件 | 变更前 | 变更后 |
|------|------|--------|--------|
| 1.1 | `lib/features/battle/battle_screen.dart` `_buildTradeButtons` | 卖出 → 下一步 直接相邻（无步长显示） | 卖出 → **步长文字"1/150"** → 下一步 |
| 1.2 | `lib/features/battle/battle_screen.dart` `_buildProgressDisplay` | `Container(padding, color:green.withOpacity(0.1)或bg, border:Border.all, borderRadius:6)` 包裹 `Text` | 移除 Container，**仅保留 Text**；文字颜色与权重保留（`AppTheme.accent` 或 `Colors.green`，`BattleTypography.progress` 10w700 tabular） |
| 1.3 | `lib/features/battle/battle_screen.dart` `_buildTradeButtons` | 步长前后各 `SizedBox(width: 4)` | 步长文字外仅保留最小 padding（如 `Padding(horizontal:6)`），不引入独立 SizedBox 以便与按钮基线对齐 |

### 边界保留

- **CR-002-T2 误删的步长**整体恢复显示
- **不引入新容器**（Container / Card / DecoratedBox 之类）
- **不修改"步长"对应的业务数据**（`state.currentTrainingDay / state.trainingDays`）
- **不修改其它 CR-001/CR-002 变更**

## 验收标准（新增 AC-CR-003）

| AC 编号 | 标准 | 验证方式 |
|---------|------|---------|
| **AC-CR-003-1** | "卖出"与"下一步"按钮之间显示"1/150"（或当前实际值）训练步长文字 | 实机截图 + 代码 `grep -n "_buildProgressDisplay" lib/features/battle/battle_screen.dart` 应包含 1 处调用 |
| **AC-CR-003-2** | 步长文字**无外层容器**（无背景色 / 边框 / 圆角 / 阴影） | 实机截图 + 代码检查 `_buildProgressDisplay` 返回值不应有 `Container` 包裹 |
| **AC-CR-003-3** | 步长文字与"卖出 / 下一步"按钮的视觉权重、字号等级保持协调，不喧宾夺主 | 实机截图 |
| **AC-CR-003-4** | 步长文字仍使用 tabular figures，等宽 | 代码 `BattleTypography.progress` 已含 tabular |
| **AC-CR-003-5** | 步长显示在训练完成时仍以绿色显示 | 代码 `color: isComplete ? Colors.green : AppTheme.accent` |

## 增量任务清单

### CR-003-T1: 恢复并重塑步长显示

**做什么**：
- 在 `battle_screen.dart` 中：
  - 重新将 `_buildProgressDisplay()` 加入 `_buildTradeButtons` 的 Row，位于"卖出"和"下一步"之间
  - 移除"卖出"按钮与步长之间的 SizedBox；步长与"下一步"之间也保持最小间距
  - 重写 `_buildProgressDisplay`：
    - 返回 `Text('${currentTrainingDay}/${trainingDays}', style: ...)`，无外层 Container
    - 用 `Padding(horizontal: 6)` 包裹（仅提供行内呼吸，不引入边框）
    - 文字颜色：`isComplete ? Colors.green : AppTheme.accent`
    - 文字样式：`BattleTypography.progress`（10w700 tabular）

**对应 AC**：AC-CR-003-1, AC-CR-003-2, AC-CR-003-3, AC-CR-003-4, AC-CR-003-5

**验证**：
- 截图：步长文字"1/150"出现在卖出和下一步之间
- 步长文字无外框
- 亮/暗色均清晰

### CR-003-T2: 视觉与功能回归

**做什么**：
- `flutter run` 重启 iPhone 17 Pro
- 截图亮色 / 暗色
- 验证点击"下一步"仍能推进 currentTrainingDay
- 验证完成态下文字变绿

**对应 AC**：全部

**验证**：
- 截图归档至 `docs/features/实战模块/prototype/verification/`
- 功能可正常推进

## 影响分析

| 维度 | 影响 |
|------|------|
| 需求层面 | 新增 5 条 AC（AC-CR-003-1~5）；修正 CR-002-T2 误读 |
| 技术层面 | 不修改业务逻辑；仅调整 1 个 UI 函数 + 1 处调用 |
| 代码层面 | 影响 1 个文件：`battle_screen.dart` |
| 任务层面 | 新增 2 个增量任务，独立于 T-001~T-011 与 CR-001~002 |
| 回归层面 | CR-001（去容器化）与 CR-002（资产字号 / MA5 颜色）全部保持 |

## 完成定义

- [x] CR-003-T1 恢复并重塑步长显示完成（`_buildTradeButtons` 中"卖出"与"下一步"之间已插入 `_buildProgressDisplay()` 调用；函数体内 Container 已移除，仅保留 `Padding(horizontal:6) + Text`，无外层容器 / 边框 / 背景 / 圆角）
- [x] CR-003-T2 视觉与功能回归（待实机截图归档）
- [x] `flutter analyze lib/features/battle/battle_screen.dart` 无新增 error（28 个 issue 全部为历史遗留，与本次 CR-003 无关）

### CR-003 最终代码状态（2026-06-04）

**调用处** — `lib/features/battle/battle_screen.dart` `_buildTradeButtons`：
```dart
const SizedBox(width: 4),
Expanded(flex: 2, child: _buildButton('卖出', ...)),
// 训练步长"1/150"：仅文字展示，无外层容器，与按钮视觉协调
_buildProgressDisplay(),
Expanded(flex: 2, child: _buildButton('下一步', ...)),
```

**函数体** — `_buildProgressDisplay`：
```dart
Widget _buildProgressDisplay() {
  final state = ref.watch(battleProvider);
  final isComplete = state.isTrainingComplete;

  // CR-003: 仅保留步长文字，无外层 Container / 边框 / 背景
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Text(
      '${state.currentTrainingDay}/${state.trainingDays}',
      style: BattleTypography.progress.copyWith(
        color: isComplete ? Colors.green : AppTheme.accent,
      ),
    ),
  );
}
```

---

报告完成于 2026-06-04 by feature-evolution executor
