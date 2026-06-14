/// 周期聚合缓存兼容层
///
/// 保持与原 PeriodAggregatorCache 相同的接口，内部使用 UnifiedCacheManager。
library;

import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/features/battle/services/period_aggregator.dart';
import 'unified_cache_manager.dart';

/// @deprecated 请使用 UnifiedCacheManager
class PeriodAggregatorCacheCompat {
  final UnifiedCacheManager _cache = UnifiedCacheManager();

  /// 获取或计算聚合结果
  List<KlineModel> getOrCompute(
    String symbol,
    KlineTimeframe tf,
    List<KlineModel> allDailyData,
  ) {
    // 日线直接透传，不缓存
    if (tf == KlineTimeframe.day) return allDailyData;

    final cacheKey = '${symbol}_${tf.name}';

    // 尝试从统一缓存获取
    final cached = _cache.get<List<KlineModel>>(
        CacheNamespace.periodKline, cacheKey);
    if (cached != null) {
      return cached;
    }

    // 计算聚合结果
    final aggregated = PeriodAggregator.aggregate(allDailyData, tf);

    // 存入缓存
    _cache.set<List<KlineModel>>(
        CacheNamespace.periodKline, cacheKey, aggregated);

    return aggregated;
  }

  /// 检查缓存是否存在
  bool hasCached(String symbol, KlineTimeframe tf) {
    if (tf == KlineTimeframe.day) return true; // 日线总是可透传
    final cacheKey = '${symbol}_${tf.name}';
    return _cache.get<List<KlineModel>>(
            CacheNamespace.periodKline, cacheKey) !=
        null;
  }

  /// 换股时清空某股票缓存
  void clear(String symbol) {
    _cache.clearByPrefix(CacheNamespace.periodKline, '$symbol');
  }

  /// 清空全部缓存
  void clearAll() {
    _cache.clearNamespace(CacheNamespace.periodKline);
  }

  /// 获取缓存统计
  Map<String, int> get cacheStats {
    final stats = _cache.getRegionsInfo();
    final periodInfo = stats[CacheNamespace.periodKline];
    return {
      'size': periodInfo?['size'] ?? 0,
    };
  }
}
