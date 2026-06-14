import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'tables/tables.dart';
import 'daos/daos.dart';
import '../services/holiday_initializer.dart';

part 'app_database.g.dart';

/// 主数据库入口
@DriftDatabase(
  tables: [
    Users,
    UserProfiles,
    UserPreferences,
    Markets,
    Symbols,
    KlineData,
    StockFilterResults,
    DailyStockStats,
    TrainingSessions,
    Trades,
    Positions,
    ConditionalOrders,
    OperationLogs,
    TrainingReports,
    UserHabits,
    TradingPatterns,
    StrategyTips,
    SystemConfigs,
    VersionHistory,
    Holidays,
    IndexData,
  ],
  daos: [
    UserDao,
    KlineDao,
    MarketDao,
    TrainingDao,
    TradeDao,
    AnalysisDao,
    ConfigDao,
    StockFilterDao,
    HolidayDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          logService.debug('🚀 [Migration] onCreate: 创建所有表');
          await m.createAll();
          await _initializeHolidays();
          logService.debug('✅ [Migration] onCreate: 完成');
        },
        onUpgrade: (Migrator m, int from, int to) async {
          logService.debug('🚀 [Migration] onUpgrade: from=$from, to=$to');
          if (from < 2) {
            logService.debug(
                '🔧 [Migration] 创建 stockFilterResults 和 dailyStockStats');
            await m.createTable(stockFilterResults);
            await m.createTable(dailyStockStats);
          }
          if (from < 3) {
            logService.debug('🔧 [Migration] 执行 _migrateImportData');
            await _migrateImportData(m);
          }
          if (from < 4) {
            logService.debug('🔧 [Migration] 创建 holidays');
            await m.createTable(holidays);
            await _initializeHolidays();
          }
          if (from < 5) {
            logService.debug('🔧 [Migration] 创建 indexData');
            await m.createTable(indexData);
          }
          if (from < 6) {
            // CR-004-Fix: 修复老训练记录中错误的 start_date 字段
            // 原因：saveTrainingRecordAndEnterReplay 在 state.trainingStartDate=null 时
            //   错用 endDate - state.trainingDays (旧值 283) 计算 startDate
            //   导致 startDate 错位（训练开始日 - 133 天）
            // 修复：将 start_date 重新计算为 end_date - 150 days (BattleConfig.defaultTrainingDays)
            // 注意：start_date 列是 INTEGER（unix timestamp 秒），不能直接用 datetime() 函数
            //       会返回字符串导致类型不匹配；改用算术运算
            await m.database.customStatement('''
              UPDATE training_sessions
              SET start_date = end_date - (150 * 86400)
              WHERE (end_date - start_date) > (160 * 86400)
                AND status = 'completed';
            ''');
          }
          // CR-004-Fix-Round5: 新增 initial_start_index 字段
          // 用于保存实战时的 initialStartIndex，确保复盘时索引一致
          if (from < 7) {
            logService.debug(
                '🔧 [Migration] training_sessions 表增加 initial_start_index 字段');
            await m.addColumn(
                trainingSessions, trainingSessions.initialStartIndex);
            // 老数据不需要回填，复盘时会通过 session.startDate 计算得出
            logService.debug('🔧 [Migration] initial_start_index 字段添加完成');
          }
          logService.debug('✅ [Migration] onUpgrade: 完成');
        },
      );

  Future<void> _migrateImportData(Migrator m) async {
    await customStatement('''
      INSERT OR IGNORE INTO markets (code, name, currency, enabled, sort_order, created_at, updated_at)
      VALUES ('XSHG', '上海证券交易所', 'CNY', 1, 1, datetime('now'), datetime('now'))
    ''');
    await customStatement('''
      INSERT OR IGNORE INTO markets (code, name, currency, enabled, sort_order, created_at, updated_at)
      VALUES ('XSHE', '深圳证券交易所', 'CNY', 1, 2, datetime('now'), datetime('now'))
    ''');
    await customStatement('''
      UPDATE symbols SET market_code = 'A股'
      WHERE market_code IS NULL OR market_code = ''
    ''');
    await customStatement('''
      INSERT OR IGNORE INTO markets (code, name, currency, enabled, sort_order, created_at, updated_at)
      VALUES ('A股', 'A股市场', 'CNY', 1, 1, datetime('now'), datetime('now'))
    ''');
  }

  Future<void> _initializeHolidays() async {
    final initializer = HolidayInitializer(holidayDao);
    await initializer.initializeHolidays();
  }
}

/// 打开数据库连接
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dbFolder.path, 'stock_data.db');
    final file = File(dbPath);

    logService.debug('📦 [DB] 数据库路径: $dbPath');
    logService.debug('📦 [DB] 数据库是否存在: ${file.existsSync()}');
    if (file.existsSync()) {
      logService.debug('📦 [DB] 数据库文件大小: ${file.lengthSync()} bytes');
    }

    try {
      return NativeDatabase(
        file,
        setup: (db) {
          db.execute('PRAGMA journal_mode = WAL');
          db.execute('PRAGMA cache_size = -2000');
          db.execute('PRAGMA synchronous = NORMAL');
        },
      );
    } catch (e) {
      logService.debug('❌ NativeDatabase 创建失败，尝试使用内存数据库: $e');
      return NativeDatabase.memory(
        setup: (db) {
          db.execute('PRAGMA journal_mode = WAL');
        },
      );
    }
  });
}
