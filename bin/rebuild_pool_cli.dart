#!/usr/bin/env dart

/// 候选池重建命令行工具
/// 不修改现有代码，仅调用预计算服务
library;

import 'dart:io';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/services/pool_precompute_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  print('🔄 候选池重建工具 v1.0');
  print('========================');

  try {
    // 获取数据库路径
    final appDocDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(appDocDir.path, 'kline_trainer.db');
    print('📁 数据库路径: $dbPath');

    // 检查数据库文件是否存在
    if (!File(dbPath).existsSync()) {
      print('❌ 数据库文件不存在: $dbPath');
      exit(1);
    }

    // 创建数据库连接
    print('🔗 连接数据库...');
    final database = AppDatabase();
    print('✅ 数据库连接成功');

    // 创建预计算服务
    final precomputeService = PoolPrecomputeService(database);
    print('✅ 预计算服务初始化成功');

    // 获取重建前统计
    final beforeStats = await precomputeService.getPoolStats();
    final beforeTotal = beforeStats.values.fold(0, (a, b) => a + b);
    print('\n📊 重建前数据量: $beforeTotal 条');

    // 执行全量重建
    print('\n🚀 开始全量重建候选池...');
    final sw = Stopwatch()..start();
    await precomputeService.rebuildAllConditions();
    sw.stop();
    print('✅ 重建完成 (耗时: ${sw.elapsed.inSeconds}秒)');

    // 获取重建后统计
    final afterStats = await precomputeService.getPoolStats();
    print('\n📊 重建后候选池统计:');
    afterStats.forEach((condition, count) {
      print('  ${condition.label}: $count 条');
    });

    final afterTotal = afterStats.values.fold(0, (a, b) => a + b);
    print('\n📈 总计: $afterTotal 条记录');
    print('➕ 新增: ${afterTotal - beforeTotal} 条记录');

    // 验证数据
    if (afterTotal > 0) {
      print('\n✅ 候选池数据已成功生成!');
    } else {
      print('\n⚠️ 候选池仍为空，请检查数据源');
    }

    await database.close();
  } catch (e, stack) {
    print('\n❌ 重建失败: $e');
    print(stack);
    exit(1);
  }
}
