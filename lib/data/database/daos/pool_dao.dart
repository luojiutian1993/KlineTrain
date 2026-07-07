import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import '../app_database.dart';
import '../../../core/enums/stock_filter_condition.dart';

/// 候选池记录数据类
/// 统一表示任意候选池表的一条记录
class PoolRecord {
  final int id;
  final String symbol;
  final String marketCode;
  final String symbolName;
  final DateTime validStartDate;
  final DateTime validEndDate;
  final double snapshotOpen;
  final double snapshotClose;
  final DateTime? createdAt;

  PoolRecord({
    required this.id,
    required this.symbol,
    required this.marketCode,
    required this.symbolName,
    required this.validStartDate,
    required this.validEndDate,
    required this.snapshotOpen,
    required this.snapshotClose,
    this.createdAt,
  });

  @override
  String toString() =>
      'PoolRecord(symbol=$symbol, validStartDate=$validStartDate)';
}

/// PoolDao - 候选池统一 CRUD DAO
///
/// 提供对 18 张候选池表的统一操作接口。
/// 通过 switch-case 映射 StockFilterCondition 到对应表。
class PoolDao {
  final AppDatabase _db;
  final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  PoolDao(this._db);

  /// 获取指定条件的表名
  String _getTableName(StockFilterCondition condition) {
    switch (condition) {
      case StockFilterCondition.allTimeHigh:
        return 'pool_all_time_high';
      case StockFilterCondition.allTimeLow:
        return 'pool_all_time_low';
      case StockFilterCondition.yearHigh:
        return 'pool_year_high';
      case StockFilterCondition.yearLow:
        return 'pool_year_low';
      case StockFilterCondition.day200High:
        return 'pool_day200_high';
      case StockFilterCondition.day200Low:
        return 'pool_day200_low';
      case StockFilterCondition.return30dTop:
        return 'pool_return_30d_top';
      case StockFilterCondition.return15dTop:
        return 'pool_return_15d_top';
      case StockFilterCondition.loss30dTop:
        return 'pool_loss_30d_top';
      case StockFilterCondition.loss15dTop:
        return 'pool_loss_15d_top';
      case StockFilterCondition.limitUp:
        return 'pool_limit_up';
      case StockFilterCondition.limitDown:
        return 'pool_limit_down';
      case StockFilterCondition.consecutiveLimitUp:
        return 'pool_consecutive_limit_up';
      case StockFilterCondition.consecutiveLimitDown:
        return 'pool_consecutive_limit_down';
      case StockFilterCondition.volumePriceUp:
        return 'pool_volume_price_up';
      case StockFilterCondition.upTrend:
        return 'pool_up_trend';
      case StockFilterCondition.downTrend:
        return 'pool_down_trend';
      case StockFilterCondition.random:
        return 'pool_random';
    }
  }

  /// T-07: UPSERT 写入候选池记录
  Future<int> upsert(StockFilterCondition condition, PoolRecord record) async {
    final tableName = _getTableName(condition);
    final startDateStr = _dateFormat.format(record.validStartDate);
    final endDateStr = _dateFormat.format(record.validEndDate);
    final createdAtStr = _dateFormat.format(DateTime.now());

    final sql = '''
      INSERT OR REPLACE INTO $tableName
        (symbol, market_code, symbol_name, valid_start_date, valid_end_date, snapshot_open, snapshot_close, created_at)
      VALUES
        ('${record.symbol}', '${record.marketCode}', '${record.symbolName}',
         '$startDateStr', '$endDateStr',
         ${record.snapshotOpen}, ${record.snapshotClose},
         '$createdAtStr');
    ''';

    await _db.customStatement(sql);

    // 返回插入的 id
    final result = await _db
        .customSelect(
          'SELECT last_insert_rowid() as id',
        )
        .getSingle();

    return result.data['id'] as int;
  }

  /// T-07: 批量 UPSERT（简单循环版本）
  Future<void> upsertBatch(
    StockFilterCondition condition,
    List<PoolRecord> records,
  ) async {
    for (final record in records) {
      await upsert(condition, record);
    }
  }

  /// T-07: 优化的批量 UPSERT
  /// 使用 SQLite 的多行 INSERT 语法，大幅提升写入性能
  Future<void> upsertBatchOptimized(
    StockFilterCondition condition,
    List<PoolRecord> records,
  ) async {
    if (records.isEmpty) return;

    final tableName = _getTableName(condition);
    final createdAtStr = _dateFormat.format(DateTime.now());

    // 构建多行 INSERT 语句
    final values = records.map((record) {
      final startDateStr = _dateFormat.format(record.validStartDate);
      final endDateStr = _dateFormat.format(record.validEndDate);
      return "('${record.symbol}', '${record.marketCode}', '${record.symbolName}', '$startDateStr', '$endDateStr', ${record.snapshotOpen}, ${record.snapshotClose}, '$createdAtStr')";
    }).join(',');

    final sql = '''
      INSERT OR REPLACE INTO $tableName
        (symbol, market_code, symbol_name, valid_start_date, valid_end_date, snapshot_open, snapshot_close, created_at)
      VALUES
        $values;
    ''';

    await _db.customStatement(sql);
  }

  /// T-07: 按条件查询所有记录
  Future<List<PoolRecord>> queryByCondition(
    StockFilterCondition condition, {
    int? limit,
  }) async {
    final tableName = _getTableName(condition);
    final limitClause = limit != null ? 'LIMIT $limit' : '';

    final results = await _db.customSelect(
      '''
        SELECT * FROM $tableName
        ORDER BY valid_start_date DESC
        $limitClause
      ''',
    ).get();

    return results.map((row) => _mapRowToPoolRecord(row)).toList();
  }

  /// T-07: 按条件和日期范围查询
  Future<List<PoolRecord>> queryByConditionAndDate(
    StockFilterCondition condition,
    DateTime startDate,
    DateTime endDate, {
    int? limit,
  }) async {
    final tableName = _getTableName(condition);
    final startDateStr = _dateFormat.format(startDate);
    final endDateStr = _dateFormat.format(endDate);
    final limitClause = limit != null ? 'LIMIT $limit' : '';

    final results = await _db.customSelect(
      '''
        SELECT * FROM $tableName
        WHERE valid_start_date >= '$startDateStr' AND valid_start_date <= '$endDateStr'
        ORDER BY valid_start_date DESC
        $limitClause
      ''',
    ).get();

    return results.map((row) => _mapRowToPoolRecord(row)).toList();
  }

  /// T-07: 按日期范围删除记录（增量预计算用）
  Future<int> deleteByDateRange(
    StockFilterCondition condition,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final tableName = _getTableName(condition);
    final startDateStr = _dateFormat.format(startDate);
    final endDateStr = _dateFormat.format(endDate);

    await _db.customStatement('''
      DELETE FROM $tableName
      WHERE valid_start_date >= '$startDateStr' AND valid_start_date <= '$endDateStr'
    ''');

    // 返回删除的行数
    final result = await _db
        .customSelect(
          'SELECT changes() as count',
        )
        .getSingle();
    return result.data['count'] as int;
  }

  /// T-07: 统计指定条件的记录数
  Future<int> countByCondition(StockFilterCondition condition) async {
    final tableName = _getTableName(condition);

    final result = await _db
        .customSelect(
          'SELECT COUNT(*) as count FROM $tableName',
        )
        .getSingle();

    return result.data['count'] as int;
  }

  /// T-07: 清空指定条件的所有记录（重建用）
  Future<int> truncateByCondition(StockFilterCondition condition) async {
    // 先统计
    final count = await countByCondition(condition);

    // 再清空
    final tableName = _getTableName(condition);
    await _db.customStatement('DELETE FROM $tableName');

    return count;
  }

  /// T-07: 从随机候选池随机抽取 N 条记录
  Future<List<PoolRecord>> getRandomRecords({
    required int count,
    Set<String>? excludeSymbols,
  }) async {
    final excludeClause = excludeSymbols != null && excludeSymbols.isNotEmpty
        ? "WHERE symbol NOT IN (${excludeSymbols.map((s) => "'$s'").join(',')})"
        : '';

    final results = await _db.customSelect(
      '''
        SELECT * FROM pool_random
        $excludeClause
        ORDER BY RANDOM()
        LIMIT $count
      ''',
    ).get();

    return results.map((row) => _mapRowToPoolRecord(row)).toList();
  }

  /// T-07: 获取所有条件的统计信息
  Future<Map<StockFilterCondition, int>> getPoolStats() async {
    final stats = <StockFilterCondition, int>{};

    for (final condition in StockFilterCondition.values) {
      if (condition == StockFilterCondition.random) continue;
      stats[condition] = await countByCondition(condition);
    }

    return stats;
  }

  PoolRecord _mapRowToPoolRecord(QueryRow row) {
    final data = row.data;
    return PoolRecord(
      id: data['id'] as int,
      symbol: data['symbol'] as String,
      marketCode: data['market_code'] as String,
      symbolName: data['symbol_name'] as String,
      validStartDate: DateTime.parse(data['valid_start_date'] as String),
      validEndDate: DateTime.parse(data['valid_end_date'] as String),
      snapshotOpen: (data['snapshot_open'] as num).toDouble(),
      snapshotClose: (data['snapshot_close'] as num).toDouble(),
      createdAt: data['created_at'] != null
          ? DateTime.tryParse(data['created_at'] as String)
          : null,
    );
  }
}
