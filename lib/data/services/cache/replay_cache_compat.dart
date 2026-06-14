/// 复盘缓存兼容层
///
/// 保持与原 ReplayCache 相同的接口，内部使用 UnifiedCacheManager。
library;

import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'unified_cache_manager.dart';

/// @deprecated 请使用 UnifiedCacheManager
class ReplayCacheCompat {
  static final ReplayCacheCompat _instance = ReplayCacheCompat._();
  factory ReplayCacheCompat() => _instance;
  ReplayCacheCompat._();

  final UnifiedCacheManager _cache = UnifiedCacheManager();

  // 使用统一缓存的 session 和 trade 存储
  bool _initialized = false;

  bool get isInitialized => _initialized;

  String _sessionCacheKey(int sessionId) =>
      'session_$sessionId';

  String _tradesCacheKey(int sessionId) =>
      'trades_$sessionId';

  String _klineCacheKey(String symbol, DateTime start, DateTime end) =>
      'kline_${symbol}_${start.millisecondsSinceEpoch}_${end.millisecondsSinceEpoch}';

  /// 初始化
  Future<void> initialize(int userId) async {
    // 使用统一缓存的 session 命名空间
    _initialized = true;
    logService.debug('📦 [ReplayCacheCompat] 已初始化');
  }

  /// 获取会话
  TrainingSession? getSession(int sessionId) {
    return _cache.get<TrainingSession>(
        CacheNamespace.session, _sessionCacheKey(sessionId));
  }

  /// 获取交易记录
  Future<List<Trade>> getTrades(int sessionId) async {
    // 优先从缓存获取
    final cached = _cache.get<List<Trade>>(
        CacheNamespace.session, _tradesCacheKey(sessionId));
    if (cached != null) {
      logService.debug(
          '📦 [ReplayCacheCompat] 从缓存获取交易记录: sessionId=$sessionId');
      return cached;
    }

    // 从数据库获取
    final dbService = DatabaseService.instance;
    final trades = await dbService.trainingDao.getSessionTrades(sessionId);
    _cache.set<List<Trade>>(
        CacheNamespace.session, _tradesCacheKey(sessionId), trades);
    return trades;
  }

  /// 获取K线数据
  List<KlineModel>? getKline(String symbol, DateTime start, DateTime end) {
    return _cache.get<List<KlineModel>>(
        CacheNamespace.replay, _klineCacheKey(symbol, start, end));
  }

  /// 缓存K线数据
  void putKline(
      String symbol, DateTime start, DateTime end, List<KlineModel> data) {
    _cache.set<List<KlineModel>>(
        CacheNamespace.replay, _klineCacheKey(symbol, start, end), data);
    logService.debug('📦 [ReplayCacheCompat] 缓存K线数据: $symbol');
  }

  /// 添加会话
  void addSession(TrainingSession session) {
    _cache.set<TrainingSession>(
        CacheNamespace.session, _sessionCacheKey(session.id), session);
  }

  /// 添加交易记录
  void addTrades(int sessionId, List<Trade> trades) {
    _cache.set<List<Trade>>(
        CacheNamespace.session, _tradesCacheKey(sessionId), trades);
  }

  /// 删除会话
  void removeSession(int sessionId) {
    _cache.remove(CacheNamespace.session, _sessionCacheKey(sessionId));
    _cache.remove(CacheNamespace.session, _tradesCacheKey(sessionId));
  }

  /// 清空缓存
  void clear() {
    _cache.clearNamespace(CacheNamespace.replay);
    _cache.clearNamespace(CacheNamespace.session);
    _initialized = false;
    logService.debug('📦 [ReplayCacheCompat] 已清空缓存');
  }

  int get sessionCount => _cache.getRegionsInfo()[CacheNamespace.session]?['size'] ?? 0;
  int get tradeCacheCount => 0;
  int get klineCacheCount => _cache.getRegionsInfo()[CacheNamespace.replay]?['size'] ?? 0;
}
