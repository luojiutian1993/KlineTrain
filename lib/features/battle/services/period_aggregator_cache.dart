import '../../../data/models/kline_model.dart';
import '../../../shared/constants/app_constants.dart';
import 'period_aggregator.dart';

/// 多周期K线聚合结果缓存
///
/// 按symbol + timeframe缓存聚合结果，避免重复计算。
/// 日线不缓存（直接从allKlineData透传）。
class PeriodAggregatorCache {
  /// key: symbol, value: 4个新周期（周/月/季/年）的聚合结果
  /// 日线不缓存（直接从allKlineData透传）
  final Map<String, Map<KlineTimeframe, List<KlineModel>>> _cache = {};

  /// 获取或计算聚合结果
  List<KlineModel> getOrCompute(
    String symbol,
    KlineTimeframe tf,
    List<KlineModel> allDailyData,
  ) {
    // 日线直接透传，不缓存
    if (tf == KlineTimeframe.day) return allDailyData;

    final symbolCache = _cache[symbol];
    if (symbolCache != null && symbolCache.containsKey(tf)) {
      return symbolCache[tf]!;
    }

    // 计算聚合结果
    final aggregated = PeriodAggregator.aggregate(allDailyData, tf);

    // 存入缓存
    if (!_cache.containsKey(symbol)) {
      _cache[symbol] = {};
    }
    _cache[symbol]![tf] = aggregated;

    return aggregated;
  }

  /// 检查缓存是否存在
  bool hasCached(String symbol, KlineTimeframe tf) {
    if (tf == KlineTimeframe.day) return true; // 日线总是可透传
    return _cache[symbol]?.containsKey(tf) ?? false;
  }

  /// 换股时清空某股票缓存
  void clear(String symbol) {
    _cache.remove(symbol);
  }

  /// 清空全部缓存（debug用）
  void clearAll() {
    _cache.clear();
  }

  /// 获取缓存统计
  Map<String, int> get cacheStats {
    final stats = <String, int>{};
    for (final entry in _cache.entries) {
      stats[entry.key] = entry.value.length;
    }
    return stats;
  }
}
