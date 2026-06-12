import 'index_data_cache_manager.dart';

class IndexRepository {
  final IndexDataCacheManager _cacheManager;
  
  IndexRepository()
      : _cacheManager = IndexDataCacheManager();
  
  Future<void> preloadIndexData(
    String symbol,
    String period,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) {
    return _cacheManager.preloadIndexData(
      symbol,
      period,
      startDate,
      endDate,
      onProgress: onProgress,
    );
  }

  /// Task-05 透传：仓库层暴露 preloadAllPeriods 一次性预加载五周期接口
  /// 透传：参数与进度回调完整传递给 IndexDataCacheManager
  Future<void> preloadAllPeriods(
    String symbol,
    DateTime startDate,
    DateTime endDate, {
    void Function(int loaded, int total)? onProgress,
  }) {
    return _cacheManager.preloadAllPeriods(
      symbol,
      startDate,
      endDate,
      onProgress: onProgress,
    );
  }

  Future<double?> calculateAmplitude(
    String symbol,
    DateTime date, {
    String period = 'day',
    String phase = 'closing',
  }) {
    return _cacheManager.calculateAmplitude(
      symbol,
      date,
      period: period,
      phase: phase,
    );
  }

  Future<double?> getShanghaiIndexAmplitude(DateTime date, {String phase = 'closing', String? dataVersion}) {
    return _cacheManager.getShanghaiIndexAmplitude(date, phase: phase, dataVersion: dataVersion);
  }

  bool isIndexSymbol(String symbol) {
    return symbol.startsWith('000001') || 
           symbol.startsWith('399001') || 
           symbol.contains('.XSHG') || 
           symbol.contains('.XSHE');
  }

  bool isIndexMarket(String marketCode) {
    return marketCode == 'INDEX';
  }
  
  void clearCache() {
    _cacheManager.clearCache();
  }
  
  Map<String, dynamic> getCacheStats() {
    return _cacheManager.getCacheStats();
  }
}
