// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

class ReplayCache {
  static final ReplayCache _instance = ReplayCache._internal();
  factory ReplayCache() => _instance;
  ReplayCache._internal();

  final Map<int, TrainingSession> _sessions = {};
  final Map<int, List<Trade>> _trades = {};
  // K线数据缓存: key=symbol_start_end -> List<KlineModel>
  final Map<String, List<KlineModel>> _klineCache = {};

  bool _initialized = false;

  bool get isInitialized => _initialized;

  String _klineCacheKey(String symbol, DateTime start, DateTime end) {
    return '${symbol}_${start.millisecondsSinceEpoch}_${end.millisecondsSinceEpoch}';
  }

  Future<void> initialize(int userId) async {
    final dbService = DatabaseService.instance;
    final sessions = await dbService.trainingDao.getUserSessions(userId);

    for (final session in sessions) {
      _sessions[session.id] = session;
    }

    _initialized = true;
    logService.debug('📦 [ReplayCache] 已初始化，缓存 ${_sessions.length} 个训练会话');
  }

  TrainingSession? getSession(int sessionId) {
    return _sessions[sessionId];
  }

  Future<List<Trade>> getTrades(int sessionId) async {
    if (_trades.containsKey(sessionId)) {
      logService.debug(
          '📦 [ReplayCache] 从缓存获取交易记录: sessionId=$sessionId, count=${_trades[sessionId]!.length}');
      return _trades[sessionId]!;
    }

    final dbService = DatabaseService.instance;
    final trades = await dbService.trainingDao.getSessionTrades(sessionId);
    _trades[sessionId] = trades;

    logService.debug(
        '📦 [ReplayCache] 从数据库加载并缓存交易记录: sessionId=$sessionId, count=${trades.length}');
    return trades;
  }

  List<KlineModel>? getKline(String symbol, DateTime start, DateTime end) {
    final key = _klineCacheKey(symbol, start, end);
    final cached = _klineCache[key];
    if (cached != null) {
      logService
          .debug('📦 [ReplayCache] 从缓存获取K线数据: $symbol, count=${cached.length}');
    }
    return cached;
  }

  void putKline(
      String symbol, DateTime start, DateTime end, List<KlineModel> data) {
    final key = _klineCacheKey(symbol, start, end);
    _klineCache[key] = data;
    logService.debug('📦 [ReplayCache] 缓存K线数据: $symbol, count=${data.length}');
  }

  void addSession(TrainingSession session) {
    _sessions[session.id] = session;
    logService.debug(
        '📦 [ReplayCache] 添加训练会话: id=${session.id}, symbol=${session.symbol}');
  }

  void addTrades(int sessionId, List<Trade> trades) {
    _trades[sessionId] = trades;
    logService.debug(
        '📦 [ReplayCache] 添加交易记录: sessionId=$sessionId, count=${trades.length}');
  }

  void removeSession(int sessionId) {
    _sessions.remove(sessionId);
    _trades.remove(sessionId);
    logService.debug('📦 [ReplayCache] 删除训练会话: sessionId=$sessionId');
  }

  void clear() {
    _sessions.clear();
    _trades.clear();
    _klineCache.clear();
    _initialized = false;
    logService.debug('📦 [ReplayCache] 已清空缓存');
  }

  int get sessionCount => _sessions.length;
  int get tradeCacheCount => _trades.length;
  int get klineCacheCount => _klineCache.length;
}
