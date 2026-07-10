import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/services/random_start_date_calculator.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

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

  /// 工厂方法：注入 KlineRepository（仅用于测试）
  /// REQ-056: 换股随机性与上证走势同步 — pickRandomStartDate 测试需要
  static StockCandidatePoolService forTesting({
    KlineRepository? repository,
    AppDatabase? klineDb,
  }) {
    return StockCandidatePoolService._withDeps(
      repository: repository,
      klineDb: klineDb,
    );
  }

  StockCandidatePoolService._withDeps({
    KlineRepository? repository,
    AppDatabase? klineDb,
  })  : _klineRepository = repository,
        _klineDb = klineDb;

  /// 私有 KlineRepository（可选，用于 pickRandomStartDate）
  KlineRepository? _klineRepository;

  /// 私有 AppDatabase（可选，用于测试环境的 _fetchRandomCandidatesExcluding）
  AppDatabase? _klineDb;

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

  /// 已用股票跟踪集（同训练会话不重复）
  /// 关联需求：换股随机性与上证走势同步_需求.md (REQ-056) → AC-008
  final Set<String> _usedSymbols = {};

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

  /// 标记指定股票为已用（换股时使用，避免同训练会话重复）
  /// 关联需求：换股随机性与上证走势同步_需求.md (REQ-056) → AC-008
  void markUsed(String symbol) {
    _usedSymbols.add(symbol);
  }

  /// 获取已用股票集合（只读）
  Set<String> getUsedSymbols() {
    return Set.unmodifiable(_usedSymbols);
  }

  /// 清空已用股票记录
  void clearUsed() {
    _usedSymbols.clear();
  }

  /// 清空候选池(场景切换时调用)
  void clear() {
    _pool.clear();
    _preloadPool.clear();
    _lastSource = null;
    _lastMinKlineDays = null;
    _lastFilterCriteria = null;
    // 同步清空已用记录（场景切换 = 新的训练会话）
    _usedSymbols.clear();
  }

  /// 场景1/3:构建随机候选池
  /// 从数据库随机筛选有足够K线数据的股票,容量至少为 size
  /// CR-004: minDays 引用 BattleConfig.minKlineDataDays (483) 替代硬编码 210
  Future<List<CandidateStock>> buildRandomPool({int size = minSize}) async {
    _pool.clear();
    _lastSource = _PoolSource.random;
    _lastMinKlineDays = BattleConfig.minKlineDataDays;

    try {
      // 优先使用测试注入的数据库（test db 包含测试数据），否则用生产单例
      final klineDao = _klineDb?.klineDao ?? DatabaseService.instance.klineDao;
      // 使用数据库层随机抽样(ORDER BY RANDOM LIMIT N),避免 ORDER BY symbol 导致候选池固定
      final stockMaps = await klineDao.getRandomSymbolsWithMinKlineData(
        minDays: BattleConfig.minKlineDataDays,
        count: size,
      );
      if (stockMaps.isEmpty) {
        logService.warn('StockCandidatePool: 数据库无符合条件股票');
        return _pool.toList();
      }

      for (final row in stockMaps) {
        final symbol = row['symbol'] ?? '';
        final marketCode = row['marketCode'] ?? '';
        final name = row['name'] ?? '';
        if (symbol.isEmpty) continue;
        _pool.add(CandidateStock(
            symbol: symbol,
            marketCode: marketCode,
            symbolName: name.isNotEmpty ? name : null));
      }
      logService.info('StockCandidatePool: 构建随机池 size=${_pool.length}');
    } catch (e) {
      logService.error('StockCandidatePool: 构建随机池异常', error: e);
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
    logService.info('StockCandidatePool: 构建筛选池 size=${_pool.length}');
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
      logService.info('StockCandidatePool: 从预加载池补充到活跃池');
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
          final name = row['name'] ?? '';
          if (symbol.isEmpty) continue;
          // 避免重复添加
          if (!_pool.any((c) => c.symbol == symbol) &&
              !_preloadPool.any((c) => c.symbol == symbol)) {
            _preloadPool.add(CandidateStock(
                symbol: symbol,
                marketCode: marketCode,
                symbolName: name.isNotEmpty ? name : null));
          }
        }
        logService
            .info('StockCandidatePool: 预加载完成，预加载池大小=${_preloadPool.length}');
      }
    } catch (e) {
      logService.error('StockCandidatePool: 后台预加载异常', error: e);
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

  /// 异步补齐候选池到指定容量
  ///
  /// 每次循环从数据库查询新一批候选股票（排除已用、排除池内已有），
  /// 直到池容量 >= targetSize 或候选池耗尽。
  ///
  /// 关联需求：换股随机性与上证走势同步_需求.md (REQ-056) → AC-006, AC-007
  ///
  /// [targetSize]: 目标容量（默认 15）
  ///
  /// 边界：候选池耗尽时静默返回（不抛错）
  Future<void> refillPool({int targetSize = minSize}) async {
    if (_pool.length >= targetSize) return; // 已满，无需补齐

    // 最大重试次数（防止无限循环）
    const maxRetries = 3;
    int retryCount = 0;

    while (_pool.length < targetSize && retryCount < maxRetries) {
      retryCount++;
      // 查询一批新候选（带排除）
      final List<CandidateStock>? candidates;
      if (_lastSource == _PoolSource.random) {
        candidates = await _fetchRandomCandidatesExcluding(
          excludeSymbols: _usedSymbols.toSet()
            ..addAll(_pool.map((c) => c.symbol)),
        );
      } else if (_lastSource == _PoolSource.filter) {
        // 场景2 暂不实现补齐（与 _refill 一致）
        return;
      } else {
        return;
      }

      if (candidates == null || candidates.isEmpty) {
        // 候选池耗尽，静默返回
        logService.warn(
            'StockCandidatePool: refillPool 候选池耗尽，无法补齐到 $targetSize (当前 ${_pool.length})');
        return;
      }

      // 取出本次需要补的差额
      final need = targetSize - _pool.length;
      final toAdd = candidates.take(need).toList();
      _pool.addAll(toAdd);

      // 已用集合也更新（防止重选）
      for (final c in toAdd) {
        _usedSymbols.add(c.symbol);
      }

      logService.info(
          'StockCandidatePool: refillPool 补充 $toAdd.length 只，当前池容量=${_pool.length}');
    }
  }

  /// 从数据库随机查询候选（排除指定 symbol 集合）
  Future<List<CandidateStock>?> _fetchRandomCandidatesExcluding({
    required Set<String> excludeSymbols,
  }) async {
    if (_lastSource != _PoolSource.random || _lastMinKlineDays == null) {
      return null;
    }
    try {
      // 优先使用测试注入的数据库（test db 包含测试数据）
      // 否则用生产单例
      final klineDao = _klineDb?.klineDao ?? DatabaseService.instance.klineDao;
      final stockMaps = await klineDao.getRandomSymbolsWithMinKlineData(
        minDays: _lastMinKlineDays!,
        count: preloadBatchSize,
      );
      return stockMaps
          .map((row) => CandidateStock(
                symbol: row['symbol'] ?? '',
                marketCode: row['marketCode'] ?? '',
                symbolName: (row['name'] ?? '').isNotEmpty ? row['name'] : null,
              ))
          .where(
              (c) => c.symbol.isNotEmpty && !excludeSymbols.contains(c.symbol))
          .toList();
    } catch (e) {
      logService.error('StockCandidatePool: 查询候选池异常', error: e);
      return null;
    }
  }

  /// 计算指定股票的随机训练起始日
  ///
  /// 从数据库加载该股票的全部历史日线数据，使用 RandomStartDateCalculator
  /// 在 [T_first + 33天, T_last - 150天] 范围内随机选择一天作为训练起点。
  ///
  /// 关联需求：换股随机性与上证走势同步_需求.md (REQ-056) → AC-002, AC-014
  ///
  /// [symbol]: 股票代码
  /// [minBufferDays]: 指标计算缓冲天数（默认 33）
  /// [trainingDays]: 训练周期天数（默认 150）
  ///
  /// 异常：数据不足时抛 ArgumentError（由 RandomStartDateCalculator 抛出）
  Future<DateTime> pickRandomStartDate({
    required String symbol,
    int minBufferDays = 33,
    int trainingDays = 150,
  }) async {
    final repository = _klineRepository ?? KlineRepository();
    final klineData = await repository.fetchKlineDataFromDb(
      symbol: symbol,
      period: 'day',
      limit: 10000, // 上限：股票全部历史数据
    );
    if (klineData.isEmpty) {
      throw ArgumentError('股票 $symbol 无K线数据');
    }
    final calculator = RandomStartDateCalculator();
    final result = calculator.compute(
      klineData: klineData,
      minBufferDays: minBufferDays,
      trainingDays: trainingDays,
    );
    if (result == null) {
      throw ArgumentError('股票 $symbol 数据范围不足：无法计算随机起始日');
    }
    logService.info('StockCandidatePool: $symbol 随机起始日 = $result');
    return result;
  }
}
