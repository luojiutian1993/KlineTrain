import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';
import '../database/app_database.dart';
import '../database/database_service.dart';

/// 数据导入服务
/// 从assets数据库导入所有必要的数据表到应用数据库
class IndexDataImportService {
  static final IndexDataImportService _instance =
      IndexDataImportService._internal();
  static IndexDataImportService get instance => _instance;

  IndexDataImportService._internal();

  bool _hasImported = false;

  /// 检查是否需要导入数据
  Future<bool> needsImport() async {
    if (_hasImported) return false;

    try {
      final db = DatabaseService.instance.db as AppDatabase;
      
      // 检查kline_data是否为空（主要数据）
      final klineCount = await (db.select(db.klineData)..limit(1)).get().then((rows) => rows.length);
      if (klineCount == 0) return true;
      
      // 检查index_data是否为空
      final indexCount = await (db.select(db.indexData)..limit(1)).get().then((rows) => rows.length);
      if (indexCount == 0) return true;
      
      return false;
    } catch (e) {
      print('❌ [IndexDataImportService] 检查数据失败: $e');
      return true;
    }
  }

  /// 从assets导入所有数据表
  Future<void> importFromAssets() async {
    if (_hasImported) {
      print('✅ [IndexDataImportService] 数据已导入过，跳过');
      return;
    }

    try {
      print('📤 [IndexDataImportService] 开始从assets导入数据...');

      final ByteData data =
          await rootBundle.load('assets/data/stock_data/stock_data.db');
      final List<int> bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

      final tempDir = Directory.systemTemp;
      final tempDbPath = '${tempDir.path}/temp_stock_data.db';
      final tempFile = File(tempDbPath);
      await tempFile.writeAsBytes(bytes);

      final tempDb = sqlite3.open(tempDbPath);
      final db = DatabaseService.instance.db as AppDatabase;

      await _importMarkets(tempDb, db);
      await _importSymbols(tempDb, db);
      await _importKlineData(tempDb, db);
      await _importIndexData(tempDb, db);

      tempDb.dispose();
      await tempFile.delete();

      _hasImported = true;
      print('✅ [IndexDataImportService] 所有数据导入完成');
    } catch (e) {
      print('❌ [IndexDataImportService] 导入失败: $e');
      rethrow;
    }
  }

  Future<void> _importMarkets(Database tempDb, AppDatabase db) async {
    final result = tempDb.select('SELECT * FROM markets');
    print('📊 [IndexDataImportService] 发现 ${result.length} 条markets数据');
    
    int count = 0;
    for (final row in result) {
      await db.into(db.markets).insertOnConflictUpdate(
            MarketsCompanion.insert(
              code: row['code'] as String,
              name: row['name'] as String,
              description: Value((row['description'] ?? '') as String),
              currency: row['currency'] as String,
              enabled: Value((row['enabled'] as int?) == 1),
              sortOrder: Value((row['sort_order'] as int?) ?? 1),
            ),
          );
      count++;
    }
    print('✅ [IndexDataImportService] markets表导入完成，共 $count 条');
  }

  Future<void> _importSymbols(Database tempDb, AppDatabase db) async {
    final result = tempDb.select('SELECT * FROM symbols');
    print('📊 [IndexDataImportService] 发现 ${result.length} 条symbols数据');
    
    int count = 0;
    for (final row in result) {
      await db.into(db.symbols).insertOnConflictUpdate(
            SymbolsCompanion.insert(
              symbol: row['symbol'] as String,
              name: row['name'] as String,
              marketCode: row['market_code'] as String,
              industry: Value((row['industry'] ?? '') as String),
              sector: Value((row['sector'] ?? '') as String),
              lastPrice: Value((row['last_price'] as double?) ?? 0.0),
              change: Value((row['change'] as double?) ?? 0.0),
              lotSize: Value((row['lot_size'] as int?) ?? 100),
              minTick: Value((row['min_tick'] as double?) ?? 0.01),
              enabled: Value((row['enabled'] as int?) == 1),
            ),
          );
      count++;
      if (count % 1000 == 0) {
        print('🔄 [IndexDataImportService] symbols已处理 $count 条');
      }
    }
    print('✅ [IndexDataImportService] symbols表导入完成，共 $count 条');
  }

  Future<void> _importKlineData(Database tempDb, AppDatabase db) async {
    final result = tempDb.select('SELECT * FROM kline_data');
    print('📊 [IndexDataImportService] 发现 ${result.length} 条kline_data数据');
    
    int count = 0;
    for (final row in result) {
      DateTime tradeDate;
      try {
        if (row['trade_date'] is String) {
          tradeDate = DateTime.parse(row['trade_date'] as String);
        } else {
          tradeDate = DateTime.now();
        }
      } catch (e) {
        tradeDate = DateTime.now();
      }
      
      await db.into(db.klineData).insertOnConflictUpdate(
            KlineDataCompanion.insert(
              symbol: row['symbol'] as String,
              marketCode: (row['market_code'] ?? '') as String,
              period: row['period'] as String,
              tradeDate: tradeDate,
              open: (row['open'] as double?) ?? 0.0,
              close: (row['close'] as double?) ?? 0.0,
              high: (row['high'] as double?) ?? 0.0,
              low: (row['low'] as double?) ?? 0.0,
              volume: (row['volume'] as double?) ?? 0.0,
              amount: (row['amount'] as double?) ?? 0.0,
              turnoverRate: Value((row['turnover_rate'] as double?) ?? 0.0),
              pe: Value((row['pe'] as double?) ?? 0.0),
              pb: Value((row['pb'] as double?) ?? 0.0),
            ),
          );
      count++;
      if (count % 10000 == 0) {
        print('🔄 [IndexDataImportService] kline_data已处理 $count 条');
      }
    }
    print('✅ [IndexDataImportService] kline_data表导入完成，共 $count 条');
  }

  Future<void> _importIndexData(Database tempDb, AppDatabase db) async {
    final result = tempDb.select('SELECT * FROM index_data');
    print('📊 [IndexDataImportService] 发现 ${result.length} 条index_data数据');
    
    int count = 0;
    for (final row in result) {
      await db.into(db.indexData).insertOnConflictUpdate(
            IndexDataCompanion.insert(
              symbol: row['symbol'] as String,
              marketCode: (row['market_code'] ?? '') as String,
              indexType: (row['index_type'] ?? '') as String,
              period: row['period'] as String,
              tradeDate: row['trade_date'] as String,
              open: (row['open'] as double?) ?? 0.0,
              close: (row['close'] as double?) ?? 0.0,
              high: (row['high'] as double?) ?? 0.0,
              low: (row['low'] as double?) ?? 0.0,
              volume: Value((row['volume'] as double?) ?? 0.0),
              amount: Value((row['amount'] as double?) ?? 0.0),
              prevClose: Value((row['prev_close'] as double?) ?? 0.0),
            ),
          );
      count++;
      if (count % 1000 == 0) {
        print('🔄 [IndexDataImportService] index_data已处理 $count 条');
      }
    }
    print('✅ [IndexDataImportService] index_data表导入完成，共 $count 条');
  }
}
