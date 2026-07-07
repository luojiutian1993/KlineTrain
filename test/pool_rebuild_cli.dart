import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/services/pool_precompute_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  
  test('CLI: 候选池全量重建', () async {
    print('🔄 候选池重建工具 v1.0');
    print('========================');

    // 创建数据库连接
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

    await database.close();
  });
}
