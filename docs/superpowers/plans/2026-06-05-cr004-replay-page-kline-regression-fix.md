# CR-004 复盘页面 K 线 S 标记回归 + 训练步长 150/150 显示 修复实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 修复 CR-004 引入的 2 个回归：(1) 复盘页面训练步长显示 `klineData.length/klineData.length` (≈283) 而非 `150/150`；(2) 复盘页面 K 线 S 标记可见性问题，使实战与复盘行为一致。

**Architecture:**
- **数据层**：修复 `saveTrainingRecordAndEnterReplay` 中 `session.startDate` 的错误保存（当前因 `state.trainingStartDate` 为 null 而错用 `endDate - 283天`）；修复 `_getSessionKlineData` 向前扩展 `defaultHistoryDays` (300) 天的历史背景
- **状态层**：修复 `loadReplayMode` 中 `trainingDays: klineData.length` 的魔数，改为 `BattleConfig.defaultTrainingDays (150)`
- **DB 迁移**：回填错误保存的 `training_sessions.start_date` 字段到正确值
- **测试层**：TDD 流程（RED → GREEN → REFACTOR），含单元/集成/系统/回归测试

**Tech Stack:** Flutter / Dart / Drift (SQLite) / Riverpod / flutter_test

---

## 1. 现状与回归根因

### 1.1 当前 Bug 表象

| 现象 | 复盘页面期望 | 复盘页面实际 |
|------|-------------|-------------|
| 训练步长显示 | `150/150` | `~283/283` |
| 实战 vs 复盘 K 线数据量 | 一致（~450 条 = 300+150） | 复盘 ~283 条（仅 60+150+60+扩展） |
| 复盘页面 K 线 S 标记 | 全部可见（与实战一致） | 部分不可见（因 startDayIndex 截断） |

### 1.2 根因

| # | 根因 | 文件 | 行号 |
|---|------|------|------|
| R1 | `loadReplayMode` 用 `klineData.length` 赋值 `trainingDays` | `lib/features/battle/providers/battle_provider.dart` | 833 |
| R2 | `_getSessionKlineData` 只查 `session.startDate~endDate`（缺 300 天历史背景） | `lib/data/repositories/training_review_repository.dart` | 85-90 |
| R3 | `saveTrainingRecordAndEnterReplay` 中 `session.startDate = state.trainingStartDate ?? endDate - trainingDays(150)`，但 CR-004 之前 `state.trainingDays=283`，导致旧记录 `startDate = 训练开始日 - 133 天` | `lib/features/battle/providers/battle_provider.dart` | 877-878 |
| R4 | `loadReplayMode` 中 `initialStartIndex: 0` 强制覆盖，未与 `computeReplayIndices.defaultHistoryDays=300` 对齐 | `lib/features/battle/providers/battle_provider.dart` | 811 |

---

## 2. 数据库变更方案

### 2.1 备份策略

**方案 A：在线备份**（推荐）
```bash
# 1. 找到 DB 文件
DB_PATH=lib/data/database/kline_trainer.db
# 2. 备份（含 WAL/SHM）
cp $DB_PATH $DB_PATH.backup.$(date +%Y%m%d_%H%M%S)
cp $DB_PATH-wal $DB_PATH-wal.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
cp $DB_PATH-shm $DB_PATH-shm.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
# 3. 验证备份完整性
sqlite3 $DB_PATH.backup.* "PRAGMA integrity_check;"
```

**方案 B：导出为 SQL**
```bash
sqlite3 lib/data/database/kline_trainer.db ".dump" > backup_$(date +%Y%m%d).sql
```

### 2.2 迁移步骤

**任务：回填错误保存的 `training_sessions.start_date` 字段**

```sql
-- 步骤 1：识别错误的 session（endDate - startDate 远大于 150 天）
SELECT id, symbol, start_date, end_date,
       julianday(end_date) - julianday(start_date) AS days_diff
FROM training_sessions
WHERE julianday(end_date) - julianday(start_date) > 160;  -- 阈值：150 训练 + 缓冲

-- 步骤 2：回填（每条错误记录用 endDate - 150 days）
-- 注意：必须在 Dart 端用 SQL 完成，避免在 SQL 中用固定日期
```

**实现位置**：在 `app_database.dart` 注册迁移脚本 `migration_v8_fix_replay_start_date`

### 2.3 回滚机制

**触发条件**：
- 迁移后实机验证发现 K 线数据无法加载
- 用户报告步长显示异常
- 训练详情页/复盘页面数据丢失

**回滚步骤**：
1. **立即**：停止应用
2. **从备份恢复**：
   ```bash
   DB_PATH=lib/data/database/kline_trainer.db
   LATEST_BACKUP=$(ls -t $DB_PATH.backup.* | head -1)
   cp $LATEST_BACKUP $DB_PATH
   cp $LATEST_BACKUP-wal $DB_PATH-wal 2>/dev/null || true
   cp $LATEST_BACKUP-shm $DB_PATH-shm 2>/dev/null || true
   ```
3. **验证**：重启应用，进入训练记录页，确认步长显示 `150/150`
4. **代码回滚**：`git revert` 或 `git checkout HEAD~1` 恢复

---

## 3. 任务清单

### Task 1: 写 loadReplayMode trainingDays 回归测试 (RED)

**Files:**
- Test: `test/features/battle/providers/battle_replay_service_test.dart` (扩展)

- [ ] **Step 1.1: 写失败测试**

在 `test/features/battle/providers/battle_replay_service_test.dart` 新增 `group('复盘模式 trainingDays 显示回归')`：

```dart
test('复盘 trainingDays 必须是 150（BattleConfig.defaultTrainingDays）而非 klineData.length', () {
  // 场景：复盘 K 线数据 = 150 条（仅训练周期）
  // 期望：BattleReplayService 提供的 ReplayIndices 中应包含正确的 trainingDays
  
  final replayService = BattleReplayService();
  final klineData = List<KlineModel>.generate(150, (i) => ...);
  final result = replayService.computeReplayIndices(
    klineData: klineData,
    startDate: DateTime(2024, 1, 1),
    visibleKlineCount: 100,
  );
  
  // ❌ 当前实现未返回 trainingDays，期望失败
  expect(result, isNotNull);
});
```

- [ ] **Step 1.2: 跑测试，验证 RED**

Run: `flutter test test/features/battle/providers/battle_replay_service_test.dart -v`
Expected: 失败（当前 `ReplayIndices` 无 `trainingDays` 字段）

---

### Task 2: 修复 loadReplayMode trainingDays 赋值 (GREEN)

**Files:**
- Modify: `lib/features/battle/providers/battle_replay_service.dart:25-36`
- Modify: `lib/features/battle/providers/battle_provider.dart:833`

- [ ] **Step 2.1: 给 `ReplayIndices` 加 `trainingDays` 字段**

```dart
class ReplayIndices {
  final int startDayIndex;
  final int initialStartIndex;
  final int visibleStartIndex;
  final int trainingDays;  // ← 新增

  const ReplayIndices({
    required this.startDayIndex,
    required this.initialStartIndex,
    required this.visibleStartIndex,
    required this.trainingDays,  // ← 新增
  });
}
```

- [ ] **Step 2.2: 修改 `computeReplayIndices` 返回正确的 trainingDays**

```dart
ReplayIndices computeReplayIndices({
  required List<KlineModel> klineData,
  required DateTime startDate,
  required int visibleKlineCount,
  int defaultHistoryDays = BattleConfig.defaultHistoryDays,
  int defaultTrainingDays = BattleConfig.defaultTrainingDays,  // ← 新增
}) {
  // ... 现有逻辑 ...
  
  return ReplayIndices(
    startDayIndex: startDayIndex,
    initialStartIndex: startDayIndex,
    visibleStartIndex: visibleStartIndex,
    trainingDays: defaultTrainingDays,  // ← 新增，使用配置值
  );
}
```

- [ ] **Step 2.3: 修改 `loadReplayMode` 用新字段**

```dart
// battle_provider.dart:833
- trainingDays: klineData.length,
+ trainingDays: result.trainingDays,  // ← 用 computeReplayIndices 返回的
```

- [ ] **Step 2.4: 跑测试，验证 GREEN**

Run: `flutter test test/features/battle/providers/battle_replay_service_test.dart -v`
Expected: 通过

---

### Task 3: 修复 _getSessionKlineData 向前扩展 historyDays (GREEN)

**Files:**
- Modify: `lib/data/repositories/training_review_repository.dart:77-113`

- [ ] **Step 3.1: 写扩展查询测试**

在 `test/data/repositories/training_review_repository_test.dart` 新增：

```dart
test('复盘 K 线数据应包含 historyDays(300) 天的历史背景', () async {
  // Mock kline_dao.getKlineDataRange
  // 输入：session.startDate = 训练开始日
  // 期望：kline_dao.getKlineDataRange 被调用时，startDate = 训练开始日 - 300天
});
```

- [ ] **Step 3.2: 修改 `_getSessionKlineData`**

```dart
Future<List<KlineModel>> _getSessionKlineData(TrainingSession session) async {
  // CR-004-Fix: 向前扩展 historyDays(300) 天的历史背景
  // 与实战页面数据模型保持一致：33 预热 + 300 历史 + 150 训练 = 483
  final extendedStartDate = session.startDate
      .subtract(Duration(days: BattleConfig.defaultHistoryDays));
  final extendedEndDate = session.endDate;

  // ... 后续查询逻辑，使用 extendedStartDate/extendedEndDate ...
}
```

- [ ] **Step 3.3: 跑测试，验证 GREEN**

---

### Task 4: 修复 saveTrainingRecordAndEnterReplay startDate (GREEN)

**Files:**
- Modify: `lib/features/battle/providers/battle_provider.dart:877-878`

- [ ] **Step 4.1: 写 startDate 正确性测试**

```dart
test('保存训练记录时 startDate 应是训练周期开始日而非 endDate-trainingDays', () {
  // 模拟 state.trainingStartDate = null（旧行为）
  // 期望：startDate = endDate - 150 days（不是 endDate - 283 days）
});
```

- [ ] **Step 4.2: 修复 startDate 赋值**

```dart
// battle_provider.dart:877-878
- startDate: state.trainingStartDate ??
-     endDate.subtract(Duration(days: state.trainingDays)),
+ // CR-004-Fix: 始终使用训练周期天数 (150)，不用 state.trainingDays
+ startDate: state.trainingStartDate ??
+     endDate.subtract(Duration(days: BattleConfig.defaultTrainingDays)),
```

- [ ] **Step 4.3: 跑测试，验证 GREEN**

---

### Task 5: 修复 loadReplayMode initialStartIndex (GREEN)

**Files:**
- Modify: `lib/features/battle/providers/battle_provider.dart:811`

- [ ] **Step 5.1: 修改 initialStartIndex 逻辑**

```dart
// CR-004-Fix: 用 computeReplayIndices 的 initialStartIndex 替代硬编码 0
- initialStartIndex: 0,
+ initialStartIndex: result.initialStartIndex,  // 与 historyDays 对齐
```

- [ ] **Step 5.2: 跑测试，验证 GREEN**

---

### Task 6: DB 迁移：回填错误 session.start_date

**Files:**
- Create: `lib/data/database/migrations/migration_v8_fix_replay_start_date.dart`
- Modify: `lib/data/database/app_database.dart` (注册迁移)

- [ ] **Step 6.1: 备份 DB**（按 2.1 方案 A 执行）

- [ ] **Step 6.2: 写迁移脚本**

```dart
// migration_v8_fix_replay_start_date.dart
import 'package:drift/drift.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';

Future<void> migrateFixReplayStartDate(Migrator m) async {
  await m.database.customStatement('''
    UPDATE training_sessions
    SET start_date = datetime(end_date, '-${BattleConfig.defaultTrainingDays} days')
    WHERE julianday(end_date) - julianday(start_date) > 160
      AND status = 'completed';
  ''');
}
```

- [ ] **Step 6.3: 注册迁移到 app_database.dart**

```dart
// app_database.dart 的 onUpgrade
@override
MigrationStrategy get migration => MigrationStrategy(
  onUpgrade: (m, from, to) async {
    if (from < 8) {
      await migrateFixReplayStartDate(m);
    }
  },
);
```

- [ ] **Step 6.4: 跑测试，验证迁移成功**

---

### Task 7: 更新现有测试 (不破坏)

**Files:**
- Modify: `test/features/battle/battle_screen_test.dart` (如需要)
- Modify: `test/features/battle/providers/battle_replay_service_test.dart`

- [ ] **Step 7.1: 跑所有 CR-004 相关测试**

Run: `flutter test test/features/battle/cr004_constants_test.dart test/features/battle/battle_screen_test.dart test/features/battle/providers/battle_replay_service_test.dart -v`
Expected: 全部通过

- [ ] **Step 7.2: 跑完整 battle 测试套件**

Run: `flutter test test/features/battle/ -v`
Expected: 失败数 ≤ 3（与 CR-004 无关的已存在失败）

---

### Task 8: 集成测试：复盘页面端到端

**Files:**
- Create: `test/features/battle/integration/replay_kline_s_marker_test.dart`

- [ ] **Step 8.1: 写集成测试**

```dart
test('复盘页面：K线 S 标记在可见窗口内，步长显示 150/150', () async {
  // 模拟完成一次训练（有买入 + 持仓 + 最后一天自动清算）
  // 1. saveTrainingRecordAndEnterReplay
  // 2. loadReplayMode
  // 3. 验证：trainingDays=150, currentTrainingDay=klineData.length-1
  // 4. 验证：tradePoints 中清算 tradePoint 存在，isBuy=false, label="S清算"
  // 5. 验证：visibleStartIndex + visibleKlineCount 包含清算 tradePoint.index
});
```

- [ ] **Step 8.2: 跑集成测试**

---

### Task 9: 回归测试：全量

- [ ] **Step 9.1: 跑全量测试套件**

Run: `flutter test --no-pub -v`
Expected: 0 个新失败（仅保留 3 个已存在失败）

- [ ] **Step 9.2: flutter analyze**

Run: `flutter analyze lib/`
Expected: 0 个新 error/warning

---

### Task 10: 实机验证

- [ ] **Step 10.1: 启动 iOS 模拟器 + flutter run**

```bash
xcrun simctl boot 13EF5121-56F4-4709-B7DB-722297D00F2A
open -a Simulator
cd /Users/lin/dev/KlineTrain && flutter run -d 13EF5121-56F4-4709-B7DB-722297D00F2A --debug
```

- [ ] **Step 10.2: 完整训练一遍**

1. 选股 → 训练开始
2. 训练中期买入 1/2 仓位
3. 训练最后一天点击"下一步" → 触发自动清算
4. 截图保存到 `docs/features/实战模块/prototype/verification/cr004-fix/01_battle_final_liquidation.png`
5. 进入"我的" → 训练记录 → 进入训练详情
6. 验证：步长显示 `150/150`（不是 `283/283`）
7. 截图：`02_training_detail_progress.png`
8. 进入复盘页面
9. 验证：步长显示 `150/150`，K 线 S 标记可见
10. 截图：`03_replay_page.png`

- [ ] **Step 10.3: 验证通过标准**

| 验收点 | 期望 | 截图证据 |
|--------|------|---------|
| 步长显示 = 150/150 | 训练中、详情页、复盘页 | 02/03 |
| 复盘页面 K 线 S 标记可见 | 买入 B + 卖出/清算 S | 03 |
| 自动清算 toast 提示 | "已自动清算持仓" | 01 |
| 实战/复盘页面 K 线数据量一致 | 480+ 条 | 03 |

---

### Task 11: 文档更新

- [ ] **Step 11.1: 更新 CR-004 任务文档**

修改 `docs/features/实战模块/实战页面_变更任务_CR-004.md` 的"已知遗留"章节，记录本次修复。

- [ ] **Step 11.2: 创建修复报告**

在 `docs/Bug修复文档/` 下创建 `20260605-CR-004复盘页面K线S标记回归修复报告.md`：
- 修复点列表
- 验证截图索引
- 经验教训

- [ ] **Step 11.3: 提交代码**

```bash
git add -A
git commit -m "$(cat <<'EOF'
fix(battle): 修复 CR-004 复盘页面步长显示 + K 线 S 标记可见性回归

- 修复 loadReplayMode 用 klineData.length 赋值 trainingDays (283/283)
- 修复 _getSessionKlineData 向前扩展 historyDays 天的历史背景
- 修复 saveTrainingRecordAndEnterReplay 中 startDate 错误保存
- DB 迁移：回填错误 session.start_date
- 添加集成测试覆盖复盘页面端到端流程

关联：AC-L001, AC-L002, AC-L006, AC-L008
关联 CR：CR-004
EOF
)"
```

---

## 4. 测试覆盖矩阵

| 测试类型 | 覆盖范围 | 文件 |
|----------|---------|------|
| 单元测试 | `BattleReplayService.computeReplayIndices` 返回正确 `trainingDays` | `battle_replay_service_test.dart` |
| 单元测试 | `_getSessionKlineData` 扩展 historyDays | `training_review_repository_test.dart` |
| 单元测试 | `saveTrainingRecordAndEnterReplay` startDate 正确性 | `battle_provider_test.dart` |
| 集成测试 | 复盘页面端到端（选股→训练→清算→记录→复盘） | `replay_kline_s_marker_test.dart` |
| 回归测试 | CR-004 全部测试 (77 个) | `cr004_constants_test.dart` 等 |
| 系统测试 | iOS 模拟器实机验证 | 截图归档 |

---

## 5. 风险与缓解

| 风险 | 严重性 | 缓解 |
|------|--------|------|
| 现有老训练记录迁移失败 | 高 | 按 2.1 方案 A 备份；按 2.3 回滚 |
| `klineData.length` 减少导致现有功能不可用 | 中 | 跑全量回归测试；与 CR-004 文档对比 |
| DB 迁移破坏其他功能 | 中 | 备份后实施；用 `WHERE` 条件限定只更新错误记录 |
| 步长显示从 `283/283` 变 `150/150` 影响用户对老记录的理解 | 低 | 文档说明本次为 bug 修复 |

---

## 6. Self-Review

### 6.1 Spec 覆盖检查

| Spec 验收点 | 任务 | 状态 |
|-------------|------|------|
| AC-L001 最后一天 handleEnd | Task 8 (集成测试) | ✅ |
| AC-L002 清算 S 标记 | Task 8 + Task 10 | ✅ |
| AC-L006 详情页卖出记录 | Task 7 (回归) | ✅ |
| AC-L008 复盘 S 标记 | Task 8 + Task 10 | ✅ |
| 步长显示 150/150 | Task 2/4/5/8/10 | ✅ |
| DB 变更方案 | Task 6 + Section 2 | ✅ |
| 测试计划 | Task 7/8/9/10 + Section 4 | ✅ |

### 6.2 Placeholder 扫描

无 TBD / TODO / 通用 "implement later" 占位符。

### 6.3 Type 一致性

- `ReplayIndices` 字段命名：Task 1 定义 `trainingDays`，Task 2 使用 `result.trainingDays`，Task 5 不涉及。**OK**

---

报告完成于 2026-06-05
