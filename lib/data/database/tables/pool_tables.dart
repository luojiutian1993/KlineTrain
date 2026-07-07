import 'package:drift/drift.dart';

/// 18 张候选池表基类定义
///
/// 所有候选池表结构相同，仅表名按选股条件区分。
/// 每张表存储满足对应选股条件的股票及其有效时间段。
///
/// 字段说明：
/// - symbol: 股票代码
/// - market_code: 市场代码
/// - symbol_name: 股票名称（避免关联查询）
/// - valid_start_date: 训练起始日（YYYY-MM-DD）
/// - valid_end_date: 条件失效日（YYYY-MM-DD）
/// - snapshot_open: 训练起始日开盘价
/// - snapshot_close: 训练起始日收盘价
abstract class BasePoolTable extends Table {
  /// 主键
  IntColumn get id => integer().autoIncrement()();

  /// 股票代码
  TextColumn get symbol => text()();

  /// 市场代码
  TextColumn get marketCode => text()();

  /// 股票名称
  TextColumn get symbolName => text()();

  /// 训练起始日（YYYY-MM-DD）
  TextColumn get validStartDate => text()();

  /// 条件失效日（YYYY-MM-DD）
  TextColumn get validEndDate => text()();

  /// 训练起始日开盘价
  RealColumn get snapshotOpen => real()();

  /// 训练起始日收盘价
  RealColumn get snapshotClose => real()();

  /// 创建时间
  TextColumn get createdAt => text().nullable()();

  @override
  List<String> get customConstraints => [
        'UNIQUE(symbol, valid_start_date)',
      ];
}

/// 历史新高候选池
@DataClassName('PoolAllTimeHighData')
class PoolAllTimeHigh extends BasePoolTable {
  @override
  String get tableName => 'pool_all_time_high';
}

/// 历史新低候选池
@DataClassName('PoolAllTimeLowData')
class PoolAllTimeLow extends BasePoolTable {
  @override
  String get tableName => 'pool_all_time_low';
}

/// 一年新高候选池
@DataClassName('PoolYearHighData')
class PoolYearHigh extends BasePoolTable {
  @override
  String get tableName => 'pool_year_high';
}

/// 一年新低候选池
@DataClassName('PoolYearLowData')
class PoolYearLow extends BasePoolTable {
  @override
  String get tableName => 'pool_year_low';
}

/// 200日新高候选池
@DataClassName('PoolDay200HighData')
class PoolDay200High extends BasePoolTable {
  @override
  String get tableName => 'pool_day200_high';
}

/// 200日新低候选池
@DataClassName('PoolDay200LowData')
class PoolDay200Low extends BasePoolTable {
  @override
  String get tableName => 'pool_day200_low';
}

/// 30日涨幅前50%候选池
@DataClassName('PoolReturn30dTopData')
class PoolReturn30dTop extends BasePoolTable {
  @override
  String get tableName => 'pool_return_30d_top';
}

/// 15日涨幅前50%候选池
@DataClassName('PoolReturn15dTopData')
class PoolReturn15dTop extends BasePoolTable {
  @override
  String get tableName => 'pool_return_15d_top';
}

/// 30日跌幅前50%候选池
@DataClassName('PoolLoss30dTopData')
class PoolLoss30dTop extends BasePoolTable {
  @override
  String get tableName => 'pool_loss_30d_top';
}

/// 15日跌幅前50%候选池
@DataClassName('PoolLoss15dTopData')
class PoolLoss15dTop extends BasePoolTable {
  @override
  String get tableName => 'pool_loss_15d_top';
}

/// 涨停候选池
@DataClassName('PoolLimitUpData')
class PoolLimitUp extends BasePoolTable {
  @override
  String get tableName => 'pool_limit_up';
}

/// 跌停候选池
@DataClassName('PoolLimitDownData')
class PoolLimitDown extends BasePoolTable {
  @override
  String get tableName => 'pool_limit_down';
}

/// 连板候选池
@DataClassName('PoolConsecutiveLimitUpData')
class PoolConsecutiveLimitUp extends BasePoolTable {
  @override
  String get tableName => 'pool_consecutive_limit_up';
}

/// 连续跌停候选池
@DataClassName('PoolConsecutiveLimitDownData')
class PoolConsecutiveLimitDown extends BasePoolTable {
  @override
  String get tableName => 'pool_consecutive_limit_down';
}

/// 量价齐升候选池
@DataClassName('PoolVolumePriceUpData')
class PoolVolumePriceUp extends BasePoolTable {
  @override
  String get tableName => 'pool_volume_price_up';
}

/// 上升趋势候选池
@DataClassName('PoolUpTrendData')
class PoolUpTrend extends BasePoolTable {
  @override
  String get tableName => 'pool_up_trend';
}

/// 下降趋势候选池
@DataClassName('PoolDownTrendData')
class PoolDownTrend extends BasePoolTable {
  @override
  String get tableName => 'pool_down_trend';
}

/// 随机选股候选池（候选池为全部活跃股票）
@DataClassName('PoolRandomData')
class PoolRandom extends BasePoolTable {
  @override
  String get tableName => 'pool_random';
}
