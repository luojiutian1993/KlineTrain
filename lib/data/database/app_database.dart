// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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

  /// 构造：使用指定 QueryExecutor（仅用于单元测试）
  ///
  /// [REQ-054] 提供给条件单相关单元测试，避免污染本地文件。
  /// 生产代码请使用默认构造 [AppDatabase]。
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          print('🚀 [Migration] onCreate: 创建所有表');
          await m.createAll();
          await _initializeHolidays();
          print('✅ [Migration] onCreate: 完成');
        },
        onUpgrade: (Migrator m, int from, int to) async {
          print('🚀 [Migration] onUpgrade: from=$from, to=$to');
          if (from < 2) {
            print('🔧 [Migration] 创建 stockFilterResults 和 dailyStockStats');
            await m.createTable(stockFilterResults);
            await m.createTable(dailyStockStats);
          }
          if (from < 3) {
            print('🔧 [Migration] 执行 _migrateImportData');
            await _migrateImportData(m);
          }
          if (from < 4) {
            print('🔧 [Migration] 创建 holidays');
            await m.createTable(holidays);
            await _initializeHolidays();
          }
          if (from < 5) {
            print('🔧 [Migration] 创建 indexData');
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
            print(
                '🔧 [Migration] training_sessions 表增加 initial_start_index 字段');
            await m.addColumn(
                trainingSessions, trainingSessions.initialStartIndex);
            // 老数据不需要回填，复盘时会通过 session.startDate 计算得出
            print('🔧 [Migration] initial_start_index 字段添加完成');
          }
          // REQ-054: 新增 conditional_orders.parameters 字段
          // 用于存储网格交易条件单的档位列表和失败信息
          if (from < 8) {
            print('🔧 [Migration] conditional_orders 表增加 parameters 字段');
            await m.database.customStatement(
              'ALTER TABLE conditional_orders ADD COLUMN parameters TEXT',
            );
            print('🔧 [Migration] parameters 字段添加完成');
          }
          print('✅ [Migration] onUpgrade: 完成');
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

    print('📦 [DB] 数据库路径: $dbPath');
    print('📦 [DB] 数据库是否存在: ${file.existsSync()}');
    if (file.existsSync()) {
      print('📦 [DB] 数据库文件大小: ${file.lengthSync()} bytes');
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
      print('❌ NativeDatabase 创建失败，尝试使用内存数据库: $e');
      return NativeDatabase.memory(
        setup: (db) {
          db.execute('PRAGMA journal_mode = WAL');
        },
      );
    }
  });
}
