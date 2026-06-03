import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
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
/// 负责管理"换股"功能的股票候选池,容量下限 5 只,耗尽时自动补齐
///
/// 设计要点:
/// - 单例模式:跨页面/Provider 共享,与项目现有 DatabaseService.instance 一致
/// - 容量下限:通过 minSize 常量定义(默认 5)
/// - 不连续重复:pickNext 时通过 excludeSymbol 过滤
/// - 数据失效支持:markInvalid 标记后由调用方决定补齐时机
class StockCandidatePoolService {
  StockCandidatePoolService._internal();

  static final StockCandidatePoolService _instance =
      StockCandidatePoolService._internal();

  static StockCandidatePoolService get instance => _instance;

  /// 候选池容量下限
  static const int minSize = 10;

  /// 内部候选池
  final List<CandidateStock> _pool = [];

  /// 上次构建方式(用于补齐时复用相同查询)
  _PoolSource? _lastSource;

  /// 场景1/3 的查询参数
  int? _lastMinKlineDays;

  /// 场景2 的查询参数
  BattleStockFilterCriteria? _lastFilterCriteria;

  /// 当前池大小
  int get currentSize => _pool.length;

  /// 标记指定股票为失效(从池中移除,但不立即补齐)
  void markInvalid(String symbol) {
    _pool.removeWhere((c) => c.symbol == symbol);
  }

  /// 清空候选池(场景切换时调用)
  void clear() {
    _pool.clear();
    _lastSource = null;
    _lastMinKlineDays = null;
    _lastFilterCriteria = null;
  }

  /// 场景1/3:构建随机候选池
  /// 从数据库随机筛选有足够K线数据的股票,容量至少为 size
  Future<List<CandidateStock>> buildRandomPool({int size = minSize}) async {
    _pool.clear();
    _lastSource = _PoolSource.random;
    _lastMinKlineDays = 210; // 训练所需最小K线天数

    try {
      final dbService = DatabaseService.instance;
      // 使用数据库层随机抽样(ORDER BY RANDOM LIMIT N),避免 ORDER BY symbol 导致候选池固定
      final stockMaps =
          await dbService.klineDao.getRandomSymbolsWithMinKlineData(
        minDays: 210,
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
  /// - 候选池可用数 < 1 时,自动调用 _refill 补齐
  /// - 候选池确实为空且无法补齐时,返回 null
  Future<CandidateStock?> pickNext({String? excludeSymbol}) async {
    // 第一次过滤
    var candidates = _pool.where((c) => c.symbol != excludeSymbol).toList();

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
    return pick;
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
