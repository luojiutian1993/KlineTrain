// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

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

  /// 生成缓存键：包含 symbol + date，避免不同股票数据混淆
  String _generateCacheKey(String symbol, DateTime date) {
    return '${symbol}_${_formatDate(date)}';
  }

  Future<IndexModel?> getIndexData(
      String symbol, DateTime date, String period) async {
    final cacheKey = _generateCacheKey(symbol, date);

    print(
        '🔍 [getIndexData] symbol=$symbol, date=$date, cacheKey=$cacheKey, 缓存包含=${_dataCache.containsKey(cacheKey)}');

    if (_dataCache.containsKey(cacheKey)) {
      final data = _dataCache[cacheKey];
      print('🔍 [getIndexData] 缓存命中: $data');
      return data;
    }

    print('🔍 [getIndexData] 缓存未命中，查询数据库');
    final data = await _getIndexDataFromDb(symbol, period, date);
    print('🔍 [getIndexData] 数据库返回: $data');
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
          _cacheData(symbol, dataList[i]);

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
    final cacheKey = _generateCacheKey(symbol, DateTime.parse(data.tradeDate));
    if (!_dataCache.containsKey(cacheKey)) {
      _dataCache[cacheKey] = data;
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

    print(
        '🔍 [calculateAmplitude] symbol=$symbol, date=$dateStr, phase=$phase, dataVersion=$dataVersion, cacheKey=$cacheKey');

    if (_amplitudeCache.containsKey(cacheKey)) {
      final cached = _amplitudeCache.get(cacheKey);
      print('🔍 [calculateAmplitude] 缓存命中: $cached%');
      return cached != null && !cached.isNaN ? cached : null;
    }

    print('🔍 [calculateAmplitude] 缓存未命中，开始计算');

    final todayData = await getIndexData(symbol, date, period);
    print('🔍 [calculateAmplitude] todayData=$todayData');
    if (todayData == null) {
      _amplitudeCache.put(cacheKey, double.nan);
      print('🔍 [calculateAmplitude] todayData为null，返回null');
      return null;
    }

    double amplitude;

    if (phase == 'opening') {
      IndexModel? prevData;
      final prevDateStr = _getPreviousDate(dateStr);
      if (prevDateStr != null) {
        final prevDate = DateTime.parse(prevDateStr);
        final prevCacheKey = _generateCacheKey(symbol, prevDate);
        print(
            '🔍 [calculateAmplitude] 查找前一天缓存: $prevCacheKey, 缓存包含=${_dataCache.containsKey(prevCacheKey)}');
        if (_dataCache.containsKey(prevCacheKey)) {
          prevData = _dataCache[prevCacheKey];
        }
      }
      if (prevData == null) {
        print('🔍 [calculateAmplitude] 前一天缓存未找到，查询数据库');
        prevData = await _getPreviousIndexData(symbol, period, date);
      }

      print('🔍 [calculateAmplitude] prevData=$prevData');
      if (prevData == null || prevData.close == 0) {
        amplitude = 0.0;
        print('🔍 [calculateAmplitude] prevData无效，返回0.0');
      } else {
        amplitude = (todayData.open - prevData.close) / prevData.close * 100;
        print(
            '🔍 [calculateAmplitude] 计算opening振幅: ($todayData.open - $prevData.close) / $prevData.close * 100 = $amplitude%');
      }
    } else {
      print(
          '🔍 [calculateAmplitude] closing模式: open=${todayData.open}, close=${todayData.close}');
      if (todayData.open == 0) {
        amplitude = 0.0;
      } else {
        amplitude = (todayData.close - todayData.open) / todayData.open * 100;
        print(
            '🔍 [calculateAmplitude] 计算closing振幅: ($todayData.close - $todayData.open) / $todayData.open * 100 = $amplitude%');
      }
    }

    _amplitudeCache.put(cacheKey, amplitude);
    print('🔍 [calculateAmplitude] 最终结果: $amplitude%');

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
    print('🧹 [IndexDataCacheManager] 缓存已清除');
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
    print(
        '🧹 [IndexDataCacheManager] 清理 symbol=$targetSymbol 的缓存，移除 ${keysToRemove.length} 条数据');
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
