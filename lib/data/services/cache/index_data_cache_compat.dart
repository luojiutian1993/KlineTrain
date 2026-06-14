/// 指数数据缓存兼容层
///
/// 保持与原 IndexDataCacheManager 相同的接口，内部使用 UnifiedCacheManager。
///
/// 已废弃，请使用 UnifiedCacheManager 直接访问。
///
/// 迁移指南：
/// ```dart
/// // 旧代码
/// final cache = IndexDataCacheManager();
/// final data = await cache.getIndexData(symbol, date, period);
///
/// // 新代码
/// final cache = UnifiedCacheManager();
/// final data = cache.get<IndexModel>(CacheNamespace.indexData, '${symbol}_${period}_${date}');
/// ```
library;

import 'dart:collection';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'unified_cache_manager.dart';

/// @deprecated 请使用 UnifiedCacheManager
class IndexDataCacheCompat {
  static final IndexDataCacheCompat _instance = IndexDataCacheCompat._internal();
  factory IndexDataCacheCompat() => _instance;

  final UnifiedCacheManager _cache = UnifiedCacheManager();
  final Map<String, IndexModel> _dataCache = {};
  final List<String> _loadedDates = [];
  final LRUCache<String, double> _amplitudeCache;

  DateTime? _loadedStartDate;
  DateTime? _loadedEndDate;
  bool _isLoading = false;

  IndexDataCacheCompat._internal() : _amplitudeCache = LRUCache(5000);

  /// 生成缓存键
  @visibleForTesting
  String debugGenerateCacheKey(String symbol, String period, DateTime date) {
    return '${symbol}_${period}_${_formatDate(date)}';
  }

  String _generateCacheKey(String symbol, String period, DateTime date) {
    return debugGenerateCacheKey(symbol, period, date);
  }

  /// 聚合日线数据到目标周期
  @visibleForTesting
  List<IndexModel> aggregateDailyToPeriod(
      List<IndexModel> dailyData, String targetPeriod) {
    if (dailyData.isEmpty) return [];
    if (targetPeriod == 'day') return dailyData;

    final Map<String, List<IndexModel>> buckets = {};
    for (final data in dailyData) {
      final date = DateTime.parse(data.tradeDate);
      final key = _getBucketKey(date, targetPeriod);
      buckets.putIfAbsent(key, () => []).add(data);
    }

    final result = <IndexModel>[];
    for (final entry in buckets.entries) {
      final bucket = entry.value;
      if (bucket.isEmpty) continue;

      bucket.sort((a, b) => a.tradeDate.compareTo(b.tradeDate));

      final first = bucket.first;
      final last = bucket.last;

      result.add(IndexModel(
        symbol: first.symbol,
        period: targetPeriod,
        tradeDate: last.tradeDate,
        open: first.open,
        close: last.close,
        high: bucket.map((d) => d.high).reduce((a, b) => a > b ? a : b),
        low: bucket.map((d) => d.low).reduce((a, b) => a < b ? a : b),
        volume: bucket.map((d) => d.volume).fold(0.0, (a, b) => a + b),
        amount: (bucket
            .map((d) => d.amount ?? 0.0)
            .fold<double>(0.0, (a, b) => a + b)),
        prevClose: null,
        marketCode: first.marketCode,
        indexType: first.indexType,
      ));
    }

    result.sort((a, b) => a.tradeDate.compareTo(b.tradeDate));
    return result;
  }

  String _getBucketKey(DateTime date, String period) {
    switch (period) {
      case 'week':
        final monday = date.subtract(Duration(days: date.weekday - 1));
        final jan1 = DateTime(monday.year, 1, 1);
        final daysSinceJan1 = monday.difference(jan1).inDays;
        final weekNumber = (daysSinceJan1 / 7).floor() + 1;
        return '${monday.year}-W${weekNumber.toString().padLeft(2, '0')}';
      case 'month':
        return '${date.year}-${date.month.toString().padLeft(2, '0')}';
      case 'quarter':
        final quarter = ((date.month - 1) / 3).floor() + 1;
        return '${date.year}-Q$quarter';
      case 'year':
        return '${date.year}';
      default:
        throw ArgumentError('不支持的周期: $period');
    }
  }

  /// 聚合并缓存所有周期
  @visibleForTesting
  void debugAggregateAndCacheAllPeriods(
    String symbol,
    List<IndexModel> dailyData,
    void Function(int loaded, int total)? onProgress,
  ) {
    if (dailyData.isEmpty) {
      onProgress?.call(0, 5);
      return;
    }

    // 1. 日线直存
    for (final data in dailyData) {
      _cacheData(symbol, data);
    }
    onProgress?.call(1, 5);

    // 2-5. 周月季年聚合
    for (final period in ['week', 'month', 'quarter', 'year']) {
      final aggregated = aggregateDailyToPeriod(dailyData, period);
      for (final data in aggregated) {
        _cacheData(symbol, data);
      }
      onProgress?.call(
        ['week', 'month', 'quarter', 'year'].indexOf(period) + 2,
        5,
      );
    }
  }

  /// 按周期获取缓存数据
  List<IndexModel> getCachedDataByPeriod(String symbol, String period) {
    final prefix = '${symbol}_${period}_';
    final result = <IndexModel>[];

    for (final key in _dataCache.keys) {
      if (key.startsWith(prefix)) {
        result.add(_dataCache[key]!);
      }
    }

    result.sort((a, b) => a.tradeDate.compareTo(b.tradeDate));
    return List.unmodifiable(result);
  }

  /// 预加载所有周期
  Future<void> preloadAllPeriods(
    String symbol,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) async {
    if (_isLoading) {
      logService.debug('⚠️ [IndexDataCacheCompat] 预加载正在进行中，跳过');
      return;
    }
    if (startDate.isAfter(endDate)) {
      logService.debug('⚠️ [IndexDataCacheCompat] 无效日期范围');
      return;
    }

    if (!_needsReload(startDate, endDate)) {
      onProgress?.call(5, 5);
      return;
    }

    _isLoading = true;
    try {
      final dailyData =
          await _getIndexDataRangeFromDb(symbol, 'day', startDate, endDate);
      debugAggregateAndCacheAllPeriods(symbol, dailyData, onProgress);

      _loadedStartDate = startDate;
      _loadedEndDate = endDate;
    } catch (e) {
      logService.debug('❌ [IndexDataCacheCompat] 预加载失败: $e');
    } finally {
      _isLoading = false;
    }
  }

  /// 获取指数数据
  Future<IndexModel?> getIndexData(
      String symbol, DateTime date, String period) async {
    final cacheKey = _generateCacheKey(symbol, period, date);

    // 优先从内存缓存获取
    if (_dataCache.containsKey(cacheKey)) {
      return _dataCache[cacheKey];
    }

    // 从统一缓存获取
    final cached = _cache.get<IndexModel>(CacheNamespace.indexData, cacheKey);
    if (cached != null) {
      _dataCache[cacheKey] = cached;
      return cached;
    }

    // 从数据库获取
    final data = await _getIndexDataFromDb(symbol, period, date);
    if (data != null) {
      _cacheData(symbol, data);
    }

    return data;
  }

  /// 预加载指数数据
  Future<void> preloadIndexData(
    String symbol,
    String period,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) async {
    if (_isLoading) return;

    if (_needsReload(startDate, endDate)) {
      _isLoading = true;
      try {
        final dataList =
            await _getIndexDataRangeFromDb(symbol, period, startDate, endDate);

        for (int i = 0; i < dataList.length; i++) {
          _cacheData(symbol, dataList[i]);
          onProgress?.call(i + 1, dataList.length);
        }

        _loadedStartDate = startDate;
        _loadedEndDate = endDate;
      } catch (e) {
        logService.debug('❌ [IndexDataCacheCompat] 预加载失败: $e');
      } finally {
        _isLoading = false;
      }
    }
  }

  bool _needsReload(DateTime newStart, DateTime newEnd) {
    if (_loadedStartDate == null || _loadedEndDate == null) return true;
    if (!newStart.isBefore(_loadedStartDate!) &&
        !newEnd.isAfter(_loadedEndDate!)) {
      return false;
    }
    return true;
  }

  void _cacheData(String symbol, IndexModel data) {
    final cacheKey =
        _generateCacheKey(symbol, data.period, DateTime.parse(data.tradeDate));

    _dataCache[cacheKey] = data;
    if (!_loadedDates.contains(cacheKey)) {
      _loadedDates.add(cacheKey);
    }

    // 同时写入统一缓存
    _cache.set(CacheNamespace.indexData, cacheKey, data);
  }

  /// 计算振幅
  Future<double?> calculateAmplitude(
    String symbol,
    DateTime date, {
    String period = 'day',
    String phase = 'closing',
    String? dataVersion,
  }) async {
    final dateStr = _formatDate(date);
    final cacheKey = dataVersion != null
        ? '$symbol|$period|$dateStr|$phase|$dataVersion'
        : '$symbol|$period|$dateStr|$phase';

    if (_amplitudeCache.containsKey(cacheKey)) {
      final cached = _amplitudeCache.get(cacheKey);
      return cached != null && !cached.isNaN ? cached : null;
    }

    final todayData = await getIndexData(symbol, date, period);
    if (todayData == null) {
      _amplitudeCache.put(cacheKey, double.nan);
      return null;
    }

    double amplitude;

    if (phase == 'opening') {
      final prevDateStr = _getPreviousDate(dateStr);
      IndexModel? prevData;
      if (prevDateStr != null) {
        final prevDate = DateTime.parse(prevDateStr);
        final prevCacheKey = _generateCacheKey(symbol, period, prevDate);
        if (_dataCache.containsKey(prevCacheKey)) {
          prevData = _dataCache[prevCacheKey];
        } else {
          prevData = await _getPreviousIndexData(symbol, period, date);
        }
      }

      if (prevData == null || prevData.close == 0) {
        amplitude = 0.0;
      } else {
        amplitude = (todayData.open - prevData.close) / prevData.close * 100;
      }
    } else {
      if (todayData.open == 0) {
        amplitude = 0.0;
      } else {
        amplitude =
            (todayData.close - todayData.open) / todayData.open * 100;
      }
    }

    _amplitudeCache.put(cacheKey, amplitude);
    return amplitude;
  }

  /// 获取上证指数振幅
  Future<double?> getShanghaiIndexAmplitude(DateTime date,
      {String phase = 'closing', String? dataVersion}) {
    return calculateAmplitude('000001.XSHG', date,
        phase: phase, dataVersion: dataVersion);
  }

  /// 清空缓存
  void clearCache() {
    _dataCache.clear();
    _loadedDates.clear();
    _amplitudeCache.clear();
    _loadedStartDate = null;
    _loadedEndDate = null;
    _cache.clearNamespace(CacheNamespace.indexData);
    logService.debug('[IndexDataCacheCompat] 缓存已清除');
  }

  /// 按 symbol 清理缓存
  void clearCacheBySymbol(String targetSymbol) {
    final prefix = '${targetSymbol}_';
    final keysToRemove =
        _dataCache.keys.where((key) => key.startsWith(prefix)).toList();
    for (final key in keysToRemove) {
      _dataCache.remove(key);
      _loadedDates.remove(key);
    }
    _amplitudeCache.clear();
    _cache.clearByPrefix(CacheNamespace.indexData, prefix);
    logService.debug(
        '[IndexDataCacheCompat] 清理 symbol=$targetSymbol 的缓存');
  }

  /// 清理上证指数缓存
  void clearShanghaiIndexCache() {
    const shPrefix = '000001.XSHG_';
    final keysToRemove =
        _dataCache.keys.where((key) => key.startsWith(shPrefix)).toList();
    for (final key in keysToRemove) {
      _dataCache.remove(key);
      _loadedDates.remove(key);
    }
    _amplitudeCache.clear();
    _loadedStartDate = null;
    _loadedEndDate = null;
    _cache.clearByPrefix(CacheNamespace.indexData, shPrefix);
    logService.debug('[IndexDataCacheCompat] 清理上证指数缓存');
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String? _getPreviousDate(String dateStr) {
    try {
      final date = DateTime.parse('${dateStr}T00:00:00');
      final prevDate = date.subtract(const Duration(days: 1));
      return _formatDate(prevDate);
    } catch (e) {
      return null;
    }
  }

  Future<IndexModel?> _getIndexDataFromDb(
      String symbol, String period, DateTime date) async {
    try {
      final dbService = DatabaseService.instance;
      return await dbService.getIndexData(symbol, period, date);
    } catch (e) {
      logService.debug('❌ [IndexDataCacheCompat] 从数据库获取失败: $e');
      return null;
    }
  }

  Future<List<IndexModel>> _getIndexDataRangeFromDb(
    String symbol,
    String period,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final dbService = DatabaseService.instance;
      return await dbService.getIndexDataRange(symbol, period, startDate, endDate);
    } catch (e) {
      logService.debug('❌ [IndexDataCacheCompat] 从数据库获取范围失败: $e');
      return [];
    }
  }

  Future<IndexModel?> _getPreviousIndexData(
      String symbol, String period, DateTime date) async {
    try {
      final dbService = DatabaseService.instance;
      return await dbService.getPreviousIndexData(symbol, period, date);
    } catch (e) {
      logService.debug('❌ [IndexDataCacheCompat] 获取前一天数据失败: $e');
      return null;
    }
  }

  /// 获取缓存统计
  Map<String, dynamic> getCacheStats() {
    return {
      'dataCacheSize': _dataCache.length,
      'amplitudeCacheSize': _amplitudeCache.length,
      'loadedDates': _loadedDates.length,
      'loadedStartDate': _loadedStartDate?.toString(),
      'loadedEndDate': _loadedEndDate?.toString(),
    };
  }
}

/// LRU缓存
class LRUCache<K, V> {
  final int _maxSize;
  final Map<K, V> _cache = {};
  final LinkedHashMap<K, V> _order = LinkedHashMap();

  LRUCache(this._maxSize);

  V? get(K key) {
    if (!_cache.containsKey(key)) return null;
    _order.remove(key);
    _order[key] = _cache[key]!;
    return _cache[key];
  }

  void put(K key, V value) {
    if (_cache.containsKey(key)) {
      _order.remove(key);
    } else if (_cache.length >= _maxSize) {
      final firstKey = _order.keys.first;
      _cache.remove(firstKey);
      _order.remove(firstKey);
    }
    _cache[key] = value;
    _order[key] = value;
  }

  bool containsKey(K key) => _cache.containsKey(key);

  void clear() {
    _cache.clear();
    _order.clear();
  }

  int get length => _cache.length;
}
