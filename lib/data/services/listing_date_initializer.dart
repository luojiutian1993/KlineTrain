import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

/// ListingDateInitializer - 推断 symbols.listing_date 字段
///
/// 从 K 线数据的最早交易日推断每只股票的上市日期。
/// 用于算法边界条件校验（上市不足 30/55 天过滤）。
class ListingDateInitializer {
  final AppDatabase _database;

  ListingDateInitializer(this._database);

  /// 初始化所有股票的 listing_date
  /// 从 K 线数据的最早交易日推断
  ///
  /// 只更新 listing_date 为 NULL 的记录，已有的 listing_date 不会被覆盖。
  /// 幂等：可重复调用，不会产生副作用。
  Future<int> initializeListingDates() async {
    logService.info('🔄 [listing_date] 开始初始化...');

    // 从 K 线数据的最早交易日推断 listing_date
    final result = await _database.customUpdate('''
      UPDATE symbols
      SET listing_date = (
        SELECT MIN(trade_date) FROM kline_data k
        WHERE k.symbol = symbols.symbol AND k.period = 'day'
      )
      WHERE listing_date IS NULL;
    ''');

    // 统计更新结果
    final totalSymbols = await _database
        .customSelect(
          'SELECT COUNT(*) as count FROM symbols',
        )
        .getSingle();
    final filledSymbols = await _database
        .customSelect(
          'SELECT COUNT(*) as count FROM symbols WHERE listing_date IS NOT NULL',
        )
        .getSingle();

    final totalCount = totalSymbols.data['count'] as int;
    final filledCount = filledSymbols.data['count'] as int;
    final fillRate = totalCount > 0
        ? (filledCount / totalCount * 100).toStringAsFixed(1)
        : '0.0';

    logService.info(
      '✅ [listing_date] 初始化完成: $filledCount / $totalCount ($fillRate%)',
    );

    return result;
  }

  /// 获取指定股票的 listing_date
  /// 如果未推断过，返回 null
  Future<String?> getListingDate(String symbol) async {
    final result = await _database
        .customSelect(
          "SELECT listing_date FROM symbols WHERE symbol = '$symbol'",
        )
        .getSingleOrNull();

    if (result == null) return null;
    return result.data['listing_date'] as String?;
  }

  /// 统计 listing_date 填充率
  Future<double> getFillRate() async {
    final totalResult = await _database
        .customSelect(
          'SELECT COUNT(*) as count FROM symbols',
        )
        .getSingle();
    final filledResult = await _database
        .customSelect(
          'SELECT COUNT(*) as count FROM symbols WHERE listing_date IS NOT NULL',
        )
        .getSingle();

    final total = totalResult.data['count'] as int;
    final filled = filledResult.data['count'] as int;

    if (total == 0) return 0.0;
    return filled / total;
  }
}
