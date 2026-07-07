#!/usr/bin/env dart

/// 候选池重建工具
///
/// 用法:
///   dart run bin/rebuild_pool.dart           # 全量重建
///   dart run bin/rebuild_pool.dart --help    # 显示帮助
library;

import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/services/pool_precompute_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// 入口点
Future<void> main(List<String> args) async {
  print('🔄 候选池重建工具');
  print('========================');

  if (args.contains('--help') || args.contains('-h')) {
    print('''
用法:
  dart run bin/rebuild_pool.dart [--condition=<code>]

示例:
  dart run bin/rebuild_pool.dart
  dart run bin/rebuild_pool.dart --condition=limit_up
  dart run bin/rebuild_pool.dart --condition=limit_up,year_high
  dart run bin/rebuild_pool.dart --help
''');
    return;
  }

  try {
    // 获取数据库路径
    final appDocDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(appDocDir.path, 'kline_trainer.db');
    print('📁 数据库路径: $dbPath');

    // 创建数据库连接
    final database = AppDatabase();
    print('✅ 数据库连接成功');

    // 创建预计算服务
    final precomputeService = PoolPrecomputeService(database);
    print('✅ 预计算服务初始化成功');

    // 执行全量重建
    print('\n🚀 开始全量重建候选池...');
    await precomputeService.rebuildAllConditions();

    // 获取统计信息
    final stats = await precomputeService.getPoolStats();
    print('\n📊 候选池统计:');
    stats.forEach((condition, count) {
      print('  ${condition.label}: $count 条');
    });

    print('\n✅ 全量重建完成!');
    await database.close();
  } catch (e, stack) {
    print('❌ 重建失败: $e');
    print(stack);
    exit(1);
  }
}
