// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:collection';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

final indicatorCacheServiceProvider =
    Provider<IndicatorCacheService>((ref) => IndicatorCacheService());

class IndicatorCache {
  final String cacheKey;
  final int dataLength;
  final DateTime startDate;
  final DateTime endDate;
  final List<KlineModel> klineData;
  final Map<String, dynamic> indicators;
  final DateTime createdAt;
  DateTime lastAccessedAt;

  IndicatorCache({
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

class IndicatorCacheService {
  static const int maxCacheSize = 200; // B4 修复：从 50 提升到 200，容纳多次换股
  final Map<String, IndicatorCache> _cache = LinkedHashMap();

  /// B4 修复：增强的 cache key，包含 symbol + marketCode + dataHash
  /// 避免同一 symbol 不同 marketCode 或不同日期范围碰撞
  String generateCacheKey(String symbol, String marketCode, String dataHash) {
    return '${symbol}_${marketCode}_$dataHash';
  }

  /// B4 修复：从 K 线数据生成数据版本 hash
  /// 用于判断两次加载的数据是否相同（相同则复用缓存）
  String generateDataHash(List<KlineModel> data) {
    if (data.isEmpty) return 'empty';
    // 使用首尾日期和数据长度作为 hash，快速判断数据版本
    return '${data.first.dateTime.millisecondsSinceEpoch}_${data.last.dateTime.millisecondsSinceEpoch}_${data.length}';
  }

  void put(IndicatorCache cache) {
    _cache.remove(cache.cacheKey);
    _cache[cache.cacheKey] = cache;
    _evictIfNeeded();
  }

  IndicatorCache? get(String cacheKey) {
    final cached = _cache[cacheKey];
    if (cached != null) {
      cached.touch();
      _cache.remove(cacheKey);
      _cache[cacheKey] = cached;
    }
    return cached;
  }

  /// B4 修复：查找匹配的缓存（支持 symbol + marketCode + dataHash）
  IndicatorCache? findMatch(String symbol, String marketCode, String dataHash) {
    final key = generateCacheKey(symbol, marketCode, dataHash);
    return get(key);
  }

  /// B4 修复：统一 get-or-compute 接口
  /// 先查缓存，命中则直接返回；未命中则调用 computeFn 计算并缓存
  Future<IndicatorCache> getOrCompute({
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
          '🔵 [IndicatorCacheService] 缓存命中: $cacheKey (数据长度: ${existing.dataLength})');
      return existing;
    }

    logService.debug('🔵 [IndicatorCacheService] 缓存未命中，计算中: $cacheKey');
    final startTime = DateTime.now();
    final indicators = computeFn(data);
    final elapsed = DateTime.now().difference(startTime).inMilliseconds;

    final cache = IndicatorCache(
      cacheKey: cacheKey,
      dataLength: data.length,
      startDate: data.first.dateTime,
      endDate: data.last.dateTime,
      klineData: data,
      indicators: indicators,
      createdAt: DateTime.now(),
    );
    put(cache);
    logService.debug(
        '🔵 [IndicatorCacheService] 计算完成并缓存: $cacheKey (耗时: ${elapsed}ms)');
    return cache;
  }

  void clearBySymbol(String symbol) {
    _cache.removeWhere((key, _) => key.startsWith('$symbol'));
  }

  void clearAll() {
    _cache.clear();
  }

  Map<String, dynamic> getStats() {
    return {
      'currentSize': _cache.length,
      'maxSize': maxCacheSize,
      'symbols': _cache.keys.map((k) => k.split('_').first).toSet().toList(),
    };
  }

  void _evictIfNeeded() {
    while (_cache.length > maxCacheSize) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
    }
  }
}
