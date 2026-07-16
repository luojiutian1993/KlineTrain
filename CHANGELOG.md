# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [15.0.0] - 2026-06-14

### Added
- feat(backend): 新增SectorDatabase板块数据库管理
- feat(backend): 新增SectorSync板块数据同步服务
- feat(backend): 新增Dependencies依赖注入

### Changed
- refactor(backend): 优化HotSectors API
- refactor(backend): 优化TushareClient
- refactor(sector): 优化HotSectorScreen和TushareApiService
- refactor(providers): 优化SectorProviders
- refactor(docs): 更新板块数据接口文档

## [14.8.0] - 2026-06-14

### Added
- feat(docs): 新增Tinyshare数据接口技术方案文档

### Changed
- refactor(backend): 优化HotSectors API
- refactor(backend): 优化TushareClient
- refactor(backend): 优化Main入口
- refactor(models): 更新HotSectorModel
- refactor(sector): 更新HotSectorScreen和TushareApiService
- refactor(widgets): 更新RpsDisplay和SectorProviders

## [14.7.0] - 2026-06-14

### Added
- feat(backend): 新增Python后端服务(Tushare数据接口)
- feat(sector): 新增HotSectorModel热门板块模型
- feat(sector): 新增TushareApiService数据接口服务
- feat(sector): 新增HotSectorScreenPage热门板块页面
- feat(sector): 新增板块筛选组件(BreakoutTag, RpsDisplay等)
- feat(docs): 新增Tushare数据接口完整文档

### Changed
- refactor(cache): 更新IndexDataCacheManager
- refactor(theme): 更新AppTheme主题
- refactor(logs): 更新DebugLogManager日志管理
- refactor(main): 更新MainTabPage集成新功能

## [14.6.0] - 2026-06-14

### Added
- feat(database): 新增TrainingSessionsTable训练会话表
- feat(cache): 优化IndexDataCacheManager指数数据缓存管理

### Changed
- refactor(database): 更新AppDatabase数据库结构
- refactor(battle): 更新BattleScreen和BattleProvider
- refactor(training): 更新TrainingScreen训练页面
- refactor(mine): 更新TrainingHistoryScreen训练历史页面
- refactor(records): 更新RecordsScreen记录页面

## [14.5.0] - 2026-06-14

### Added
- feat(docs): 新增语音播报合成功能功能说明文档
- feat(docs): 新增语音播报合成功能技术方案文档
- feat(docs): 新增语音播报合成功能需求文档

### Changed
- refactor(screen): 更新BattleScreen战斗页面
- refactor(navigation): 更新BattleNavigation导航
- refactor(provider): 更新BattleProvider

## [14.4.0] - 2026-06-14

### Added
- feat(filter): 优化K线DAO和股票筛选DAO
- feat(repository): 优化K线Repository
- feat(selector): 优化StockSelector股票选择器
- feat(pool): 优化StockCandidatePoolService候选股票池服务

### Changed
- refactor(dao): 更新KlineDao和StockFilterDao
- refactor(services): 更新StockSelector和StockCandidatePoolService
- refactor(widgets): 更新StockInfoBar组件

## [14.3.0] - 2026-06-14

### Added
- feat(home): 新增首页数据一体化功能说明文档
- feat(home): 新增首页数据一体化技术方案文档
- feat(home): 新增首页数据一体化需求文档
- feat(docs): 更新交易页面文档

### Changed
- refactor(dao): 更新TrainingDao
- refactor(models): 更新UserModel
- refactor(providers): 更新AssetSummaryProvider, RecentTradesProvider
- refactor(screens): 更新HomeScreen

## [14.2.0] - 2026-06-14

### Added
- feat(user): 重构用户模块，新增用户模型和Repository
- feat(auth): 重构AuthProvider认证提供者
- feat(mine): 新增我的页面功能说明和技术方案文档
- feat(mine): 新增我的页面需求文档和测试计划
- feat(mine): 新增我的页面完整功能说明

### Changed
- refactor(models): 更新UserModel
- refactor(providers): 更新AuthProvider, AssetSummaryProvider等
- refactor(screens): 更新LoginScreen, RegisterScreen等
- refactor(battle): 更新BattleTradingService

## [14.1.0] - 2026-06-14

### Added
- feat(sector): 新增板块服务(SectorService)
- feat(sector): 新增板块页面(SectorPage, SectorDetailPage)
- feat(sector): 新增板块相关组件(HotSectorCard, HotStockWidgets等)
- feat(providers): 新增SectorProviders
- feat(docs): 新增板块页面功能说明和技术方案文档

### Changed
- refactor(database): 新增SectorCacheTable
- refactor(main): 更新MainTabPage集成板块页面

## [14.0.0] - 2026-06-14

### Added
- feat(pool): 重构股票池系统，新增PoolDAO和PoolTables
- feat(pool): 新增PoolPrecomputeService预计算服务
- feat(pool): 新增ListingDateInitializer上市日期初始化器
- feat(utils): 新增TradingCalendarUtils交易日历工具
- feat(prototype): 新增板块页面原型(sector_prototype_v1.0.html)
- feat(docs): 新增股票池系统完整文档(需求/技术方案/功能说明)
- feat(bin): 新增股票池重建脚本(bin/rebuild_pool.dart等)

### Changed
- refactor(database): 更新数据库结构和DAO层
- refactor(repository): 更新StockFilterRepository
- refactor(main): 更新主入口文件

## [13.6.0] - 2026-06-14

### Added
- docs(order): 新增订单管理系统功能说明文档
- docs(order): 新增订单管理系统技术方案文档
- docs(order): 新增订单管理系统需求文档
- docs(order): 新增订单管理系统范例参考

## [13.5.0] - 2026-06-14

### Added
- fix(indicator): 修复IndicatorCalculator计算逻辑
- fix(chart): 修复UnifiedIndicatorChart图表显示

## [13.4.0] - 2026-06-14

### Added
- feat(indicator): 新增IndicatorInfoBuilder组件
- docs(indicator): 更新IndicatorPanel技术设计文档

### Changed
- refactor(indicator): 优化IndicatorPanel组件实现

## [13.3.0] - 2026-06-14

### Added
- docs(indicator): 新增IndicatorPanel技术设计文档
- docs(project): 新增缓存清理方案与回滚方案文档

### Changed
- refactor(cache): 重构缓存层，优化Cache结构
- refactor(data): 优化数据服务(IndexDataImportService, IndexDataSyncService等)
- refactor(database): 更新数据库结构和DAO层
- refactor(repository): 更新Repository实现
- refactor(app): 更新App入口配置

## [13.2.0] - 2026-06-14

### Added
- feat(system): 完善日志服务(LogService)和日志管理器
- feat(system): 完善错误追踪(SentryService, ErrorReporter)
- feat(system): 完善性能监控(PerformanceMonitor)
- feat(docs): 新增数据缓存优化方案、缓存清理方案、缓存管理规范与技术方案

### Changed
- refactor(cache): 完善统一缓存管理器(UnifiedCacheManager)
- refactor(cache): 完善缓存兼容层实现
- refactor(battle): 更新Battle模块服务和Provider
- refactor(providers): 更新各模块Provider实现
- refactor(screens): 更新各模块页面

## [13.1.0] - 2026-06-14

### Added
- feat(cache): 新增统一缓存管理器(UnifiedCacheManager)
- feat(cache): 新增缓存兼容层(IndexDataCacheCompat, IndicatorCacheCompat等)
- feat(docs): 新增存储层一体化方案、缓存清理方案、项目规范制定等文档

### Changed
- refactor(repository): 更新K线仓库实现
- refactor(main): 更新主入口文件

## [13.0.0] - 2026-06-14

### Added
- feat(system): 新增日志服务(LogService)、日志文件管理器(LogFileManager)
- feat(system): 新增Sentry错误追踪服务(ErrorReporter, SentryService)
- feat(system): 新增性能监控器(PerformanceMonitor, PerformanceMonitorService)
- feat(system): 新增DebugLogManager调试日志管理器
- feat(battle): 完善Battle模块各服务和Provider
- feat(database): 更新数据库结构和DAO层

### Changed
- refactor(services): 重构数据服务层，优化缓存管理
- refactor(providers): 更新Provider实现，完善状态管理
- refactor(utils): 优化工具类，完善日志和监控功能
- refactor(screens): 更新各模块页面，完善UI和功能

## [12.4.0] - 2026-06-14

### Added
- refactor(navigation): 优化Battle Navigation导航逻辑
- refactor(docs): 完善实战模块多周期K线筛选文档

### Changed
- refactor(docs): 更新需求池文档

## [12.3.0] - 2026-06-13

### Added
- refactor(provider): 优化Battle Provider和ViewController
- refactor(chart): 优化周期K线构建器
- docs(battle): 完善Battle Provider拆分重构技术设计文档

## [12.2.0] - 2026-06-13

### Added
- fix(battle): 修复需求池和Battle Provider
- docs(battle): 新增多周期K线筛选功能说明文档

### Changed
- refactor(docs): 更新需求池文档

## [12.1.0] - 2026-06-13

### Added
- refactor(provider): 优化Battle Provider，完善多周期K线逻辑
- refactor(chart): 优化K线图表和周期选择器
- refactor(docs): 更新实战模块多周期K线筛选文档

### Changed
- refactor(battle): 更新ViewController和周期聚合器
- refactor(docs): 更新需求池和文档结构

## [12.0.0] - 2026-06-13

### Added
- feat(battle): 完善初始化流程，优化K线图表
- feat(chart): 优化周期聚合器和K线构建器
- test(battle): 新增周期聚合器单元测试

### Changed
- refactor(provider): 更新Battle Provider初始化逻辑
- refactor(chart): 优化K线图表容器显示
- refactor(docs): 更新实战模块多周期K线筛选文档

## [11.9.0] - 2026-06-13

### Added
- feat(battle): 重构Battle Provider，完善实战模块
- feat(chart): 完善周期聚合器和K线图表逻辑
- test(battle): 新增周期聚合器单元测试
- docs(battle): 更新Battle Provider拆分重构技术设计文档

### Changed
- refactor(battle): 更新实战模块多周期K线筛选_重构方案.md
- refactor(provider): 优化Battle ViewController和初始化器
- refactor(database): 更新K线DAO和数据库结构

## [11.8.0] - 2026-06-13

### Added
- refactor(battle): 优化战斗页面显示逻辑
- refactor(chart): 优化K线图表容器，完善显示逻辑

### Changed
- refactor(provider): 更新战斗Provider方法调用

## [11.7.0] - 2026-06-13

### Added
- feat(battle): 完善战斗Provider和ViewController
- feat(chart): 优化K线图表显示逻辑

### Changed
- refactor(battle): 更新战斗Provider方法
- refactor(chart): 优化周期K线构建器

## [11.6.0] - 2026-06-13

### Added
- feat(battle): 优化K线图表容器显示逻辑
- feat(battle): 完善周期K线构建器

### Changed
- refactor(battle): 更新战斗Provider配置
- refactor(chart): 优化上证综指显示逻辑

## [11.5.0] - 2026-06-13

### Added
- feat(battle): 完善切换股票功能
- feat(battle): 新增随机起始日期计算器(RandomStartDateCalculator)
- feat(battle): 优化候选股票池服务(StockCandidatePoolService)
- feat(battle): 新增战斗状态扩展方法

### Changed
- refactor(kline): 更新K线仓库和API接口
- refactor(battle): 更新战斗Provider和ViewController
- refactor(battle): 更新战斗初始化器逻辑

### Documentation
- docs: 新增切换股票功能相关文档

## [11.4.0] - 2026-06-13

### Added
- feat(battle): 完善上证综指K线功能优化
- feat(cache): 优化上证数据缓存管理
- feat(provider): 优化战斗Provider逻辑

### Changed
- refactor(index): 更新索引仓库和缓存管理器
- refactor(battle): 更新战斗页面和K线图表容器
- refactor(test): 更新相关单元测试用例

## [11.3.0] - 2026-06-12

### Added
- feat(battle): 完善实战页面显示上证综指K线功能
- feat(battle): 新增周期聚合器(PeriodAggregator)服务
- feat(battle): 新增周期K线构建器(PeriodKlineBuilder)服务
- feat(battle): 新增上证综指切换组件(ShanghaiIndexToggle)
- feat(cache): 新增上证数据缓存管理器(IndexDataCacheManager)
- feat(test): 新增上证综指相关单元测试和集成测试

### Changed
- refactor(battle): 更新战斗状态和Provider以支持上证综指显示
- refactor(battle): 更新K线图表容器以支持双数据源切换

## [11.2.0] - 2026-06-12

### Added
- feat(index): 新增上证数据单独导入功能
- feat(index): 新增hasIndexData检查方法

### Fixed
- fix(index): 修复index_data缺失的检查逻辑

## [11.1.0] - 2026-06-07

### Changed
- refactor(battle): 优化交易表单UI样式和代码格式
- refactor(battle): 完善股票信息栏和交易表单UI，优化响应式工具和排版样式

## [11.0.0] - 2026-06-07

### Added
- feat(battle): 新增网格订单执行系统
- feat(battle): 完善条件单和网格交易功能

## [Unreleased]

### Added
- feat(chart): 实现 K 线图蜡烛图组件
- feat(battle): 添加实战页面交易功能
- feat(training): 添加训练记录列表页面
- feat(home): 实现首页训练统计卡片
- feat(mine): 实现个人中心页面

### Fixed
- fix(nav): 修复训练页面返回按钮无响应问题
- fix(theme): 修复 AppTheme.primary 未定义问题

### Changed
- refactor(widgets): 优化 K 线图组件结构
- refactor(theme): 整理主题颜色配置

### Removed
- None

## [1.0.0] - 2026-05-13

### Added
- Initial release
- Basic K-line chart implementation
- Training simulation features
- Battle trading interface
