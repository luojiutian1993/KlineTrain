import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'data/cache/replay_cache.dart';
import 'data/database/database_service.dart';
import 'data/services/index_data_import_service.dart';
import 'data/services/time_range_service.dart';
import 'data/services/cache/unified_cache_manager.dart';
import 'data/services/pool_precompute_service.dart';
import 'shared/utils/log_service.dart';
import 'shared/utils/performance_monitor.dart';
import 'shared/utils/health_monitor.dart';
import 'shared/widgets/error_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load();
    logService.info('环境配置加载完成');

    PerformanceMonitor.initialize(enabled: true);
    logService.info('性能监控系统初始化完成');

    HealthMonitor.initialize();
    _registerHealthChecks();
    logService.info('健康监控系统初始化完成');

    // 初始化统一缓存管理器
    await _initializeUnifiedCache();
    logService.info('统一缓存管理器初始化完成');

    await DatabaseService.instance.initialize();
    logService.info('数据库初始化完成');

    // 检查候选池是否为空，如果为空则触发全量重建
    await _checkAndRebuildPoolIfEmpty();

    // 预热日期范围缓存（避免后续重复全表查询）
    await _preheatDateRangeCache();

    await _initializeReplayCache();
    logService.info('复盘缓存初始化完成');

    await _initializeIndexData();
    logService.info('上证综指数据初始化完成');

    // 报告缓存状态
    _reportCacheStatus();

    healthMonitor.startPeriodicChecks();
    logService.info('定时健康检查已启动');

    runApp(
      const ProviderScope(
        child: MyApp(),
      ),
    );
  } catch (e, stackTrace) {
    logService.error('应用初始化失败', error: e, stackTrace: stackTrace);

    runApp(
      ErrorPage(
        errorMessage: '应用初始化失败\n${e.toString()}',
        onRetry: () {
          main();
        },
      ),
    );
  }
}

/// 初始化统一缓存管理器
Future<void> _initializeUnifiedCache() async {
  try {
    logService.debug('📦 [Main] 开始初始化统一缓存管理器...');
    final cache = UnifiedCacheManager();
    await cache.initialize();
    logService.debug('📦 [Main] 统一缓存管理器初始化完成');
  } catch (e) {
    logService.debug('❌ [Main] 统一缓存管理器初始化失败: $e');
    logService.error('统一缓存管理器初始化失败', error: e);
  }
}

/// 报告缓存状态
void _reportCacheStatus() {
  try {
    final cache = UnifiedCacheManager();
    cache.report();
  } catch (e) {
    logService.debug('❌ [Main] 报告缓存状态失败: $e');
  }
}

/// 初始化复盘缓存
/// [userId] - 数据库用户ID，如果为 null 则跳过初始化（延迟到登录后）
Future<void> _initializeReplayCache({int? userId}) async {
  if (userId == null) {
    logService.debug('📦 [Main] 复盘缓存跳过初始化（未登录）');
    return;
  }

  try {
    logService.debug('📦 [Main] 开始初始化复盘缓存... userId=$userId');
    await ReplayCache().initialize(userId);
    logService.debug('📦 [Main] 复盘缓存初始化完成');
  } catch (e) {
    logService.debug('❌ [Main] 复盘缓存初始化失败: $e');
    logService.error('复盘缓存初始化失败', error: e);
  }
}

/// 预热日期范围缓存（应用启动时执行一次，后续零延迟）
Future<void> _preheatDateRangeCache() async {
  try {
    logService.debug('📦 [Main] 开始预热日期范围缓存...');
    final dao = DatabaseService.instance.stockFilterDao;
    final range = await dao.getKlineDateRange();
    TimeRangeService.setCachedRange(range);
    logService.debug('📦 [Main] 日期范围缓存预热完成: $range');
    logService.info('日期范围缓存预热完成: $range');
  } catch (e) {
    logService.debug('❌ [Main] 日期范围缓存预热失败: $e');
    logService.error('日期范围缓存预热失败', error: e);
  }
}

/// 初始化上证综指数据
Future<void> _initializeIndexData() async {
  try {
    logService.debug('📥 [Main] 开始检查是否需要导入数据...');
    final importService = IndexDataImportService.instance;
    final needs = await importService.needsImport();
    logService.debug('📥 [Main] needsImport: $needs');

    if (needs) {
      logService.debug('📥 [Main] 数据为空，开始导入...');
      logService.info('数据为空，开始导入...');
      await importService.importFromAssets();
      logService.debug('📥 [Main] 数据导入完成');
      logService.info('数据导入完成');
    } else {
      logService.debug('📥 [Main] 数据已存在，跳过导入');
      logService.info('数据已存在，跳过导入');
    }
  } catch (e) {
    logService.debug('❌ [Main] 数据初始化失败: $e');
    logService.error('数据初始化失败', error: e);
  }
}

/// 检查候选池是否为空，如果为空则触发全量重建
Future<void> _checkAndRebuildPoolIfEmpty() async {
  try {
    logService.debug('📦 [Main] 检查候选池数据...');
    final database = DatabaseService.instance.db;
    final precomputeService = PoolPrecomputeService(database);
    final stats = await precomputeService.getPoolStats();
    final total = stats.values.fold(0, (a, b) => a + b);

    if (total == 0) {
      logService.info('候选池为空，触发全量重建...');
      await precomputeService.rebuildAllConditions();

      final afterStats = await precomputeService.getPoolStats();
      final afterTotal = afterStats.values.fold(0, (a, b) => a + b);

      logService.info('候选池全量重建完成，共生成 $afterTotal 条记录');
    } else {
      logService.info('候选池已有 $total 条数据，跳过重建');
    }
  } catch (e) {
    logService.debug('❌ [Main] 候选池检查或重建失败: $e');
    logService.error('候选池检查或重建失败', error: e);
  }
}

void _registerHealthChecks() {
  healthMonitor.registerCheck('database', () async {
    final stopwatch = Stopwatch()..start();
    try {
      final db = DatabaseService.instance;
      if (db.database != null) {
        stopwatch.stop();
        return HealthCheckResult(
          component: 'database',
          status: HealthStatus.healthy,
          message: '数据库连接正常',
          responseTime: stopwatch.elapsed,
        );
      } else {
        stopwatch.stop();
        return HealthCheckResult(
          component: 'database',
          status: HealthStatus.unhealthy,
          message: '数据库实例为空',
          responseTime: stopwatch.elapsed,
        );
      }
    } catch (e) {
      stopwatch.stop();
      return HealthCheckResult(
        component: 'database',
        status: HealthStatus.unhealthy,
        message: '数据库连接失败: $e',
        responseTime: stopwatch.elapsed,
      );
    }
  });

  healthMonitor.registerCheck('app_initialization', () async {
    return HealthCheckResult(
      component: 'app_initialization',
      status: HealthStatus.healthy,
      message: '应用初始化完成',
    );
  });

  healthMonitor.registerCheck('cache', () async {
    try {
      final cache = UnifiedCacheManager();
      if (cache.isInitialized) {
        final memory = cache.getMemoryUsage();
        return HealthCheckResult(
          component: 'cache',
          status: HealthStatus.healthy,
          message: '缓存已初始化，使用 ${memory.estimatedMemoryMB}MB',
          responseTime: Duration.zero,
        );
      } else {
        return HealthCheckResult(
          component: 'cache',
          status: HealthStatus.unhealthy,
          message: '缓存未初始化',
          responseTime: Duration.zero,
        );
      }
    } catch (e) {
      return HealthCheckResult(
        component: 'cache',
        status: HealthStatus.unhealthy,
        message: '缓存检查失败: $e',
        responseTime: Duration.zero,
      );
    }
  });
}
