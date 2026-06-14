/// 指标缓存兼容层
///
/// 保持与原 IndicatorCacheService 相同的接口，内部使用 UnifiedCacheManager。
library;

import 'dart:collection';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'unified_cache_manager.dart';

/// 指标缓存条目
class IndicatorCacheEntry {
  final String cacheKey;
  final int dataLength;
  final DateTime startDate;
  final DateTime endDate;
  final List<KlineModel> klineData;
  final Map<String, dynamic> indicators;
  final DateTime createdAt;
  DateTime lastAccessedAt;

  IndicatorCacheEntry({
    required this.cacheKey,
    required this.dataLength,
    required this.startDate,
    required this.endDate,
    required this.klineData,
    required this.indicators,
    required this.createdAt,
  }) : lastAccessedAt = createdAt;

  void touch() {
    lastAccessedAt = DateTime.now();
  }
}

/// @deprecated 请使用 UnifiedCacheManager
final indicatorCacheServiceCompatProvider =
    Provider<IndicatorCacheCompat>((ref) => IndicatorCacheCompat());

/// @deprecated 请使用 UnifiedCacheManager
class IndicatorCacheCompat {
  static const int maxCacheSize = 200;
  final UnifiedCacheManager _cache = UnifiedCacheManager();
  final Map<String, IndicatorCacheEntry> _memoryCache = LinkedHashMap();

  /// 生成缓存键
  String generateCacheKey(String symbol, String marketCode, String dataHash) {
    return '${symbol}_${marketCode}_$dataHash';
  }

  /// 生成数据Hash
  String generateDataHash(List<KlineModel> data) {
    if (data.isEmpty) return 'empty';
    return '${data.first.dateTime.millisecondsSinceEpoch}_'
        '${data.last.dateTime.millisecondsSinceEpoch}_${data.length}';
  }

  /// 放入缓存
  void put(IndicatorCacheEntry entry) {
    _memoryCache.remove(entry.cacheKey);
    _memoryCache[entry.cacheKey] = entry;
    _evictIfNeeded();

    // 同时写入统一缓存
    _cache.set(CacheNamespace.indicator, entry.cacheKey, entry);
  }

  /// 获取缓存
  IndicatorCacheEntry? get(String cacheKey) {
    final cached = _memoryCache[cacheKey];
    if (cached != null) {
      cached.touch();
      _memoryCache.remove(cacheKey);
      _memoryCache[cacheKey] = cached;
      return cached;
    }

    // 从统一缓存获取
    final unifiedCached = _cache.get<IndicatorCacheEntry>(
        CacheNamespace.indicator, cacheKey);
    if (unifiedCached != null) {
      _memoryCache[cacheKey] = unifiedCached;
      return unifiedCached;
    }

    return null;
  }

  /// 查找匹配的缓存
  IndicatorCacheEntry? findMatch(
      String symbol, String marketCode, String dataHash) {
    final key = generateCacheKey(symbol, marketCode, dataHash);
    return get(key);
  }

  /// 获取或计算
  Future<IndicatorCacheEntry> getOrCompute({
    required String symbol,
    required String marketCode,
    required List<KlineModel> data,
    required Map<String, dynamic> Function(List<KlineModel>) computeFn,
  }) async {
    final dataHash = generateDataHash(data);
    final cacheKey = generateCacheKey(symbol, marketCode, dataHash);

    final existing = get(cacheKey);
    if (existing != null) {
      logService.debug(
          '🔵 [IndicatorCacheCompat] 缓存命中: $cacheKey');
      return existing;
    }

    logService.debug('🔵 [IndicatorCacheCompat] 缓存未命中，计算中: $cacheKey');
    final startTime = DateTime.now();
    final indicators = computeFn(data);
    final elapsed = DateTime.now().difference(startTime).inMilliseconds;

    final entry = IndicatorCacheEntry(
      cacheKey: cacheKey,
      dataLength: data.length,
      startDate: data.first.dateTime,
      endDate: data.last.dateTime,
      klineData: data,
      indicators: indicators,
      createdAt: DateTime.now(),
    );
    put(entry);
    logService.debug('🔵 [IndicatorCacheCompat] 计算完成并缓存: $cacheKey (${elapsed}ms)');
    return entry;
  }

  /// 按 symbol 清理
  void clearBySymbol(String symbol) {
    _memoryCache.removeWhere((key, _) => key.startsWith('$symbol'));
    _cache.clearByPrefix(CacheNamespace.indicator, '$symbol');
  }

  /// 清空所有
  void clearAll() {
    _memoryCache.clear();
    _cache.clearNamespace(CacheNamespace.indicator);
  }

  /// 获取统计
  Map<String, dynamic> getStats() {
    return {
      'currentSize': _memoryCache.length,
      'maxSize': maxCacheSize,
      'symbols':
          _memoryCache.keys.map((k) => k.split('_').first).toSet().toList(),
      ..._cache.getStats(CacheNamespace.indicator).toJson(),
    };
  }

  void _evictIfNeeded() {
    while (_memoryCache.length > maxCacheSize) {
      final oldestKey = _memoryCache.keys.first;
      _memoryCache.remove(oldestKey);
    }
  }
}
