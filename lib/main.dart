// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'data/cache/replay_cache.dart';
import 'data/database/database_service.dart';
import 'data/services/index_data_import_service.dart';
import 'data/services/time_range_service.dart';
import 'shared/utils/logger.dart';
import 'shared/utils/performance_monitor.dart';
import 'shared/utils/health_monitor.dart';
import 'shared/widgets/error_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load();
    appLogger.i('环境配置加载完成');

    PerformanceMonitor.initialize(enabled: true);
    appLogger.i('性能监控系统初始化完成');

    HealthMonitor.initialize();
    _registerHealthChecks();
    appLogger.i('健康监控系统初始化完成');

    await DatabaseService.instance.initialize();
    appLogger.i('数据库初始化完成');

    // 预热日期范围缓存（避免后续重复全表查询）
    await _preheatDateRangeCache();

    await _initializeReplayCache();
    appLogger.i('复盘缓存初始化完成');

    await _initializeIndexData();
    appLogger.i('上证综指数据初始化完成');

    healthMonitor.startPeriodicChecks();
    appLogger.i('定时健康检查已启动');

    runApp(
      const ProviderScope(
        child: MyApp(),
      ),
    );
  } catch (e, stackTrace) {
    appLogger.e('应用初始化失败', error: e, stackTrace: stackTrace);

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

/// 初始化复盘缓存
Future<void> _initializeReplayCache() async {
  try {
    print('📦 [Main] 开始初始化复盘缓存...');
    const defaultUserId = 1;
    await ReplayCache().initialize(defaultUserId);
    print('📦 [Main] 复盘缓存初始化完成');
  } catch (e) {
    print('❌ [Main] 复盘缓存初始化失败: $e');
    appLogger.e('复盘缓存初始化失败', error: e);
  }
}

/// 预热日期范围缓存（应用启动时执行一次，后续零延迟）
Future<void> _preheatDateRangeCache() async {
  try {
    print('📦 [Main] 开始预热日期范围缓存...');
    final dao = DatabaseService.instance.stockFilterDao;
    final range = await dao.getKlineDateRange();
    TimeRangeService.setCachedRange(range);
    print('📦 [Main] 日期范围缓存预热完成: $range');
    appLogger.i('日期范围缓存预热完成: $range');
  } catch (e) {
    print('❌ [Main] 日期范围缓存预热失败: $e');
    appLogger.e('日期范围缓存预热失败', error: e);
  }
}

/// 初始化上证综指数据
Future<void> _initializeIndexData() async {
  try {
    print('📥 [Main] 开始检查是否需要导入数据...');
    final importService = IndexDataImportService.instance;
    
    // 检查上证数据是否存在
    final hasIndexData = await importService.hasIndexData();
    print('📥 [Main] hasIndexData: $hasIndexData');
    
    if (!hasIndexData) {
      print('📥 [Main] 上证数据缺失，开始单独导入...');
      appLogger.i('上证数据缺失，开始单独导入...');
      await importService.importIndexDataOnly();
      print('📥 [Main] 上证数据单独导入完成');
      appLogger.i('上证数据单独导入完成');
    } else {
      print('📥 [Main] 上证数据已存在，跳过导入');
      appLogger.i('上证数据已存在，跳过导入');
    }
  } catch (e) {
    print('❌ [Main] 上证数据初始化失败: $e');
    appLogger.e('上证数据初始化失败', error: e);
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
}
