import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:path_provider/path_provider.dart';
import '../database/app_database.dart';
import '../database/database_service.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

/// 数据导入服务
/// 使用SQLite ATTACH命令高效复制数据表，处理表结构差异
class IndexDataImportService {
  static final IndexDataImportService _instance =
      IndexDataImportService._internal();
  static IndexDataImportService get instance => _instance;

  IndexDataImportService._internal();

  bool _hasImported = false;

  /// 检查是否需要导入数据
  /// 使用原生SQL查询避免drift类型映射问题
  Future<bool> needsImport() async {
    if (_hasImported) return false;

    try {
      final db = DatabaseService.instance.db as AppDatabase;

      final klineResult = await db
          .customSelect(
            'SELECT COUNT(*) as cnt FROM kline_data LIMIT 1',
          )
          .getSingle();
      final klineCount = klineResult.data['cnt'] as int;

      final indexResult = await db
          .customSelect(
            'SELECT COUNT(*) as cnt FROM index_data LIMIT 1',
          )
          .getSingle();
      final indexCount = indexResult.data['cnt'] as int;

      // 任一表为空都需要导入
      return klineCount == 0 || indexCount == 0;
    } catch (e) {
      logService.debug('❌ [IndexDataImportService] 检查数据失败: $e');
      return true;
    }
  }

  /// 从assets导入所有数据表（使用ATTACH高效复制）
  Future<void> importFromAssets() async {
    if (_hasImported) {
      logService.debug('✅ [IndexDataImportService] 数据已导入过，跳过');
      return;
    }

    try {
      logService.debug('📤 [IndexDataImportService] 开始从assets导入数据...');

      final ByteData data =
          await rootBundle.load('assets/data/stock_data/stock_data.db');
      final List<int> bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

      final tempDir = Directory.systemTemp;
      final tempDbPath = '${tempDir.path}/temp_stock_data.db';
      final tempFile = File(tempDbPath);
      await tempFile.writeAsBytes(bytes);

      logService.debug('📦 [IndexDataImportService] 临时数据库已创建: $tempDbPath');
      logService
          .debug('📦 [IndexDataImportService] 临时数据库大小: ${bytes.length} bytes');

      final tempDb = sqlite3.open(tempDbPath);

      final db = DatabaseService.instance.db as AppDatabase;
      final appDbPath = await _getAppDatabasePath();
      logService.debug('📦 [IndexDataImportService] 应用数据库路径: $appDbPath');

      final appDb = sqlite3.open(appDbPath);

      try {
        appDb.execute('ATTACH DATABASE "$tempDbPath" AS source');

        logService.debug('📊 [IndexDataImportService] 开始复制markets表...');
        appDb.execute('''
          INSERT OR REPLACE INTO markets (id, code, name, description, currency, enabled, sort_order, created_at, updated_at)
          SELECT id, code, name, '' as description, currency, enabled, sort_order, created_at, updated_at
          FROM source.markets
        ''');
        final marketsCount =
            appDb.select('SELECT COUNT(*) FROM markets').first[0];
        logService
            .debug('✅ [IndexDataImportService] markets表复制完成: $marketsCount 条');

        logService.debug('📊 [IndexDataImportService] 开始复制symbols表...');
        appDb.execute('''
          INSERT OR REPLACE INTO symbols (id, symbol, name, market_code, industry, sector, last_price, change, lot_size, min_tick, enabled, created_at, updated_at)
          SELECT id, symbol, name, market_code, 
                 '' as industry, 
                 '' as sector,
                 0.0 as last_price,
                 0.0 as change,
                 100 as lot_size,
                 0.01 as min_tick,
                 enabled,
                 COALESCE(created_at, CURRENT_TIMESTAMP) as created_at,
                 COALESCE(updated_at, CURRENT_TIMESTAMP) as updated_at
          FROM source.symbols
        ''');
        final symbolsCount =
            appDb.select('SELECT COUNT(*) FROM symbols').first[0];
        logService
            .debug('✅ [IndexDataImportService] symbols表复制完成: $symbolsCount 条');

        logService
            .debug('📊 [IndexDataImportService] 开始复制kline_data表（大数据量）...');
        final klineSourceCount =
            tempDb.select('SELECT COUNT(*) FROM kline_data').first[0];
        logService
            .debug('📊 [IndexDataImportService] 源数据量: $klineSourceCount 条');

        appDb.execute('''
          INSERT OR REPLACE INTO kline_data (symbol, market_code, period, trade_date, open, close, high, low, volume, amount, turnover_rate, pe, pb)
          SELECT symbol, market_code, period, trade_date, open, close, high, low, volume, amount,
                 COALESCE(turnover_rate, 0.0) as turnover_rate,
                 COALESCE(pe, 0.0) as pe,
                 COALESCE(pb, 0.0) as pb
          FROM source.kline_data
        ''');
        final klineCount =
            appDb.select('SELECT COUNT(*) FROM kline_data').first[0];
        logService
            .debug('✅ [IndexDataImportService] kline_data表复制完成: $klineCount 条');

        logService.debug('📊 [IndexDataImportService] 开始复制index_data表...');
        appDb.execute('''
          INSERT OR REPLACE INTO index_data (symbol, market_code, index_type, period, trade_date, open, close, high, low, volume, amount, prev_close)
          SELECT symbol, 
                 COALESCE(market_code, '') as market_code,
                 COALESCE(index_type, '') as index_type,
                 period, trade_date, open, close, high, low,
                 COALESCE(volume, 0.0) as volume,
                 COALESCE(amount, 0.0) as amount,
                 COALESCE(prev_close, 0.0) as prev_close
          FROM source.index_data
        ''');
        final indexCount =
            appDb.select('SELECT COUNT(*) FROM index_data').first[0];
        logService
            .debug('✅ [IndexDataImportService] index_data表复制完成: $indexCount 条');

        appDb.execute('DETACH DATABASE source');

        logService.debug('✅ [IndexDataImportService] 所有数据导入完成');
      } finally {
        appDb.dispose();
        tempDb.dispose();
        await tempFile.delete();
      }

      _hasImported = true;
    } catch (e, stackTrace) {
      logService.debug('❌ [IndexDataImportService] 导入失败: $e');
      logService.debug('❌ [IndexDataImportService] 堆栈: $stackTrace');
      rethrow;
    }
  }

  /// 单独导入上证数据（用于修复 index_data 缺失的情况）
  Future<void> importIndexDataOnly() async {
    try {
      logService.debug('📤 [IndexDataImportService] 开始单独导入上证数据...');

      final ByteData data =
          await rootBundle.load('assets/data/stock_data/stock_data.db');
      final List<int> bytes =
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

      final tempDir = Directory.systemTemp;
      final tempDbPath = '${tempDir.path}/temp_stock_data.db';
      final tempFile = File(tempDbPath);
      await tempFile.writeAsBytes(bytes);

      final appDbPath = await _getAppDatabasePath();
      final appDb = sqlite3.open(appDbPath);

      try {
        appDb.execute('ATTACH DATABASE "$tempDbPath" AS source');

        logService.debug('📊 [IndexDataImportService] 开始复制index_data表...');
        appDb.execute('''
          INSERT OR REPLACE INTO index_data (symbol, market_code, index_type, period, trade_date, open, close, high, low, volume, amount, prev_close)
          SELECT symbol, 
                 COALESCE(market_code, '') as market_code,
                 COALESCE(index_type, '') as index_type,
                 period, trade_date, open, close, high, low,
                 COALESCE(volume, 0.0) as volume,
                 COALESCE(amount, 0.0) as amount,
                 COALESCE(prev_close, 0.0) as prev_close
          FROM source.index_data
        ''');
        final indexCount =
            appDb.select('SELECT COUNT(*) FROM index_data').first[0];
        logService.debug(
            '✅ [IndexDataImportService] index_data表单独导入完成: $indexCount 条');

        appDb.execute('DETACH DATABASE source');
      } finally {
        appDb.dispose();
        await tempFile.delete();
      }

      logService.debug('✅ [IndexDataImportService] 上证数据单独导入完成');
    } catch (e, stackTrace) {
      logService.debug('❌ [IndexDataImportService] 单独导入上证数据失败: $e');
      logService.debug('❌ [IndexDataImportService] 堆栈: $stackTrace');
      rethrow;
    }
  }

  /// 检查上证数据是否存在
  Future<bool> hasIndexData() async {
    try {
      final db = DatabaseService.instance.db as AppDatabase;
      final result = await db
          .customSelect(
            'SELECT COUNT(*) as cnt FROM index_data LIMIT 1',
          )
          .getSingle();
      return (result.data['cnt'] as int) > 0;
    } catch (e) {
      logService.debug('❌ [IndexDataImportService] 检查上证数据失败: $e');
      return false;
    }
  }

  Future<String> _getAppDatabasePath() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    return '${dbFolder.path}/stock_data.db';
  }
}
