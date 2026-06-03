# Battle Provider 拆分重构任务规划

> **版本**: v1.0
> **创建日期**: 2026-06-03
> **最后更新**: 2026-06-03
> **作者**: 架构师
> **状态**: 待执行

---

## 1. 任务概述

### 1.1 目标
将 [battle_provider.dart](file:///Users/lin/dev/KlineTrain/lib/features/battle/providers/battle_provider.dart) 从 2000+ 行的巨无霸文件，按职责拆分为 6 个独立模块，提高可维护性和可测试性。

### 1.2 预期成果
- 主文件行数: ~2,017 → ~300-400 行（-80%）
- 重复代码: ~400 行 → ~20 行（-95%）
- 新增文件: 5 个服务模块
- 保持 API 兼容性: 现有调用方无需修改

### 1.3 相关文档
- [Battle Provider 拆分重构技术设计](file:///Users/lin/dev/KlineTrain/docs/features/实战模块/Battle Provider拆分重构技术设计.md)

---

## 2. 阶段任务清单

### 阶段一: 数据处理层（P0，预计 2-3 天）
- [ ] 创建 `battle_data_processor.dart` 文件
- [ ] 提取并实现 `getDisplayData<T>` 泛型方法
- [ ] 迁移指标计算方法: `_precomputeIndicators`, `_precomputeAllIndicators`, `_computeFullMA`
- [ ] 迁移数据加载方法: `_loadKlineData`, `_loadDataForRange`
- [ ] 迁移指数相关方法: `_fetchShanghaiAmplitude`, `_preloadShanghaiIndexData`
- [ ] 迁移辅助方法: `_generateRandomStartIndex`, `_findStartDayIndex`
- [ ] 迁移筛选方法: `_checkDataAvailable`, `_refilterByCriteria`
- [ ] 更新 16 个显示数据 getter 使用新方法
- [ ] 编写 `BattleDataProcessor` 单元测试
- [ ] 集成测试验证所有数据显示正常
- [ ] 代码审查
- [ ] 提交并合并

### 阶段二: 视图控制（P1，预计 1-2 天）
- [ ] 创建 `battle_view_controller.dart` 文件
- [ ] 迁移缩放方法: `zoomIn`, `zoomOut`
- [ ] 迁移滑动方法: `slideLeft`, `slideRight`
- [ ] 迁移指标更新方法: `updateTopIndicator`, `updateBottomIndicator`, `updatePeriod`
- [ ] 迁移辅助方法: `_shouldShowBoundaryAlert`
- [ ] 更新主 Provider 调用新服务
- [ ] 编写 `BattleViewController` 单元测试
- [ ] 集成测试验证视图控制正常
- [ ] 代码审查
- [ ] 提交并合并

### 阶段三: 交易服务（P1，预计 2-3 天）
- [ ] 创建 `battle_trading_service.dart` 文件
- [ ] 迁移交易方法: `buy`, `sell`
- [ ] 迁移清算方法: `_executeAutoLiquidation`, `_liquidateAllPositions`
- [ ] 迁移记录保存方法: `saveTrainingRecordAndEnterReplay`, `_calculateWinCount`
- [ ] 更新主 Provider 调用新服务
- [ ] 编写 `BattleTradingService` 单元测试
- [ ] 集成测试验证交易功能正常
- [ ] 集成测试验证记录保存和复盘正常
- [ ] 代码审查
- [ ] 提交并合并

### 阶段四: 导航逻辑（P2，预计 1-2 天）
- [ ] 创建 `battle_navigation.dart` 文件
- [ ] 迁移导航方法: `nextDay`, `previousDay`, `handleNextStep`, `setPhase`
- [ ] 迁移结束处理: `_handleTrainingEnd`
- [ ] 协调 `_updateShanghaiAmplitude`, `_fetchShanghaiAmplitude` 与数据处理器的关系
- [ ] 更新主 Provider 调用新服务
- [ ] 编写 `BattleNavigation` 单元测试
- [ ] 集成测试验证时间线导航正常
- [ ] 代码审查
- [ ] 提交并合并

### 阶段五: 初始化服务（P2，预计 2-3 天）
- [ ] 创建 `battle_initializer.dart` 文件
- [ ] 迁移初始化方法: `initializeWithSymbol`, `initializeWithFilter`, `initializeRandom`
- [ ] 迁移训练模式方法: `initializeNewTrainingFromReplay`, `loadReplayMode`, `loadRetrainMode`
- [ ] 迁移换股方法: `switchStock`, `_switchFromRandomPool`, `_switchFromFilteredPool`, `_resetAndLoadNewStock`
- [ ] 更新主 Provider 调用新服务
- [ ] 编写 `BattleInitializer` 集成测试
- [ ] 集成测试验证所有初始化路径正常
- [ ] 集成测试验证换股功能正常
- [ ] 代码审查
- [ ] 提交并合并

### 阶段六: 主 Provider 重构（P3，预计 1 天）
- [ ] 清理主 Provider 中已迁移的代码
- [ ] 优化服务初始化和注入
- [ ] 简化对外接口（如有需要，保持兼容性）
- [ ] 编写主 Provider 集成测试
- [ ] 代码审查
- [ ] 全流程集成测试
- [ ] 性能测试验证
- [ ] 提交并合并

---

## 3. 优先级说明

| 优先级 | 含义 | 阶段 |
|--------|------|------|
| **P0** | 必须完成，核心功能，高价值 | 阶段一 |
| **P1** | 应该完成，重要功能 | 阶段二、三 |
| **P2** | 可以完成，增强功能 | 阶段四、五 |
| **P3** | 可以完成，优化重构 | 阶段六 |

---

## 4. 关键里程碑

| 里程碑 | 时间节点 | 验收标准 |
|--------|----------|----------|
| M1: 数据处理层完成 | 第 3 天 | 16 个 getter 重构完成，测试通过 |
| M2: 交易和视图控制完成 | 第 7 天 | 交易、视图控制服务完成，测试通过 |
| M3: 初始化完成 | 第 10 天 | 所有初始化和换股服务完成 |
| M4: 重构完成 | 第 11 天 | 主 Provider 重构完成，全流程测试通过 |

---

## 5. 风险与应对

| 风险 | 应对措施 |
|------|----------|
| 引入回归问题 | 每个阶段完成后进行充分测试，保持小步迭代 |
| API 兼容性问题 | 主 Provider 作为外观，对外接口保持不变 |
| 进度延期 | 优先完成 P0、P1 任务，P2、P3 可延期 |

---

## 6. 验收标准

- [ ] 所有阶段任务完成
- [ ] 所有单元测试通过
- [ ] 所有集成测试通过
- [ ] 主 Provider 行数 < 400 行
- [ ] 无性能明显下降
- [ ] 代码审查通过

---

## 7. 版本历史

| 版本 | 日期 | 变更内容 | 作者 |
|------|------|---------|------|
| v1.0 | 2026-06-03 | 初始版本，完整任务规划 | 架构师 |
