import 'dart:collection';
import 'package:drift/drift.dart';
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

  Future<IndexModel?> getIndexData(
      String symbol, DateTime date, String period) async {
    final dateKey = _formatDate(date);

    if (_dataCache.containsKey(dateKey)) {
      return _dataCache[dateKey];
    }

    final data = await _getIndexDataFromDb(symbol, period, date);
    if (data != null) {
      _cacheData(data);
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
      print('⚠️ [IndexDataCacheManager] 预加载正在进行中，跳过');
      return;
    }

    if (_needsReload(startDate, endDate)) {
      print('📊 [IndexDataCacheManager] 开始预加载指数数据: $startDate ~ $endDate');

      _isLoading = true;

      try {
        final dataList =
            await _getIndexDataRangeFromDb(symbol, period, startDate, endDate);

        for (int i = 0; i < dataList.length; i++) {
          _cacheData(dataList[i]);

          if (onProgress != null) {
            onProgress(i + 1, dataList.length);
          }
        }

        _loadedStartDate = startDate;
        _loadedEndDate = endDate;

        print('✅ [IndexDataCacheManager] 指数数据预加载完成，共 ${dataList.length} 条');
        print('📈 [IndexDataCacheManager] 缓存统计: ${getCacheStats()}');
      } catch (e) {
        print('❌ [IndexDataCacheManager] 预加载失败: $e');
      } finally {
        _isLoading = false;
      }
    } else {
      print('✅ [IndexDataCacheManager] 指数数据已在缓存范围内，跳过预加载');
    }
  }

  /// B5 修复：简化 _needsReload，每次换股都重新加载
  /// 原逻辑缺陷：新股票的日期范围被旧股票包含时，不重新加载，导致振幅复用旧缓存
  /// 代价：每次换股多一次 I/O（~100ms），换取数据正确性
  bool _needsReload(DateTime newStart, DateTime newEnd) {
    if (_loadedStartDate == null || _loadedEndDate == null) {
      return true;
    }
    // B5 修复：不仅检查"超出范围"，每次换股都重新加载
    // 确保指数数据范围与股票日期范围完全一致，避免旧缓存污染
    return true;
  }

  void _cacheData(IndexModel data) {
    final dateKey = data.tradeDate;
    if (!_dataCache.containsKey(dateKey)) {
      _dataCache[dateKey] = data;
      _loadedDates.add(dateKey);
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
      IndexModel? prevData;
      final prevDateStr = _getPreviousDate(dateStr);
      if (prevDateStr != null && _dataCache.containsKey(prevDateStr)) {
        prevData = _dataCache[prevDateStr];
      } else {
        prevData = await _getPreviousIndexData(symbol, period, date);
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
        amplitude = (todayData.close - todayData.open) / todayData.open * 100;
      }
    }

    _amplitudeCache.put(cacheKey, amplitude);

    return amplitude;
  }

  Future<double?> getShanghaiIndexAmplitude(DateTime date,
      {String phase = 'closing'}) {
    return calculateAmplitude('000001.XSHG', date, phase: phase);
  }

  void clearCache() {
    _dataCache.clear();
    _loadedDates.clear();
    _amplitudeCache.clear();
    _loadedStartDate = null;
    _loadedEndDate = null;
    print('🧹 [IndexDataCacheManager] 缓存已清除');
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
      print('❌ [IndexDataCacheManager] 从数据库获取指数数据失败: $e');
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
      print('❌ [IndexDataCacheManager] 从数据库获取指数数据范围失败: $e');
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
      print('❌ [IndexDataCacheManager] 从数据库获取前一天指数数据失败: $e');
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
