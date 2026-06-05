# CR-004 复盘状态快照设计方案

**日期**：2026-06-05
**关联 Bug**：问题3 - 复盘步长 120/150 而非 150/150

---

## 1. 问题根因

### 1.1 当前设计

复盘模式从 DB 加载 `TrainingSession`，并重新计算索引：

```
DB: TrainingSession (startDate, endDate)
      ↓
重新加载 K 线数据（基于 session.startDate 查找索引）
      ↓
computeReplayIndices(session.startDate) → 可能索引不对齐
      ↓
问题：session.startDate 与 K 线数据不对齐
```

### 1.2 问题场景

| 字段 | 实战 | 复盘 |
|------|------|------|
| K线数据 | 从 2024-05-22 开始，共 481 条 | 从 session.startDate - 450天 开始 |
| initialStartIndex | 固定 300 | 基于 session.startDate 查找（可能 = 0） |
| 步长 | 正确 1/150 | 错误 120/150 |

**根因**：当 `session.startDate` 早于 K 线数据最早日期时，`startDayIndex = 0`，导致步长计算错误。

---

## 2. 设计方案

### 2.1 核心思路

**保存实战状态快照**，复盘时直接使用保存的值，不重新计算。

在 `TrainingSession` 表增加 `initial_start_index` 字段，保存实战时的初始索引。

### 2.2 数据库变更

**表**：`training_sessions`

**新增字段**：
```dart
// training_sessions_table.dart
IntColumn get initialStartIndex => integer().nullable()();
```

**迁移**：
- Schema version: 6 → 7
- 老数据：`initial_start_index` 保持 null，通过计算得出

### 2.3 数据流设计

```
【实战模式】
BattleState {
  initialStartIndex: 300,      // 实战时的固定值
  trainingDays: 150,           // 配置值
  currentDayIndex: 449,        // 训练最后一天
  allKlineData: [...481条...], // K线数据
  tradePoints: [...5次交易...], // 交易记录（含清算）
}
      ↓ saveTrainingRecord()
      
【数据库】
TrainingSession {
  initial_start_index: 300,    // 保存实战值
  training_days: 150,          // 保存配置值
  // ...其他字段
}
      ↓ loadReplayMode()
      
【复盘模式】
BattleState {
  initialStartIndex: 300,     // 直接使用保存的值（不重新计算）
  trainingDays: 150,           // 直接使用保存的值
  // ...其他字段
}
```

---

## 3. 详细设计

### 3.1 TrainingSession 模型变更

**文件**：`lib/data/database/tables/training_sessions_table.dart`

```dart
class TrainingSessions extends Table {
  // ... 现有字段 ...

  /// 初始索引（实战时记录）
  /// 保存实战时的 initialStartIndex，确保复盘时索引一致
  IntColumn get initialStartIndex => integer().nullable()();
}
```

### 3.2 数据库迁移

**文件**：`lib/data/database/app_database.dart`

```dart
// Schema version: 6 → 7
if (from < 7) {
  print('🔧 [Migration] training_sessions 表增加 initial_start_index 字段');
  await m.addColumn(trainingSessions, trainingSessions.initialStartIndex);
  
  // 回填老数据：基于 end_date - training_days * 86400 估算
  await customStatement('''
    UPDATE training_sessions
    SET initial_start_index = (end_date / 1000 - training_days * 86400) / 86400
    WHERE end_date IS NOT NULL 
      AND training_days IS NOT NULL
      AND training_days > 0;
  ''');
}
```

### 3.3 保存时写入

**文件**：`lib/features/battle/providers/battle_provider.dart`

```dart
Future<int> saveTrainingRecordAndEnterReplay() async {
  // ... 其他逻辑 ...

  final sessionId = await dbService.trainingDao.createSession(
    TrainingSessionsCompanion.insert(
      // ... 其他字段 ...
      // CR-004-Fix-Round5: 保存实战时的 initialStartIndex
      initialStartIndex: Value(state.initialStartIndex),
    ),
  );
}
```

### 3.4 复盘时读取

**文件**：`lib/features/battle/providers/battle_provider.dart`

```dart
Future<void> loadReplayMode(int sessionId) async {
  final session = await dbService.trainingDao.getSession(sessionId);
  
  // CR-004-Fix-Round5: 使用保存的 initialStartIndex
  final savedInitialStartIndex = session.initialStartIndex;
  
  if (savedInitialStartIndex != null) {
    // 使用保存的值
    final initialStartIndex = savedInitialStartIndex;
    final trainingDays = session.tradeCount > 0 
        ? _calculateTrainingDays(session)
        : BattleConfig.defaultTrainingDays;
    
    state = state.copyWith(
      initialStartIndex: initialStartIndex,
      trainingDays: trainingDays,
      // ...
    );
  } else {
    // 兜底：基于 session.startDate 计算（兼容老数据）
    final replayIndices = _replayService.computeReplayIndices(
      klineData: klineData,
      startDate: session.startDate,
      visibleKlineCount: state.visibleKlineCount,
    );
    
    state = state.copyWith(
      initialStartIndex: replayIndices.initialStartIndex,
      trainingDays: replayIndices.trainingDays,
      // ...
    );
  }
}
```

---

## 4. 步长计算验证

### 4.1 修复前

```
initialStartIndex: 0 (基于 session.startDate 计算错误)
trainingDays: 150
currentDayIndex: 119 (数据只有 120 条)
currentTrainingDay = 119 - 0 + 1 = 120
步长显示：120/150 ❌
```

### 4.2 修复后

```
initialStartIndex: 300 (实战保存的值)
trainingDays: 150
currentDayIndex: 449 (训练最后一天)
currentTrainingDay = 449 - 300 + 1 = 150
步长显示：150/150 ✅
```

---

## 5. 兼容性考虑

| 场景 | 处理方式 |
|------|----------|
| 新训练记录 | 直接保存 `initialStartIndex` |
| 老训练记录 | `initial_start_index` 为 null，使用旧逻辑计算 |

---

## 6. 测试验证

1. **新训练**：完成训练 → 查看复盘 → 步长显示 150/150
2. **老训练**：完成训练 → 查看复盘 → 步长正确（使用回填值）
3. **索引一致性**：复盘可见范围与实战一致

---

## 7. 修改文件清单

| 文件 | 变更 |
|------|------|
| `lib/data/database/tables/training_sessions_table.dart` | 新增 `initialStartIndex` 字段 |
| `lib/data/database/app_database.dart` | Schema 6→7 迁移 |
| `lib/data/database/app_database.g.dart` | 重新生成 |
| `lib/features/battle/providers/battle_provider.dart` | 保存和读取 `initialStartIndex` |

---

设计完成时间：2026-06-05
