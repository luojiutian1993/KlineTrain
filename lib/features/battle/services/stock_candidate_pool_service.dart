import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/shared/utils/logger.dart';

/// 候选股票模型
/// 候选池中的基本元素,包含 symbol + marketCode + 可选 symbolName
class CandidateStock {
  final String symbol;
  final String marketCode;
  final String? symbolName;

  const CandidateStock({
    required this.symbol,
    required this.marketCode,
    this.symbolName,
  });
}

/// 候选池查询键的来源标识
enum _PoolSource {
  random,
  filter,
}

/// 股票候选池服务(单例)
/// 负责管理"换股"功能的股票候选池,支持预加载和智能缓存
///
/// 设计要点:
/// - 单例模式:跨页面/Provider 共享,与项目现有 DatabaseService.instance 一致
/// - 容量下限:通过 minSize 常量定义(默认 15)
/// - 预加载机制:池容量低于 thresholdSize 时自动触发预加载
/// - 不连续重复:pickNext 时通过 excludeSymbol 过滤
/// - 数据失效支持:markInvalid 标记后由调用方决定补齐时机
/// - 两级缓存:活跃池(当前可用) + 预加载池(后备)
class StockCandidatePoolService {
  StockCandidatePoolService._internal();

  static final StockCandidatePoolService _instance =
      StockCandidatePoolService._internal();

  static StockCandidatePoolService get instance => _instance;

  // CR-004: 候选池容量提升 15→20，缓解 ≥ 483 天股票池缩水的换股重复问题
  static const int minSize = 20;

  // CR-004: 预加载阈值同步提升 8→10（minSize 的一半）
  static const int thresholdSize = 10;

  // CR-004: 预加载批量 10→15（minSize 的 75%）
  static const int preloadBatchSize = 15;

  /// 内部候选池（活跃池）
  final List<CandidateStock> _pool = [];

  /// 预加载池（后备缓存）
  final List<CandidateStock> _preloadPool = [];

  /// 上次构建方式(用于补齐时复用相同查询)
  _PoolSource? _lastSource;

  /// 场景1/3 的查询参数
  int? _lastMinKlineDays;

  /// 场景2 的查询参数
  BattleStockFilterCriteria? _lastFilterCriteria;

  /// 当前池大小（活跃池 + 预加载池）
  int get currentSize => _pool.length + _preloadPool.length;

  /// 活跃池大小
  int get activeSize => _pool.length;

  /// 标记指定股票为失效(从池中移除,但不立即补齐)
  void markInvalid(String symbol) {
    _pool.removeWhere((c) => c.symbol == symbol);
    _preloadPool.removeWhere((c) => c.symbol == symbol);
  }

  /// 清空候选池(场景切换时调用)
  void clear() {
    _pool.clear();
    _preloadPool.clear();
    _lastSource = null;
    _lastMinKlineDays = null;
    _lastFilterCriteria = null;
  }

  /// 场景1/3:构建随机候选池
  /// 从数据库随机筛选有足够K线数据的股票,容量至少为 size
  /// CR-004: minDays 引用 BattleConfig.minKlineDataDays (483) 替代硬编码 210
  Future<List<CandidateStock>> buildRandomPool({int size = minSize}) async {
    _pool.clear();
    _lastSource = _PoolSource.random;
    _lastMinKlineDays = BattleConfig.minKlineDataDays;

    try {
      final dbService = DatabaseService.instance;
      // 使用数据库层随机抽样(ORDER BY RANDOM LIMIT N),避免 ORDER BY symbol 导致候选池固定
      final stockMaps =
          await dbService.klineDao.getRandomSymbolsWithMinKlineData(
        minDays: BattleConfig.minKlineDataDays,
        count: size,
      );
      if (stockMaps.isEmpty) {
        appLogger.w('StockCandidatePool: 数据库无符合条件股票');
        return _pool.toList();
      }

      for (final row in stockMaps) {
        final symbol = row['symbol'] ?? '';
        final marketCode = row['marketCode'] ?? '';
        if (symbol.isEmpty) continue;
        _pool.add(CandidateStock(symbol: symbol, marketCode: marketCode));
      }
      appLogger.i('StockCandidatePool: 构建随机池 size=${_pool.length}');
    } catch (e) {
      appLogger.e('StockCandidatePool: 构建随机池异常', error: e);
    }
    return _pool.toList();
  }

  /// 场景2:基于筛选结果构建候选池
  Future<List<CandidateStock>> buildFromFilterResult({
    required List<StockFilterResultModel> items,
    required BattleStockFilterCriteria criteria,
    int size = minSize,
  }) async {
    _pool.clear();
    _lastSource = _PoolSource.filter;
    _lastFilterCriteria = criteria;

    final maxSize = items.length < size ? items.length : size;
    for (var i = 0; i < maxSize; i++) {
      final r = items[i];
      _pool.add(CandidateStock(
        symbol: r.symbol,
        marketCode: r.marketCode,
        symbolName: r.symbolName,
      ));
    }
    appLogger.i('StockCandidatePool: 构建筛选池 size=${_pool.length}');
    return _pool.toList();
  }

  /// 从候选池中取下一只股票
  /// - excludeSymbol 不为空时,从候选中过滤掉该 symbol
  /// - 候选池可用数 < thresholdSize 时,自动触发预加载
  /// - 候选池确实为空且无法补齐时,返回 null
  Future<CandidateStock?> pickNext({String? excludeSymbol}) async {
    // 第一次过滤
    var candidates = _pool.where((c) => c.symbol != excludeSymbol).toList();

    // 如果活跃池不足，先从预加载池补充
    if (candidates.isEmpty && _preloadPool.isNotEmpty) {
      _pool.addAll(_preloadPool);
      _preloadPool.clear();
      candidates = _pool.where((c) => c.symbol != excludeSymbol).toList();
      appLogger.i('StockCandidatePool: 从预加载池补充到活跃池');
    }

    // 候选不足时尝试补齐
    if (candidates.isEmpty && _lastSource != null) {
      final refilled = await _refill();
      if (refilled) {
        candidates = _pool.where((c) => c.symbol != excludeSymbol).toList();
      }
    }

    if (candidates.isEmpty) return null;

    candidates.shuffle();
    final pick = candidates.first;
    _pool.removeWhere((c) => c.symbol == pick.symbol);

    // 异步触发预加载：当活跃池低于阈值时
    _triggerPreloadIfNeeded();

    return pick;
  }

  /// 异步触发预加载（当活跃池低于阈值时）
  void _triggerPreloadIfNeeded() {
    if (_pool.length < thresholdSize &&
        _preloadPool.isEmpty &&
        _lastSource != null) {
      _preloadInBackground();
    }
  }

  /// 后台预加载，不阻塞主线程
  Future<void> _preloadInBackground() async {
    try {
      if (_lastSource == _PoolSource.random && _lastMinKlineDays != null) {
        final dbService = DatabaseService.instance;
        final stockMaps =
            await dbService.klineDao.getRandomSymbolsWithMinKlineData(
          minDays: _lastMinKlineDays!,
          count: preloadBatchSize,
        );
        for (final row in stockMaps) {
          final symbol = row['symbol'] ?? '';
          final marketCode = row['marketCode'] ?? '';
          if (symbol.isEmpty) continue;
          // 避免重复添加
          if (!_pool.any((c) => c.symbol == symbol) &&
              !_preloadPool.any((c) => c.symbol == symbol)) {
            _preloadPool
                .add(CandidateStock(symbol: symbol, marketCode: marketCode));
          }
        }
        appLogger.i('StockCandidatePool: 预加载完成，预加载池大小=${_preloadPool.length}');
      }
    } catch (e) {
      appLogger.e('StockCandidatePool: 后台预加载异常', error: e);
    }
  }

  /// 补齐候选池
  /// 返回是否成功补齐(至少补齐 1 只)
  Future<bool> _refill() async {
    if (_lastSource == _PoolSource.random) {
      final fresh = await buildRandomPool();
      return fresh.isNotEmpty;
    }
    if (_lastSource == _PoolSource.filter && _lastFilterCriteria != null) {
      // 场景2 的补齐需要重新调用 filterStocks
      // 实际重新筛选逻辑在 BattleProvider 中处理(因为需要 StockFilterRepository)
      return false;
    }
    return false;
  }
}
