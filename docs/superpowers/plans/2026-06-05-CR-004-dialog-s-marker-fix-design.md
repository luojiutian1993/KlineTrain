# CR-004 弹框与S标记修复设计方案

**日期**：2026-06-05
**关联 Bug**：问题1 - 弹框未显示清算操作 + 实战页面无S标记

---

## 1. 问题描述

### 1.1 弹框问题

**现象**：训练结束弹框显示的交易次数不包含清算操作

**期望**：买卖5次 + 清算1次 = 6次操作

**实际**：显示5次（缺少清算）

### 1.2 S标记问题

**现象**：实战页面最后一天无S标记，复盘页面有S标记

**期望**：实战页面最后一天显示S标记

**实际**：实战页面无S标记

---

## 2. 问题根因分析

### 2.1 弹框根因

```dart
void _showTrainingCompleteDialog() {
  // 使用 ref.read 读取 state
  final state = ref.read(battleProvider);
  // ...
  _buildStatRow('交易次数', '${state.tradePoints.length}');
}
```

**问题**：`ref.read(battleProvider)` 可能在清算完成前读取，导致 `state.tradePoints` 不包含清算交易。

**调用链**：
```
用户点击"下一步"(最后一天)
  → handleNextStep()
  → _handleTrainingEnd() [await]
    → _executeAutoLiquidation() // 添加清算 tradePoint
    → state = state.copyWith(tradePoints: [..., liquidationTrade])
  → 返回
  → UI rebuild
  → postFrameCallback
  → _showTrainingCompleteDialog() [读取 state]
```

**问题点**：`postFrameCallback` 中的 `ref.read()` 可能读取到的是旧的 state。

### 2.2 S标记根因

```dart
Future<void> _executeAutoLiquidation() async {
  // ...
  final liquidationTrade = TradePoint(
    index: index,
    // ...
  );

  state = state.copyWith(
    visibleStartIndex: newVisibleStartIndex,  // 可能不够
  );
}
```

**问题**：
1. `_executeAutoLiquidation` 中调整 `visibleStartIndex` 可能不足
2. 当清算日索引 `index` 超出可见窗口时，S标记不可见

---

## 3. 修复方案

### 3.1 弹框修复：延迟读取最新 state

**方案**：使用 `Future.microtask` 延迟到下一帧读取最新 state

```dart
void _showTrainingCompleteDialog() {
  // CR-004-Fix-Round5: 使用 microtask 延迟读取最新 state
  // 确保清算 tradePoint 已添加到 state.tradePoints
  Future.microtask(() {
    final latestState = ref.read(battleProvider);
    
    // 显示弹框内容...
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        // ...
        _buildStatRow('交易次数', '${latestState.tradePoints.length}'),
      ),
    );
  });
  
  // Toast 使用旧 state（不影响核心逻辑）
  _showTrainingCompleteToast(state);
}
```

**或更稳妥方案**：从 DB 读取交易记录

```dart
void _showTrainingCompleteDialog() async {
  final sessionId = _getCurrentSessionId();
  
  // 从 DB 读取最新交易记录（确保包含清算）
  final trades = await dbService.trainingDao.getSessionTrades(sessionId);
  final tradeCount = trades.length;
  
  // 显示弹框...
  showDialog(
    // ...
    _buildStatRow('交易次数', '$tradeCount'),
  );
}
```

### 3.2 S标记修复：确保可见范围包含清算日

**方案**：在 `_executeAutoLiquidation` 中确保 `visibleStartIndex` 足够小

```dart
Future<void> _executeAutoLiquidation() async {
  final liquidationIndex = state.trainingEndIndex;
  
  // 计算确保清算日可见的 visibleStartIndex
  // visibleEndIndex = visibleStartIndex + visibleKlineCount - 1
  // 需要: liquidationIndex <= visibleEndIndex
  // 即: visibleStartIndex >= liquidationIndex - visibleKlineCount + 1
  
  final minVisibleStartIndex = liquidationIndex - state.visibleKlineCount + 1;
  final newVisibleStartIndex = minVisibleStartIndex.clamp(0, liquidationIndex);
  
  state = state.copyWith(
    visibleStartIndex: newVisibleStartIndex,
    // ...
  );
}
```

**或更简单方案**：将 visibleStartIndex 设为 0（显示所有可见的K线）

```dart
Future<void> _executeAutoLiquidation() async {
  // ...
  state = state.copyWith(
    // 强制显示从训练开始到清算日的K线
    visibleStartIndex: 0,
  );
}
```

---

## 4. 详细设计

### 4.1 弹框修复

**文件**：`lib/features/battle/battle_screen.dart`

```dart
void _showTrainingCompleteDialog() {
  final state = ref.read(battleProvider); // Toast 使用
  
  _showTrainingCompleteToast(state);
  
  // CR-004-Fix-Round5: 延迟读取最新 state，确保清算 tradePoint 已添加
  Future.microtask(() {
    final latestState = ref.read(battleProvider);
    _showCompletionDialogContent(latestState);
  });
}

void _showCompletionDialogContent(BattleState latestState) {
  final finalCapital = latestState.accountBalance + latestState.positionValue;
  final profitRate = (finalCapital - latestState.initialBalance) / latestState.initialBalance * 100;
  final winCount = _calculateWinCount(latestState);
  
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      // ...
      _buildStatRow('交易次数', '${latestState.tradePoints.length}'),
      // ...
    ),
  );
}
```

### 4.2 S标记修复

**文件**：`lib/features/battle/providers/battle_provider.dart`

```dart
Future<void> _executeAutoLiquidation() async {
  // ...
  // CR-004-Fix-Round5: 确保清算日在可见窗口内
  // 计算 visibleStartIndex，确保 visibleEndIndex >= liquidationIndex
  final liquidationIndex = state.trainingEndIndex;
  final minVisibleStartIndex = liquidationIndex - state.visibleKlineCount + 1;
  
  // 取两者中较小的，确保清算日可见
  final newVisibleStartIndex = min(
    state.visibleStartIndex,
    minVisibleStartIndex.clamp(0, liquidationIndex),
  );
  
  final liquidationTrade = TradePoint(
    index: liquidationIndex,
    price: closePrice,
    isBuy: false,
    label: '${AppStrings.tradeSellLabel}清算',
    date: state.allKlineData[liquidationIndex].dateTime,
    tradeId: state.tradePoints.length,
    quantity: state.positionQuantity,
  );

  state = state.copyWith(
    visibleStartIndex: newVisibleStartIndex,
    tradePoints: [...state.tradePoints, liquidationTrade],
    // ...
  );
}
```

---

## 5. 测试验证

### 5.1 弹框测试
1. 完成训练（有持仓）
2. 点击"下一步"到最后一天
3. 弹框显示"交易次数：6"（含清算）

### 5.2 S标记测试
1. 完成训练（有持仓）
2. 训练结束弹框出现
3. 关闭弹框
4. 实战页面最后一天可见S标记

---

## 6. 修改文件清单

| 文件 | 变更 |
|------|------|
| `lib/features/battle/battle_screen.dart` | 弹框延迟读取 state |
| `lib/features/battle/providers/battle_provider.dart` | S标记可见性修复 |

---

设计完成时间：2026-06-05
