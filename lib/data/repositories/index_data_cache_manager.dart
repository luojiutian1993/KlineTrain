// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:collection';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kline_trainer/shared/utils/log_service.dart';
import '../models/index_model.dart';
import '../database/database_service.dart';

class IndexDataCacheManager {
  final Map<String, IndexModel> _dataCache = {};
  final List<String> _loadedDates = [];
  final LRUCache<String, double> _amplitudeCache;

  DateTime? _loadedStartDate;
  DateTime? _loadedEndDate;
  bool _isLoading = false;

  IndexDataCacheManager({int cacheSize = 5000})
      : _amplitudeCache = LRUCache(cacheSize);

  /// 生成缓存键：包含 symbol + period + date，避免不同周期/股票数据混淆
  /// Task-01 改造：加入 period 参数支持多周期共存
  @visibleForTesting
  String debugGenerateCacheKey(String symbol, String period, DateTime date) {
    return '${symbol}_${period}_${_formatDate(date)}';
  }

  String _generateCacheKey(String symbol, String period, DateTime date) {
    return debugGenerateCacheKey(symbol, period, date);
  }

  /// Task-02 实现：周/月/季/年线聚合核心算法
  /// 将日线数据按目标周期分桶聚合：
  ///   open=桶内第一天open, close=桶内最后一天close
  ///   high=桶内max(high), low=桶内min(low)
  ///   volume=桶内sum, tradeDate=桶内最后一天
  /// 桶键：week='yyyy-Www' | month='yyyy-MM' | quarter='yyyy-Qq' | year='yyyy'
  /// 输入需已按 tradeDate 升序（或未排序，内部会排序）
  @visibleForTesting
  List<IndexModel> aggregateDailyToPeriod(
      List<IndexModel> dailyData, String targetPeriod) {
    if (dailyData.isEmpty) return [];
    if (targetPeriod == 'day') return dailyData;

    // 桶分组
    final Map<String, List<IndexModel>> buckets = {};
    for (final data in dailyData) {
      final date = DateTime.parse(data.tradeDate);
      final key = _getBucketKey(date, targetPeriod);
      buckets.putIfAbsent(key, () => []).add(data);
    }

    // 桶内 OHLC 聚合
    final result = <IndexModel>[];
    for (final entry in buckets.entries) {
      final bucket = entry.value;
      if (bucket.isEmpty) continue;

      // 桶内按 tradeDate 升序（防输入未排序）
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

    // 整体按 tradeDate 升序
    result.sort((a, b) => a.tradeDate.compareTo(b.tradeDate));
    return result;
  }

  /// Task-02 辅助：生成桶键
  /// week='yyyy-Www' | month='yyyy-MM' | quarter='yyyy-Qq' | year='yyyy'
  /// 周算法：以周一为周的开始，按周一所在年份+年内周数生成桶键
  String _getBucketKey(DateTime date, String period) {
    switch (period) {
      case 'week':
        // 以周一为周的开始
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
        throw ArgumentError('不支持的周期: $period，仅支持 week/month/quarter/year');
    }
  }

  /// Task-03 实现：五周期预加载（接受外部日线数据，绕过 DB，专为测试与轻量调用设计）
  /// 流程：日线直存 → 内存聚合周/月/季/年 → 全部写入 _dataCache
  /// 进度回调：5 周期各触发 1 次 onProgress(loaded, 5)
  /// 边界：空数据时直接 return，不抛错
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

    // 2. 周线聚合
    final weekly = aggregateDailyToPeriod(dailyData, 'week');
    for (final data in weekly) {
      _cacheData(symbol, data);
    }
    onProgress?.call(2, 5);

    // 3. 月线聚合
    final monthly = aggregateDailyToPeriod(dailyData, 'month');
    for (final data in monthly) {
      _cacheData(symbol, data);
    }
    onProgress?.call(3, 5);

    // 4. 季线聚合
    final quarterly = aggregateDailyToPeriod(dailyData, 'quarter');
    for (final data in quarterly) {
      _cacheData(symbol, data);
    }
    onProgress?.call(4, 5);

    // 5. 年线聚合
    final yearly = aggregateDailyToPeriod(dailyData, 'year');
    for (final data in yearly) {
      _cacheData(symbol, data);
    }
    onProgress?.call(5, 5);
  }

  /// Task-04 实现：按周期从缓存中获取数据（同步、只读）
  /// 缓存未命中返回空列表（不抛错）
  /// 返回 List.unmodifiable 包装的列表，调用方不可修改
  @visibleForTesting
  List<IndexModel> debugGetCachedDataByPeriod(String symbol, String period) {
    return getCachedDataByPeriod(symbol, period);
  }

  /// Task-04 实现：按周期从缓存中获取数据（同步、只读）
  /// 缓存未命中返回空列表（不抛错）
  /// 返回 List.unmodifiable 包装的列表，调用方不可修改
  List<IndexModel> getCachedDataByPeriod(String symbol, String period) {
    final prefix = '${symbol}_${period}_';
    final result = <IndexModel>[];
    for (final entry in _dataCache.entries) {
      if (entry.key.startsWith(prefix)) {
        result.add(entry.value);
      }
    }
    // 按 tradeDate 升序
    result.sort((a, b) => a.tradeDate.compareTo(b.tradeDate));
    return List.unmodifiable(result);
  }

  /// Task-03 实现：异步预加载五周期（生产路径，含 DB 查询 + 内存聚合 + 进度回调）
  /// 流程：DB 查询日线 → 5 周期聚合 + 缓存 → 进度回调
  /// 异常降级：DB 查询失败时记录日志、提前返回，不抛错
  Future<void> preloadAllPeriods(
    String symbol,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) async {
    if (_isLoading) {
      logService
          .debug('⚠️ [IndexDataCacheManager.preloadAllPeriods] 预加载正在进行中，跳过');
      return;
    }
    if (startDate.isAfter(endDate)) {
      logService.debug(
          '⚠️ [IndexDataCacheManager.preloadAllPeriods] 无效日期范围: $startDate > $endDate，跳过');
      return;
    }

    // B5-v3 修复：智能判断是否需要重新加载
    if (!_needsReload(startDate, endDate)) {
      logService
          .debug('✅ [IndexDataCacheManager.preloadAllPeriods] 日期范围已在缓存中，跳过加载');
      onProgress?.call(5, 5);
      return;
    }

    _isLoading = true;
    try {
      logService.debug(
          '📊 [IndexDataCacheManager.preloadAllPeriods] ★★★ 开始预加载五周期: $startDate ~ $endDate, 当前cacheSize=${_dataCache.length}');
      final dailyData =
          await _getIndexDataRangeFromDb(symbol, 'day', startDate, endDate);
      debugAggregateAndCacheAllPeriods(symbol, dailyData, onProgress);

      _loadedStartDate = startDate;
      _loadedEndDate = endDate;
      logService.debug('✅ [IndexDataCacheManager.preloadAllPeriods] 五周期预加载完成');
    } catch (e) {
      logService.debug('❌ [IndexDataCacheManager.preloadAllPeriods] 预加载失败: $e');
    } finally {
      _isLoading = false;
    }
  }

  Future<IndexModel?> getIndexData(
      String symbol, DateTime date, String period) async {
    final cacheKey = _generateCacheKey(symbol, period, date);
    final hasCache = _dataCache.containsKey(cacheKey);

    // [临时禁用] 高频调用方法，每次获取指数数据都会输出日志，严重干扰调试
    // logService.debug('🔍 [getIndexData] symbol=$symbol, date=$date, period=$period, cacheKey=$cacheKey, hasCache=$hasCache, cacheSize=${_dataCache.length}');

    if (hasCache) {
      final data = _dataCache[cacheKey];
      // logService.debug('🔍 [getIndexData] ★★★ 缓存命中: open=${data?.open}, close=${data?.close}');
      return data;
    }

    // logService.debug('🔍 [getIndexData] 缓存未命中，查询数据库');
    final data = await _getIndexDataFromDb(symbol, period, date);
    // logService.debug('🔍 [getIndexData] 数据库返回: $data');
    if (data != null) {
      _cacheData(symbol, data);
    }

    return data;
  }

  Future<void> preloadIndexData(
    String symbol,
    String period,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) async {
    if (_isLoading) {
      logService.debug('⚠️ [IndexDataCacheManager] 预加载正在进行中，跳过');
      return;
    }

    if (_needsReload(startDate, endDate)) {
      logService
          .debug('📊 [IndexDataCacheManager] 开始预加载指数数据: $startDate ~ $endDate');

      _isLoading = true;

      try {
        final dataList =
            await _getIndexDataRangeFromDb(symbol, period, startDate, endDate);

        for (int i = 0; i < dataList.length; i++) {
          _cacheData(symbol, dataList[i]);

          if (onProgress != null) {
            onProgress(i + 1, dataList.length);
          }
        }

        _loadedStartDate = startDate;
        _loadedEndDate = endDate;

        logService.debug(
            '✅ [IndexDataCacheManager] 指数数据预加载完成，共 ${dataList.length} 条');
        logService.debug('📈 [IndexDataCacheManager] 缓存统计: ${getCacheStats()}');
      } catch (e) {
        logService.debug('❌ [IndexDataCacheManager] 预加载失败: $e');
      } finally {
        _isLoading = false;
      }
    } else {
      logService.debug('✅ [IndexDataCacheManager] 指数数据已在缓存范围内，跳过预加载');
    }
  }

  /// B5-v2+B2-v2 修复：智能判断是否需要重新加载
  /// - 首次加载：必须加载
  /// - 新日期范围被旧范围完全包含：不需要重载（复用已有数据）
  /// - 新日期范围超出旧范围：需要重载
  bool _needsReload(DateTime newStart, DateTime newEnd) {
    if (_loadedStartDate == null || _loadedEndDate == null) {
      return true; // 首次加载
    }
    // 新范围被旧范围完全包含 → 不重载（避免 B2-v2 每次换股全量加载的卡顿）
    if (!newStart.isBefore(_loadedStartDate!) &&
        !newEnd.isAfter(_loadedEndDate!)) {
      return false;
    }
    // 新范围超出旧范围 → 需要重载（扩展加载范围）
    return true;
  }

  void _cacheData(String symbol, IndexModel data) {
    final cacheKey =
        _generateCacheKey(symbol, data.period, DateTime.parse(data.tradeDate));
    // 无条件覆盖缓存（换股时需要更新数据）
    _dataCache[cacheKey] = data;
    if (!_loadedDates.contains(cacheKey)) {
      _loadedDates.add(cacheKey);
    }
  }

  Future<double?> calculateAmplitude(
    String symbol,
    DateTime date, {
    String period = 'day',
    String phase = 'closing',
    String? dataVersion, // B5 修复：可选的数据版本标识，防止旧缓存被复用
  }) async {
    final dateStr = _formatDate(date);
    // B5 修复：在 cache key 中加入 dataVersion，防止旧数据被复用
    final cacheKey = dataVersion != null
        ? '$symbol|$period|$dateStr|$phase|$dataVersion'
        : '$symbol|$period|$dateStr|$phase';

    // [临时禁用] 点击"下一步"时产生大量日志，干扰调试
    // logService.debug('🔍 [calculateAmplitude] symbol=$symbol, date=$dateStr, phase=$phase, dataVersion=$dataVersion, cacheKey=$cacheKey');

    if (_amplitudeCache.containsKey(cacheKey)) {
      final cached = _amplitudeCache.get(cacheKey);
      // logService.debug('🔍 [calculateAmplitude] ★★★ 缓存命中: $cached%');
      return cached != null && !cached.isNaN ? cached : null;
    }

    // logService.debug('🔍 [calculateAmplitude] 缓存未命中，开始计算');
    // logService.debug('🔍 [calculateAmplitude] _dataCache 大小: ${_dataCache.length}');

    final todayData = await getIndexData(symbol, date, period);
    // logService.debug('🔍 [calculateAmplitude] todayData=$todayData');
    if (todayData == null) {
      _amplitudeCache.put(cacheKey, double.nan);
      // logService.debug('🔍 [calculateAmplitude] todayData为null，返回null');
      return null;
    }

    double amplitude;

    if (phase == 'opening') {
      IndexModel? prevData;
      final prevDateStr = _getPreviousDate(dateStr);
      if (prevDateStr != null) {
        final prevDate = DateTime.parse(prevDateStr);
        final prevCacheKey = _generateCacheKey(symbol, period, prevDate);
        // logService.debug('🔍 [calculateAmplitude] 查找前一天缓存: $prevCacheKey, 缓存包含=${_dataCache.containsKey(prevCacheKey)}');
        if (_dataCache.containsKey(prevCacheKey)) {
          prevData = _dataCache[prevCacheKey];
        }
      }
      if (prevData == null) {
        // logService.debug('🔍 [calculateAmplitude] 前一天缓存未找到，查询数据库');
        prevData = await _getPreviousIndexData(symbol, period, date);
      }

      // logService.debug('🔍 [calculateAmplitude] prevData=$prevData');
      if (prevData == null || prevData.close == 0) {
        amplitude = 0.0;
        // logService.debug('🔍 [calculateAmplitude] prevData无效，返回0.0');
      } else {
        amplitude = (todayData.open - prevData.close) / prevData.close * 100;
        // logService.debug('🔍 [calculateAmplitude] 计算opening振幅: ($todayData.open - $prevData.close) / $prevData.close * 100 = $amplitude%');
      }
    } else {
      // logService.debug('🔍 [calculateAmplitude] closing模式: open=${todayData.open}, close=${todayData.close}');
      if (todayData.open == 0) {
        amplitude = 0.0;
      } else {
        amplitude = (todayData.close - todayData.open) / todayData.open * 100;
        // logService.debug('🔍 [calculateAmplitude] 计算closing振幅: ($todayData.close - $todayData.open) / $todayData.open * 100 = $amplitude%');
      }
    }

    _amplitudeCache.put(cacheKey, amplitude);
    // logService.debug('🔍 [calculateAmplitude] 最终结果: $amplitude%');

    return amplitude;
  }

  Future<double?> getShanghaiIndexAmplitude(DateTime date,
      {String phase = 'closing', String? dataVersion}) {
    return calculateAmplitude('000001.XSHG', date,
        phase: phase, dataVersion: dataVersion);
  }

  void clearCache() {
    _dataCache.clear();
    _loadedDates.clear();
    _amplitudeCache.clear();
    _loadedStartDate = null;
    _loadedEndDate = null;
    logService.debug('🧹 [IndexDataCacheManager] 缓存已清除');
  }

  /// 按 symbol 清理缓存（换股时调用，避免内存累积）
  void clearCacheBySymbol(String targetSymbol) {
    final prefix = '${targetSymbol}_';
    final keysToRemove =
        _dataCache.keys.where((key) => key.startsWith(prefix)).toList();
    for (final key in keysToRemove) {
      _dataCache.remove(key);
      _loadedDates.remove(key);
    }
    // 清理与该 symbol 相关的振幅缓存
    _amplitudeCache.clear();
    logService.debug(
        '🧹 [IndexDataCacheManager] 清理 symbol=$targetSymbol 的缓存，移除 ${keysToRemove.length} 条数据');
  }

  /// B5-v3 修复：清理上证指数缓存（换股时调用）
  /// 因为上证数据的日期范围基于股票数据，换股时必须清理
  void clearShanghaiIndexCache() {
    const shPrefix = '000001.XSHG_';
    final keysToRemove =
        _dataCache.keys.where((key) => key.startsWith(shPrefix)).toList();
    for (final key in keysToRemove) {
      _dataCache.remove(key);
      _loadedDates.remove(key);
    }
    // 清理上证相关的振幅缓存
    final ampKeysToRemove = _amplitudeCache._cache.keys
        .where((key) => key.toString().contains('000001.XSHG'))
        .toList();
    for (final key in ampKeysToRemove) {
      _amplitudeCache._cache.remove(key);
    }
    _loadedStartDate = null;
    _loadedEndDate = null;
    logService.debug(
        '🧹 [IndexDataCacheManager] 清理上证指数缓存，移除 ${keysToRemove.length} 条数据');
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
      final result = await dbService.getIndexData(symbol, period, date);
      return result;
    } catch (e) {
      logService.debug('❌ [IndexDataCacheManager] 从数据库获取指数数据失败: $e');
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
      final result =
          await dbService.getIndexDataRange(symbol, period, startDate, endDate);
      return result;
    } catch (e) {
      logService.debug('❌ [IndexDataCacheManager] 从数据库获取指数数据范围失败: $e');
      return [];
    }
  }

  Future<IndexModel?> _getPreviousIndexData(
      String symbol, String period, DateTime date) async {
    try {
      final dbService = DatabaseService.instance;
      final result = await dbService.getPreviousIndexData(symbol, period, date);
      return result;
    } catch (e) {
      logService.debug('❌ [IndexDataCacheManager] 从数据库获取前一天指数数据失败: $e');
      return null;
    }
  }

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

class LRUCache<K, V> {
  final int _maxSize;
  final Map<K, V> _cache = {};
  final LinkedHashMap<K, V> _order = LinkedHashMap();

  LRUCache(this._maxSize);

  V? get(K key) {
    if (!_cache.containsKey(key)) {
      return null;
    }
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

  bool containsKey(K key) {
    return _cache.containsKey(key);
  }

  void clear() {
    _cache.clear();
    _order.clear();
  }

  int get length => _cache.length;
}
