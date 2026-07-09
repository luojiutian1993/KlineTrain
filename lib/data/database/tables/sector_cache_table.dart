import 'package:drift/drift.dart';

/// 板块热度缓存表
/// 用于存储板块的基础信息和计算快照，支持多周期查询
class SectorCache extends Table {
  /// 主键 ID
  IntColumn get id => integer().autoIncrement()();

  /// 缓存 Key（唯一索引）
  /// 格式：sw1_{行业代码} 或 sw2_{行业代码}
  TextColumn get cacheKey => text().unique()();

  /// 板块代码（申万行业代码）
  TextColumn get sectorCode => text()();

  /// 板块名称（中文，如"白酒"、"半导体"）
  TextColumn get sectorName => text()();

  /// 成分股数量
  IntColumn get stockCount => integer().withDefault(const Constant(0))();

  /// 近1月等权收益率（历史快照，百分比，如 5.23 表示 5.23%）
  RealColumn get return1m => real().nullable()();

  /// 近3月等权收益率
  RealColumn get return3m => real().nullable()();

  /// 近6月等权收益率
  RealColumn get return6m => real().nullable()();

  /// 近1年等权收益率
  RealColumn get return1y => real().nullable()();

  /// Top 成分股 JSON（格式：[{"symbol":"SH600519","name":"贵州茅台","return":3.5},...]）
  TextColumn get topStocks => text().nullable()();

  /// 更新时间（Unix timestamp 秒）
  IntColumn get updatedAt => integer()();

  /// 创建时间（Unix timestamp 秒）
  IntColumn get createdAt => integer().withDefault(
      Constant((DateTime.now().millisecondsSinceEpoch / 1000).round()))();
}
