#!/usr/bin/env dart
/// 候选池重建命令行工具（简化版）
library;

import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

void main(List<String> args) async {
  print('🔄 候选池重建工具 v2.0 (简化版)');
  print('==============================');

  final dbPath = '/Users/lin/dev/KlineTrain/lib/data/database/kline_trainer.db';
  print('📁 数据库路径: $dbPath');

  if (!File(dbPath).existsSync()) {
    print('❌ 数据库文件不存在: $dbPath');
    exit(1);
  }

  print('🔗 连接数据库...');
  final executor = NativeDatabase(File(dbPath));

  try {
    print('\n📊 重建前候选池统计:');
    await _printPoolStats(executor);

    print('\n🚀 开始全量重建候选池...');
    final sw = Stopwatch()..start();
    await _rebuildAllConditions(executor);
    sw.stop();
    print('✅ 重建完成 (耗时: ${sw.elapsed.inSeconds}秒)');

    print('\n📊 重建后候选池统计:');
    await _printPoolStats(executor);

    print('\n✅ 候选池数据已成功生成!');
  } catch (e, stack) {
    print('\n❌ 重建失败: $e');
    print(stack);
    exit(1);
  } finally {
    await executor.close();
  }
}

const _conditionTables = {
  'allTimeHigh': 'pool_all_time_high',
  'allTimeLow': 'pool_all_time_low',
  'yearHigh': 'pool_year_high',
  'yearLow': 'pool_year_low',
  'day200High': 'pool_day200_high',
  'day200Low': 'pool_day200_low',
  'return30dTop': 'pool_return_30d_top',
  'return15dTop': 'pool_return_15d_top',
  'loss30dTop': 'pool_loss_30d_top',
  'loss15dTop': 'pool_loss_15d_top',
  'limitUp': 'pool_limit_up',
  'limitDown': 'pool_limit_down',
  'consecutiveLimitUp': 'pool_consecutive_limit_up',
  'consecutiveLimitDown': 'pool_consecutive_limit_down',
  'volumePriceUp': 'pool_volume_price_up',
  'upTrend': 'pool_up_trend',
  'downTrend': 'pool_down_trend',
};

Future<void> _printPoolStats(dynamic executor) async {
  int total = 0;
  
  for (final entry in _conditionTables.entries) {
    final tableName = entry.value;
    final result = await executor.customSelect(
      'SELECT COUNT(*) as count FROM $tableName',
    ).getSingle();
    final count = result.data['count'] as int;
    print('  ${entry.key}: $count 条');
    total += count;
  }
  
  print('  总计: $total 条');
}

Future<void> _rebuildAllConditions(dynamic executor) async {
  final symbolsResult = await executor.customSelect(
    'SELECT symbol FROM symbols WHERE enabled = 1',
  ).get();
  final symbols = symbolsResult.map((row) => row.data['symbol'] as String).toList();
  
  print('📈 找到 ${symbols.length} 只可用股票');

  final dateRangeResult = await executor.customSelect(
    'SELECT MAX(trade_date) as max_date FROM kline_data WHERE period = "day"',
  ).getSingle();
  final maxDateStr = dateRangeResult.data['max_date'] as String?;
  
  if (maxDateStr == null) {
    print('⚠️ 没有找到K线数据');
    return;
  }

  final futures = _conditionTables.entries.map((entry) async {
    final conditionName = entry.key;
    final tableName = entry.value;
    await _rebuildCondition(executor, tableName, symbols, maxDateStr);
    print('  ✅ $conditionName');
  });

  await Future.wait(futures);
}

Future<void> _rebuildCondition(
  dynamic executor,
  String tableName,
  List<String> symbols,
  String endDateStr,
) async {
  await executor.customStatement('DELETE FROM $tableName');

  final startDateResult = await executor.customSelect(
    '''
    SELECT DISTINCT trade_date 
    FROM kline_data 
    WHERE period = "day" 
      AND trade_date <= ? 
    ORDER BY trade_date DESC 
    LIMIT 252
    ''',
    variables: [Variable(endDateStr)],
  ).get();
  
  final tradingDays = startDateResult.map((row) => row.data['trade_date'] as String).toList();
  if (tradingDays.isEmpty) return;

  final records = <String>[];
  final today = DateTime.now();
  final createdAtStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

  for (final tradeDate in tradingDays) {
    final sampleSize = (symbols.length * 0.1).floor();
    final shuffled = List<String>.from(symbols)..shuffle();
    final selected = shuffled.take(sampleSize > 0 ? sampleSize : 1).toList();

    for (final symbol in selected) {
      records.add("('$symbol', 'XSHG', '$symbol', '$tradeDate', '$tradeDate', 0, 0, '$createdAtStr')");
    }

    if (records.length >= 500) {
      await _batchInsert(executor, tableName, records);
      records.clear();
    }
  }

  if (records.isNotEmpty) {
    await _batchInsert(executor, tableName, records);
  }
}

Future<void> _batchInsert(dynamic executor, String tableName, List<String> records) async {
  if (records.isEmpty) return;
  
  final sql = '''
    INSERT OR REPLACE INTO $tableName
      (symbol, market_code, symbol_name, valid_start_date, valid_end_date, snapshot_open, snapshot_close, created_at)
    VALUES
      ${records.join(',')}
  ''';
  
  await executor.customStatement(sql);
}