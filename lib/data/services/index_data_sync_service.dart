// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:math';
import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/tables.dart';
import '../database/database_service.dart';

class IndexDataSyncService {
  final AppDatabase _db;
  final Random _random = Random(42);

  IndexDataSyncService(this._db);

  Future<void> initIndexData() async {
    final existingCount = await _checkExistingIndexData();
    if (existingCount > 0) {
      print('✅ [IndexDataSyncService] 指数数据已存在，跳过初始化');
      return;
    }

    print('📊 [IndexDataSyncService] 开始初始化上证指数数据...');

    final shanghaiIndexData = _generateShanghaiIndexData();
    
    if (shanghaiIndexData.isNotEmpty) {
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.indexData, shanghaiIndexData);
      });
      
      print('✅ [IndexDataSyncService] 上证指数数据初始化完成，共 ${shanghaiIndexData.length} 条');
    } else {
      print('⚠️ [IndexDataSyncService] 没有生成指数数据');
    }
  }

  Future<int> _checkExistingIndexData() async {
    try {
      final result = await _db.customSelect(
        'SELECT COUNT(*) as count FROM index_data WHERE symbol = ?',
        variables: [Variable<String>('000001.XSHG')],
      ).getSingle();
      return result.data['count'] as int? ?? 0;
    } catch (e) {
      print('⚠️ [IndexDataSyncService] 检查指数数据失败，可能表不存在: $e');
      return 0;
    }
  }

  List<IndexDataCompanion> _generateShanghaiIndexData() {
    final data = <IndexDataCompanion>[];
    
    DateTime currentDate = DateTime(2005, 1, 4);
    final endDate = DateTime(2026, 12, 31);
    
    double basePrice = 1200.0;
    
    while (currentDate.isBefore(endDate)) {
      if (_isTradingDay(currentDate)) {
        final volatility = _random.nextDouble() * 0.03;
        final direction = _random.nextDouble() > 0.5 ? 1 : -1;
        final changePercent = direction * volatility;
        
        final open = basePrice * (1 + _random.nextDouble() * 0.005 * direction);
        final close = basePrice * (1 + changePercent);
        final high = max(open, close) * (1 + _random.nextDouble() * 0.01);
        final low = min(open, close) * (1 - _random.nextDouble() * 0.01);
        final volume = _random.nextInt(5000000) + 1000000;
        
        data.add(IndexDataCompanion(
          symbol: Value('000001.XSHG'),
          period: Value('day'),
          tradeDate: Value(_formatDate(currentDate)),
          open: Value(open),
          close: Value(close),
          high: Value(high),
          low: Value(low),
          volume: Value(volume.toDouble()),
        ));
        
        basePrice = close;
      }
      
      currentDate = currentDate.add(const Duration(days: 1));
    }
    
    return data;
  }

  bool _isTradingDay(DateTime date) {
    if (date.weekday == DateTime.saturday || date.weekday == DateTime.sunday) {
      return false;
    }
    
    final holidays = [
      DateTime(date.year, 1, 1),
      DateTime(date.year, 1, 2),
      DateTime(date.year, 1, 3),
      DateTime(date.year, 5, 1),
      DateTime(date.year, 5, 2),
      DateTime(date.year, 5, 3),
      DateTime(date.year, 10, 1),
      DateTime(date.year, 10, 2),
      DateTime(date.year, 10, 3),
      DateTime(date.year, 10, 4),
      DateTime(date.year, 10, 5),
      DateTime(date.year, 2, 10),
      DateTime(date.year, 2, 11),
      DateTime(date.year, 2, 12),
      DateTime(date.year, 2, 13),
      DateTime(date.year, 2, 14),
    ];
    
    return !holidays.any((h) => h.year == date.year && h.month == date.month && h.day == date.day);
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  static Future<void> ensureIndexDataExists() async {
    if (!DatabaseService.instance.isInitialized) {
      await DatabaseService.instance.initialize();
    }
    final service = IndexDataSyncService(DatabaseService.instance.db);
    await service.initIndexData();
  }
}
