import 'dart:math';
import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/daos/holiday_dao.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/trading_calculator.dart';
import 'package:kline_trainer/features/battle/services/training_config_service.dart';
import 'package:kline_trainer/features/battle/services/indicator_cache_service.dart';
import 'package:kline_trainer/data/utils/indicator_calculator.dart';
import 'package:kline_trainer/data/services/trading_day_calculator.dart';
import 'package:kline_trainer/data/services/data_sufficiency_checker.dart';
import 'package:kline_trainer/data/services/stock_selector.dart';
import 'package:kline_trainer/data/repositories/index_data_cache_manager.dart';
import 'package:kline_trainer/data/repositories/stock_filter_repository.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';
import 'package:kline_trainer/features/battle/services/performance_monitor_service.dart';
import 'package:intl/intl.dart';
import 'package:kline_trainer/shared/constants/app_strings.dart';
import 'package:kline_trainer/shared/notifiers/training_notifier.dart';

part 'battle_provider.g.dart';

@riverpod
class Battle extends _$Battle {
  final KlineRepository _repository = KlineRepository();
  late final TradingDayCalculator _tradingDayCalculator;
  late final DataSufficiencyChecker _sufficiencyChecker;
  late final StockSelector _stockSelector;
  late final IndexDataCacheManager _indexCacheManager;
  late final IndicatorCacheService _indicatorCacheService;

  @override
  BattleState build() {
    _initializeServices();
    return const BattleState();
  }

  void _initializeServices() {
    final holidayDao = DatabaseService.instance.db.holidayDao;
    _tradingDayCalculator = TradingDayCalculator(holidayDao);
    _sufficiencyChecker = DataSufficiencyChecker(holidayDao);
    _stockSelector = StockSelector(
      repository: _repository,
      holidayDao: holidayDao,
      tradingDayCalculator: _tradingDayCalculator,
      sufficiencyChecker: _sufficiencyChecker,
      dbService: DatabaseService.instance,
    );
    _indexCacheManager = IndexDataCacheManager();
    _indicatorCacheService = IndicatorCacheService();
  }

  Future<void> initializeWithSymbol({
    required String symbol,
    String? name,
    String? marketCode,
    DateTime? startDate,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      print(
          '🔵 [BattleProvider] initializeWithSymbol: symbol=$symbol, startDate=$startDate');

      var klineData = await _loadKlineData(symbol, startDate);
      var currentSymbol = symbol;
      var currentStartDate = startDate;

      final configService = TrainingConfigService(DatabaseService.instance);
      final totalRequiredDays = await configService.getRequiredTradingDays();

      var sufficiencyCheck = await _sufficiencyChecker.checkSufficiency(
        data: klineData,
        requiredTradingDays: totalRequiredDays,
      );

      if (!sufficiencyCheck.isSufficient) {
        print('⚠️ [BattleProvider] 当前股票数据不足，自动切换...');

        final stockSelection = await _stockSelector.selectSufficientStock(
          preferredStartDate: startDate,
          totalRequiredDays: totalRequiredDays,
        );

        if (stockSelection.symbol != null) {
          print('✅ [BattleProvider] 已切换到数据充足的股票: ${stockSelection.symbol}');

          if (stockSelection.isAutoSelected) {
            print('ℹ️ [BattleProvider] 随机选择了数据充足的股票');
          } else {
            print(
                'ℹ️ [BattleProvider] 原股票数据不足，已自动切换到 ${stockSelection.symbol}');
          }

          currentSymbol = stockSelection.symbol!;
          klineData = stockSelection.data;
          sufficiencyCheck = stockSelection.sufficiencyCheck!;
          currentStartDate = stockSelection.isAutoSelected ? null : startDate;
        } else {
          print('🔴 [BattleProvider] 没有找到数据充足的股票');

          state = state.copyWith(
            isLoading: false,
            hasAvailableData: false,
            errorMessage: AppStrings.noDataInDatabase,
          );
          return;
        }
      }

      print(
          '🔵 [BattleProvider] initializeWithSymbol: klineData.length=${klineData.length}');
      print('🔵 [BattleProvider] 数据充足性: ${sufficiencyCheck.isSufficient}');

      if (klineData.isEmpty) {
        print('🔴 [BattleProvider] initializeWithSymbol: K线数据为空');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      final startDayIndex = _findStartDayIndex(klineData, currentStartDate);
      print(
          '🔵 [BattleProvider] initializeWithSymbol: startDayIndex=$startDayIndex');

      // 计算实际可用的训练天数
      final availableTrainingDays = klineData.length - startDayIndex;
      final trainingDays = availableTrainingDays > 0
          ? availableTrainingDays.clamp(1, BattleConfig.defaultTrainingDays)
          : 1;

      // B4 修复：使用指标缓存，避免重复计算
      // 先查缓存，命中则跳过计算；未命中则计算并缓存
      final cache = await _indicatorCacheService.getOrCompute(
        symbol: currentSymbol,
        marketCode: marketCode ?? '',
        data: klineData,
        computeFn: _precomputeIndicators,
      );
      final computed = cache.indicators;

      // B5-v5 修复：换股时重新生成训练起始日期，确保振幅日期随股票变化
      // 问题根源：所有股票使用相同的 startDayIndex=100，导致振幅日期固定为 2025-08-11
      // 解决方案：换股时随机选择新的训练起始位置
      final actualStartDayIndex = _generateRandomStartIndex(klineData);
      print('🔍 [BattleProvider] 换股随机起始索引: $actualStartDayIndex');

      // 确保visibleStartIndex有效（使用随机起始索引）
      final visibleStartIndex =
          (actualStartDayIndex - BattleConfig.defaultVisibleKlineCount + 1)
              .clamp(0, actualStartDayIndex);

      print(
          '🔵 [BattleProvider] initializeWithSymbol: trainingDays=$trainingDays, visibleStartIndex=$visibleStartIndex');

      // B5-v2+B2-v2 修复：恢复上证指数预加载
      // 预加载数据到 _dataCache，确保 calculateAmplitude 能找到 prevData 和 todayData
      // _needsReload 改为"被包含时不重载"避免重复全量加载
      await _preloadShanghaiIndexData(klineData);

      // 使用随机起始索引计算振幅
      final shanghaiAmplitude =
          await _fetchShanghaiAmplitude(klineData, actualStartDayIndex);

      state = state.copyWith(
        currentSymbol: currentSymbol,
        currentSymbolName: name ?? currentSymbol,
        currentMarketCode: marketCode ?? '',
        trainingStartDate: currentStartDate,
        allKlineData: klineData,
        precomputedVolumes: computed['volumes'] as List<VolumeData>,
        precomputedMacd: computed['macd'] as List<MacdData>,
        precomputedKdj: computed['kdj'] as List<KdjData>,
        precomputedRsi: computed['rsi'] as List<double>,
        precomputedBoll: computed['boll'] as List<BollData>,
        precomputedDmi: computed['dmi'] as List<DmiData>,
        precomputedCci: computed['cci'] as List<double>,
        precomputedWr: computed['wr'] as List<double>,
        precomputedObv: computed['obv'] as List<double>,
        precomputedDma: computed['dma'] as List<DmaData>,
        precomputedBbi: computed['bbi'] as List<double>,
        precomputedMa5: computed['ma5'] as List<double>,
        precomputedMa10: computed['ma10'] as List<double>,
        precomputedMa30: computed['ma30'] as List<double>,
        // B5-v5 修复：使用随机起始索引，确保换股时训练起始位置变化
        currentDayIndex: actualStartDayIndex.clamp(0, klineData.length - 1),
        initialStartIndex: actualStartDayIndex.clamp(0, klineData.length - 1),
        visibleStartIndex: visibleStartIndex,
        trainingDays: trainingDays,
        phase: TrainingPhase.opening,
        isLoading: false,
        hasAvailableData: true,
        tradePoints: [],
        shanghaiAmplitude: shanghaiAmplitude,
      );
      print('🔵 [BattleProvider] initializeWithSymbol: 状态更新完成');
    } catch (e, stackTrace) {
      print('🔴 [BattleProvider] initializeWithSymbol 异常: $e');
      print('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.loadFailedRetry,
      );
    }
  }

  /// 场景2入口:从首页带选股条件进入实战
  Future<void> initializeWithFilter({
    required String conditionName,
    DateTime? timeRangeStart,
    DateTime? timeRangeEnd,
    List<String>? subMarkets,
    String? preferredSymbol,
    DateTime? trainingStartDate,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final condition = StockFilterCondition.fromString(conditionName);
      final criteria = BattleStockFilterCriteria(
        condition: condition,
        timeRange: (timeRangeStart != null && timeRangeEnd != null)
            ? StockTimeRange.custom(timeRangeStart, timeRangeEnd)
            : null,
        subMarkets: subMarkets,
      );

      print(
          '🔵 [BattleProvider] initializeWithFilter: condition=${condition.name}');

      // 标记场景
      state = state.copyWith(
        entryScenario: BattleEntryScenario.filteredEntry,
        filterCriteria: criteria,
      );

      // 调用 StockFilterRepository 筛选
      final filterRepo = StockFilterRepository();
      final result = await filterRepo.filterStocks(
        condition: condition,
        startDate: timeRangeStart,
        endDate: timeRangeEnd,
        subMarketCodes: subMarkets,
        trainingStartDate: trainingStartDate,
      );

      if (result.items.isEmpty) {
        print('🔴 [BattleProvider] initializeWithFilter: 筛选结果为空');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: '当前条件下无符合条件股票',
        );
        return;
      }

      // 构建候选池
      final pool = StockCandidatePoolService.instance;
      await pool.buildFromFilterResult(
        items: result.items,
        criteria: criteria,
      );

      // 优先加载 preferredSymbol,否则从池中随机选
      CandidateStock? picked;
      if (preferredSymbol != null) {
        // 从筛选结果中查找 preferredSymbol
        try {
          final match = result.items.firstWhere(
            (r) => r.symbol == preferredSymbol,
          );
          picked = CandidateStock(
            symbol: match.symbol,
            marketCode: match.marketCode,
            symbolName: match.symbolName,
          );
        } catch (_) {
          // 未找到,改为从池中随机选
        }
      }
      picked ??= await pool.pickNext();

      if (picked == null) {
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: '当前条件下无符合条件股票',
        );
        return;
      }

      await initializeWithSymbol(
        symbol: picked.symbol,
        name: picked.symbolName,
        marketCode: picked.marketCode,
        startDate: trainingStartDate,
      );
    } catch (e, stackTrace) {
      print('🔴 [BattleProvider] initializeWithFilter 异常: $e');
      print('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.loadFailedRetry,
      );
    }
  }

  /// 场景3入口:从复盘页"换股"开启新训练
  /// 按默认条件(随机)重新筛选,清空历史训练状态
  Future<void> initializeNewTrainingFromReplay() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      print('🔵 [BattleProvider] initializeNewTrainingFromReplay: 开始新训练');

      // 清空历史训练状态
      state = state.copyWith(
        entryScenario: BattleEntryScenario.newTrainingFromReplay,
        filterCriteria: null, // 场景3不携带选股条件
        isReplayMode: false,
        tradePoints: const [],
        positionQuantity: 0.0,
        positionCost: 0.0,
        totalProfitLoss: 0.0,
        accountBalance: state.initialBalance,
        isFinalized: false,
      );

      // 清空旧候选池,重建随机池
      final pool = StockCandidatePoolService.instance;
      await pool.buildRandomPool(size: StockCandidatePoolService.minSize);

      if (pool.currentSize == 0) {
        print('🔴 [BattleProvider] initializeNewTrainingFromReplay: 候选池为空');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      final picked = await pool.pickNext();
      if (picked == null) {
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      await initializeWithSymbol(
        symbol: picked.symbol,
        name: picked.symbolName,
        marketCode: picked.marketCode,
      );
      print(
          '🔵 [BattleProvider] initializeNewTrainingFromReplay: 新训练开始 ${picked.symbol}');
    } catch (e, stackTrace) {
      print('🔴 [BattleProvider] initializeNewTrainingFromReplay 异常: $e');
      print('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.loadFailedRetry,
      );
    }
  }

  /// 清空错误信息(供 UI 弹 SnackBar 后调用,避免重复弹)
  void clearErrorMessage() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  /// "换股"统一入口
  /// 根据当前 entryScenario 走不同分支:
  /// - directEntry / newTrainingFromReplay: 使用随机候选池
  /// - filteredEntry: 使用选股条件候选池
  Future<void> switchStock() async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, errorMessage: null);

    // 启动性能监控
    final perfMonitor = PerformanceMonitorService.instance;
    perfMonitor.startOperation('switchStock');

    try {
      switch (state.entryScenario) {
        case BattleEntryScenario.directEntry:
        case BattleEntryScenario.newTrainingFromReplay:
          await _switchFromRandomPool();
          break;
        case BattleEntryScenario.filteredEntry:
          await _switchFromFilteredPool();
          break;
      }
    } catch (e, stackTrace) {
      print('🔴 [BattleProvider] switchStock 异常: $e');
      print('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        errorMessage: '换股失败：$e',
      );
    } finally {
      // 结束性能监控并记录
      perfMonitor.endOperation('switchStock', metadata: {
        'symbol': state.currentSymbol,
        'scenario': state.entryScenario.name,
      });
    }
  }

  /// 场景1/3:从随机候选池换股
  Future<void> _switchFromRandomPool() async {
    final pool = StockCandidatePoolService.instance;
    final next = await pool.pickNext(excludeSymbol: state.currentSymbol);
    if (next == null) {
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: '暂无可训练股票',
      );
      return;
    }
    await _resetAndLoadNewStock(next);
  }

  /// 场景2:从选股条件候选池换股
  /// 严格按原 filterCriteria 重新筛选,不允许降级
  Future<void> _switchFromFilteredPool() async {
    final criteria = state.filterCriteria;
    if (criteria == null) {
      // 防御性:不允许静默降级
      throw StateError(
          '场景2换股缺少 filterCriteria,不允许降级为随机。当前 entryScenario=${state.entryScenario}');
    }

    final pool = StockCandidatePoolService.instance;
    var next = await pool.pickNext(excludeSymbol: state.currentSymbol);

    if (next == null) {
      // 候选池耗尽,尝试重新筛选
      print('🔵 [BattleProvider] 场景2换股:候选池耗尽,重新筛选');
      final fresh = await _refilterByCriteria(criteria);
      if (fresh.isEmpty) {
        // AC-012:无结果时保留当前股票 + 提示用户
        state = state.copyWith(
          isLoading: false,
          errorMessage: '当前条件下暂无更多可换股票,请调整选股条件',
        );
        return;
      }
      await pool.buildFromFilterResult(items: fresh, criteria: criteria);
      next = await pool.pickNext(excludeSymbol: state.currentSymbol);
      if (next == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: '当前条件下暂无更多可换股票',
        );
        return;
      }
    }

    await _resetAndLoadNewStock(next);
  }

  /// B3 修复：检查指定股票是否有足够的 K 线数据
  /// 仅查询数据，不更新 UI 状态
  Future<bool> _checkDataAvailable(String symbol, String marketCode) async {
    try {
      final klineRepo = KlineRepository();
      final data = await klineRepo.fetchKlineDataFromDbWithDateRange(
        symbol: symbol,
        period: 'day',
        startTime: DateTime(2015, 1, 1), // 任意起始时间，只需确认有数据
        endTime: DateTime.now(),
      );
      return data.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// 按选股条件重新筛选(供场景2换股耗尽时使用)
  Future<List<StockFilterResultModel>> _refilterByCriteria(
      BattleStockFilterCriteria criteria) async {
    final filterRepo = StockFilterRepository();
    final result = await filterRepo.filterStocks(
      condition: criteria.condition,
      startDate: criteria.timeRange?.startDate,
      endDate: criteria.timeRange?.endDate,
      subMarketCodes: criteria.subMarkets,
    );
    return result.items;
  }

  /// 重置交易状态并加载新股票
  /// 失败时自动从候选池移除该股票,并递归尝试下一只(深度限制 3)
  Future<void> _resetAndLoadNewStock(CandidateStock next,
      {int retryDepth = 0}) async {
    // B3 修复：设置 loading 状态，UI 显示"换股中..."
    state = state.copyWith(isLoading: true, errorMessage: null);

    // B6 修复：换股时清理旧股票的缓存，避免内存累积导致卡顿
    if (state.currentSymbol.isNotEmpty) {
      _indexCacheManager.clearCacheBySymbol(state.currentSymbol);
    }

    if (retryDepth >= 3) {
      print('🔴 [BattleProvider] _resetAndLoadNewStock: 连续 3 次加载失败,停止');
      StockCandidatePoolService.instance.markInvalid(next.symbol);
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: '暂无可训练股票',
      );
      return;
    }

    final pool = StockCandidatePoolService.instance;

    // B3 修复：先验证数据可用性，再切换 UI
    // 避免 UI 先显示新股票但数据加载失败，造成短暂"无数据"闪烁
    final hasData = await _checkDataAvailable(next.symbol, next.marketCode);
    if (!hasData) {
      print(
          '🔴 [BattleProvider] _resetAndLoadNewStock: ${next.symbol} 数据不可用,自动跳过');
      pool.markInvalid(next.symbol);
      final nextStock = await pool.pickNext(excludeSymbol: state.currentSymbol);
      if (nextStock == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: '暂无可训练股票',
        );
        return;
      }
      await _resetAndLoadNewStock(nextStock, retryDepth: retryDepth + 1);
      return;
    }

    // 数据可用，先切换 UI 状态
    state = state.copyWith(
      currentSymbol: next.symbol,
      currentSymbolName: next.symbolName ?? next.symbol,
      currentMarketCode: next.marketCode,
      tradePoints: const [],
      positionQuantity: 0.0,
      positionCost: 0.0,
      totalProfitLoss: 0.0,
      accountBalance: state.initialBalance,
      isFinalized: false,
      isReplayMode: false,
    );

    try {
      await initializeWithSymbol(
        symbol: next.symbol,
        name: next.symbolName,
        marketCode: next.marketCode,
      );
      // 检查数据是否有效
      if (!state.hasAvailableData) {
        print(
            '🔴 [BattleProvider] _resetAndLoadNewStock: ${next.symbol} 数据失效,自动跳过');
        pool.markInvalid(next.symbol);
        // 递归选下一只
        final nextStock =
            await pool.pickNext(excludeSymbol: state.currentSymbol);
        if (nextStock == null) {
          state = state.copyWith(
            isLoading: false,
            errorMessage: '暂无可训练股票',
          );
          return;
        }
        await _resetAndLoadNewStock(nextStock, retryDepth: retryDepth + 1);
      }
    } catch (e) {
      print('🔴 [BattleProvider] _resetAndLoadNewStock 异常: $e');
      pool.markInvalid(next.symbol);
      final nextStock = await pool.pickNext(excludeSymbol: state.currentSymbol);
      if (nextStock == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: '暂无可训练股票',
        );
        return;
      }
      await _resetAndLoadNewStock(nextStock, retryDepth: retryDepth + 1);
    }
  }

  Future<void> initializeRandom() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      print('🔵 [BattleProvider] initializeRandom: 开始随机选股');

      // 设置场景标识
      state = state.copyWith(entryScenario: BattleEntryScenario.directEntry);

      // 先构建候选池(容量下限 5)
      final pool = StockCandidatePoolService.instance;
      await pool.buildRandomPool(size: StockCandidatePoolService.minSize);

      if (pool.currentSize == 0) {
        print('🔴 [BattleProvider] initializeRandom: 候选池为空,无符合条件股票');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      // 从候选池中取第一只(随机)
      final candidate = await pool.pickNext();
      if (candidate == null) {
        print('🔴 [BattleProvider] initializeRandom: pickNext 返回 null');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      print(
          '🔵 [BattleProvider] initializeRandom: 选股结果: ${candidate.symbol} (候选池剩余 ${pool.currentSize})');

      await initializeWithSymbol(
        symbol: candidate.symbol,
        name: candidate.symbolName,
        marketCode: candidate.marketCode,
      );
      print('🔵 [BattleProvider] initializeRandom: 初始化完成');
    } catch (e, stackTrace) {
      print('🔴 [BattleProvider] initializeRandom 异常: $e');
      print('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.loadFailedRetry,
      );
    }
  }

  Future<void> loadReplayMode(int sessionId) async {
    state = state.copyWith(isLoading: true, isReplayMode: true);

    try {
      final dbService = DatabaseService.instance;
      final session = await dbService.trainingDao.getSession(sessionId);
      final trades = await dbService.trainingDao.getSessionTrades(sessionId);

      print('🔵 [loadReplayMode] sessionId=$sessionId');
      print('🔵 [loadReplayMode] trades count=${trades.length}');
      print(
          '🔵 [loadReplayMode] session: ${session?.symbol} ${session?.startDate} ~ ${session?.endDate}');

      if (session == null) {
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.recordNotFound,
        );
        return;
      }

      final startTime = session.startDate!.subtract(const Duration(days: 220));
      final endTime = session.endDate!.add(const Duration(days: 30));

      print('🔵 [loadReplayMode] 加载K线数据: $startTime ~ $endTime');

      List<KlineModel> klineData =
          await _repository.fetchKlineDataFromDbWithDateRange(
        symbol: session.symbol,
        period: 'day',
        startTime: startTime,
        endTime: endTime,
      );

      print('🔵 [loadReplayMode] 加载到K线数据: ${klineData.length} 条');

      if (klineData.isEmpty) {
        klineData = state.allKlineData;
        print('🔵 [loadReplayMode] K线数据为空，使用当前数据: ${klineData.length} 条');
      }

      print(
          '🔵 [loadReplayMode] K线数据日期范围: ${klineData.first.dateTime} ~ ${klineData.last.dateTime}');

      final tradePoints = <TradePoint>[];

      for (final trade in trades) {
        final tradeDateStr = trade.tradeDate ?? '';
        final tradeDate = DateTime.tryParse(tradeDateStr);
        if (tradeDate == null) {
          print('⚠️ [loadReplayMode] 无法解析交易日期: $tradeDateStr');
          continue;
        }

        final tradeIndex = klineData.indexWhere((k) {
          final kDate = k.dateTime;
          return kDate.year == tradeDate.year &&
              kDate.month == tradeDate.month &&
              kDate.day == tradeDate.day;
        });

        print(
            '🔵 [loadReplayMode] trade date=$tradeDate, found index=$tradeIndex');

        if (tradeIndex >= 0) {
          tradePoints.add(TradePoint(
            index: tradeIndex,
            price: trade.price ?? 0,
            isBuy: trade.type == AppStrings.tradeBuy,
            label: trade.type == AppStrings.tradeBuy
                ? AppStrings.tradeBuyLabel
                : AppStrings.tradeSellLabel,
            date: tradeDate,
            tradeId: trade.id,
            quantity: trade.quantity ?? 0,
          ));
        }
      }

      print('🔵 [loadReplayMode] 最终 tradePoints count=${tradePoints.length}');

      final computed = _precomputeIndicators(klineData);

      final trainingEndIndex = klineData.length - 1;

      state = state.copyWith(
        isLoading: false,
        currentDayIndex: trainingEndIndex,
        initialStartIndex: 0,
        visibleStartIndex:
            max(0, trainingEndIndex - state.visibleKlineCount + 1),
        allKlineData: klineData,
        precomputedVolumes: computed['volumes'] as List<VolumeData>,
        precomputedMacd: computed['macd'] as List<MacdData>,
        precomputedKdj: computed['kdj'] as List<KdjData>,
        precomputedRsi: computed['rsi'] as List<double>,
        precomputedBoll: computed['boll'] as List<BollData>,
        precomputedDmi: computed['dmi'] as List<DmiData>,
        precomputedCci: computed['cci'] as List<double>,
        precomputedWr: computed['wr'] as List<double>,
        precomputedObv: computed['obv'] as List<double>,
        precomputedDma: computed['dma'] as List<DmaData>,
        precomputedBbi: computed['bbi'] as List<double>,
        precomputedMa5: computed['ma5'] as List<double>,
        precomputedMa10: computed['ma10'] as List<double>,
        precomputedMa30: computed['ma30'] as List<double>,
        phase: TrainingPhase.closing,
        tradePoints: tradePoints,
        accountBalance: session.currentCapital,
        totalProfitLoss: session.totalProfit ?? 0,
        trainingDays: klineData.length,
      );

      print(
          '🔵 [loadReplayMode] 完成，state tradePoints count=${state.tradePoints.length}');
    } catch (e) {
      print('🔴 [loadReplayMode] 异常: $e');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.replayLoadFailed,
      );
    }
  }

  Future<int> saveTrainingRecordAndEnterReplay() async {
    final dbService = DatabaseService.instance;
    final now = DateTime.now();
    const defaultUserId = 1;

    final finalCapital = state.accountBalance + state.positionValue;
    final profitRate = state.initialBalance > 0
        ? (state.totalProfitLoss / state.initialBalance) * 100
        : 0.0;
    final winCount = _calculateWinCount();
    final winRate = state.tradePoints.isEmpty
        ? 0.0
        : winCount / state.tradePoints.length * 100;

    final endDate = state.allKlineData.isNotEmpty
        ? state.allKlineData[state.trainingEndIndex].dateTime
        : now;

    final sessionId = await dbService.trainingDao.createSession(
      TrainingSessionsCompanion.insert(
        userId: defaultUserId,
        symbol: state.currentSymbol,
        marketCode: state.currentMarketCode,
        period: 'day',
        startDate: state.trainingStartDate ??
            endDate.subtract(Duration(days: state.trainingDays)),
        endDate: endDate,
        status: 'completed',
        initialCapital: Value(state.initialBalance),
        currentCapital: Value(finalCapital),
        totalProfit: Value(state.totalProfitLoss),
        profitRate: Value(profitRate),
        tradeCount: Value(state.tradePoints.length),
        winCount: Value(winCount),
        winRate: Value(winRate),
        createdAt: Value(now),
      ),
    );

    for (final point in state.tradePoints) {
      final tradeDateStr = DateFormat('yyyy-MM-dd').format(point.date);
      await dbService.trainingDao.addTrade(
        TradesCompanion.insert(
          sessionId: sessionId,
          userId: defaultUserId,
          symbol: state.currentSymbol,
          marketCode: state.currentMarketCode,
          type: point.isBuy ? AppStrings.tradeBuy : AppStrings.tradeSell,
          price: point.price,
          quantity: point.quantity.toInt(),
          amount: point.price * point.quantity,
          tradeDate: tradeDateStr,
          createdAt: Value(now),
        ),
      );
      print(
          '🔵 [saveTrainingRecord] 保存交易: ${point.isBuy ? "买入" : "卖出"} $tradeDateStr price=${point.price}');
    }

    print('✅ [BattleProvider] 训练记录已保存: sessionId=$sessionId');

    TrainingNotifier.instance.notifyTrainingSaved();

    await loadReplayMode(sessionId);
    return sessionId;
  }

  int _calculateWinCount() {
    final buyPoints = state.tradePoints.where((p) => p.isBuy).toList();
    final sellPoints = state.tradePoints.where((p) => !p.isBuy).toList();

    if (sellPoints.isEmpty) return 0;

    int winCount = 0;
    int buyIndex = 0;

    for (final sell in sellPoints) {
      if (buyIndex < buyPoints.length) {
        final buy = buyPoints[buyIndex];
        if (sell.price > buy.price) {
          winCount++;
        }
        buyIndex++;
      }
    }

    return winCount;
  }

  Future<void> loadRetrainMode(int sessionId) async {
    state = state.copyWith(isReplayMode: false);

    final dbService = DatabaseService.instance;
    final session = await dbService.trainingDao.getSession(sessionId);

    if (session != null) {
      await initializeWithSymbol(
        symbol: session.symbol,
        name: session.symbol,
        marketCode: session.marketCode,
        startDate: session.startDate,
      );
    }
  }

  Future<_CandidateStock?> _findQualifiedStock() async {
    final dbService = DatabaseService.instance;
    final stockMaps =
        await dbService.klineDao.getSymbolsWithMinKlineData(minDays: 210);

    if (stockMaps.isEmpty) {
      return null;
    }

    final random = Random();
    final shuffled = List.of(stockMaps)..shuffle(random);

    for (int i = 0; i < shuffled.length && i < 3; i++) {
      final candidate = shuffled[i];
      final symbol = candidate['symbol'] ?? '';
      final marketCode = candidate['marketCode'] ?? '';

      final klineData = await dbService.klineDao.getKlineData(
        symbol,
        'day',
        limit: 220,
      );

      if (klineData.length >= 210) {
        return _CandidateStock(symbol: symbol, marketCode: marketCode);
      }
    }

    return null;
  }

  /// 预计算所有指标数据，确保与 K 线数据一一对应
  Map<String, dynamic> _precomputeIndicators(List<KlineModel> data) {
    final volumes = data
        .map((d) => VolumeData(volume: d.volume, isUp: d.close >= d.open))
        .toList();

    final closes = data.map((d) => d.close).toList();
    final ma5 = _computeFullMA(closes, 5);
    final ma10 = _computeFullMA(closes, 10);
    final ma30 = _computeFullMA(closes, 30);

    // 计算 MACD（完整数组，长度与 data 一致）
    final macdResult = IndicatorCalculator.calculateMACD(data);
    final macdData = List.generate(data.length, (i) {
      return MacdData(
        macd: macdResult.macd[i],
        diff: macdResult.dif[i],
        dea: macdResult.dea[i],
      );
    });

    // 计算 KDJ（完整数组，长度与 data 一致）
    final kdjResult = IndicatorCalculator.calculateKDJ(data);
    final kdjData = List.generate(data.length, (i) {
      return KdjData(
        k: kdjResult.k[i],
        d: kdjResult.d[i],
        j: kdjResult.j[i],
      );
    });

    // 计算 RSI（完整数组，长度与 data 一致）
    final rsiResult = IndicatorCalculator.calculateRSI(data);
    final rsiData = rsiResult.values;

    // 计算 BOLL（完整数组，长度与 data 一致）
    final bollResult = IndicatorCalculator.calculateBoll(data);
    final bollData = List.generate(data.length, (i) {
      return BollData(
        mb: bollResult.mb[i],
        up: bollResult.up[i],
        dn: bollResult.dn[i],
      );
    });

    // 计算 DMI（完整数组，长度与 data 一致）
    final dmiResult = IndicatorCalculator.calculateDMI(data);
    final dmiData = List.generate(data.length, (i) {
      return DmiData(
        plusDi: dmiResult.plusDI[i],
        minusDi: dmiResult.minusDI[i],
        adx: dmiResult.adx[i],
      );
    });

    // 计算 CCI（完整数组，长度与 data 一致）
    final cciResult = IndicatorCalculator.calculateCCI(data);
    final cciData = cciResult.values;

    // 计算 WR（完整数组，长度与 data 一致）
    final wrResult = IndicatorCalculator.calculateWR(data);
    final wrData = wrResult.values;

    // 计算 OBV（完整数组，长度与 data 一致）
    final obvResult = IndicatorCalculator.calculateOBV(data);
    final obvData = obvResult.values;

    // 计算 DMA（完整数组，长度与 data 一致）
    final dmaResult = IndicatorCalculator.calculateDMA(data);
    final dmaData = List.generate(data.length, (i) {
      return DmaData(
        dma: dmaResult.dma[i],
        ama: dmaResult.ama[i],
      );
    });

    // 计算 BBI（完整数组，长度与 data 一致）
    final bbiResult = IndicatorCalculator.calculateBBI(data);
    final bbiData = bbiResult.values;

    return {
      'volumes': volumes,
      'macd': macdData,
      'kdj': kdjData,
      'rsi': rsiData,
      'boll': bollData,
      'dmi': dmiData,
      'cci': cciData,
      'wr': wrData,
      'obv': obvData,
      'dma': dmaData,
      'bbi': bbiData,
      'ma5': ma5,
      'ma10': ma10,
      'ma30': ma30,
    };
  }

  /// 计算完整的 MA 数组，长度与数据一致
  List<double> _computeFullMA(List<double> data, int period) {
    final result = List<double>.filled(data.length, 0);
    for (int i = 0; i < data.length; i++) {
      int start = max(0, i - period + 1);
      double sum = 0;
      for (int j = start; j <= i; j++) {
        sum += data[j];
      }
      result[i] = sum / (i - start + 1);
    }
    return result;
  }

  Future<List<KlineModel>> _loadKlineData(
    String symbol,
    DateTime? startDate,
  ) async {
    final configService = TrainingConfigService(DatabaseService.instance);

    final trainingDays = await configService.getTrainingDays();
    final preloadDays = await configService.getPreloadDays();
    final indicatorPreloadDays = await configService.getIndicatorPreloadDays();
    final totalRequiredDays = await configService.getRequiredTradingDays();

    // 多查询 20 天，保证满足前端需求的天数
    final bufferDays = 20;

    DateTime dataStartTime;
    final dataEndTime = DateTime.now();

    // 估算日历天数：工作日 * 1.5（考虑周末和节假日）
    // 然后加上缓冲天数
    final estimatedCalendarDays = (totalRequiredDays * 1.5).ceil() + bufferDays;

    if (startDate != null) {
      // 从训练起始日期往前推算：预加载 + 指标前置 + 缓冲
      final totalPreloadDays = preloadDays + indicatorPreloadDays;
      final preloadCalendarDays = (totalPreloadDays * 1.5).ceil() + bufferDays;
      dataStartTime = startDate.subtract(Duration(days: preloadCalendarDays));
    } else {
      dataStartTime =
          dataEndTime.subtract(Duration(days: estimatedCalendarDays));
    }

    print('🔵 [BattleProvider] 数据加载计算:');
    print('  - 训练天数（工作日）: $trainingDays');
    print('  - 预加载天数（工作日）: $preloadDays');
    print('  - 指标前置天数（工作日）: $indicatorPreloadDays');
    print('  - 总交易日: $totalRequiredDays');
    print('  - 缓冲天数: $bufferDays');
    print('  - 估算日历天: $estimatedCalendarDays');
    print('  - 数据加载范围: $dataStartTime ~ $dataEndTime');

    List<KlineModel> data = await _repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStartTime,
      endTime: dataEndTime,
    );

    if (data.isEmpty) {
      print('🔴 [BattleProvider] 没有找到K线数据，尝试获取所有数据');
      data = await _repository.fetchKlineDataFromDb(
        symbol: symbol,
        period: 'day',
        limit: 10000,
      );

      if (data.isNotEmpty) {
        final firstDate =
            DateTime.fromMillisecondsSinceEpoch(data.first.timestamp);
        final availableDays = dataEndTime.difference(firstDate).inDays;
        print(
            '⚠️ [BattleProvider] 数据加载范围不足，可用: $availableDays 天，估算需求: $estimatedCalendarDays 天');
      }
    }

    return data;
  }

  Future<Map<String, dynamic>?> _loadDataForRange({
    required String symbol,
    required int visibleKlineCount,
    required DateTime visibleStart,
    required DateTime visibleEnd,
  }) async {
    final cacheService = IndicatorCacheService();
    final configService = TrainingConfigService(DatabaseService.instance);

    final cacheKey = '$symbol\_$visibleKlineCount';
    final cached = cacheService.get(cacheKey);

    if (cached != null &&
        !visibleStart.isBefore(cached.startDate) &&
        !visibleEnd.isAfter(cached.endDate)) {
      print('🔵 [BattleProvider] 缓存命中: $cacheKey');
      return {
        'klineData': cached.klineData,
        'indicators': cached.indicators,
      };
    }

    final indicatorPreloadDays = await configService.getIndicatorPreloadDays();
    final dataStart =
        visibleStart.subtract(Duration(days: indicatorPreloadDays));

    print('🔵 [BattleProvider] 按需加载: $dataStart ~ $visibleEnd');

    final extendedData = await _repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStart,
      endTime: visibleEnd,
    );

    if (extendedData.isEmpty) {
      return null;
    }

    final indicators = _precomputeAllIndicators(extendedData);

    final cache = IndicatorCache(
      cacheKey: cacheKey,
      dataLength: extendedData.length,
      startDate: dataStart,
      endDate: visibleEnd,
      klineData: extendedData,
      indicators: indicators,
      createdAt: DateTime.now(),
    );
    cacheService.put(cache);

    return {
      'klineData': extendedData,
      'indicators': indicators,
    };
  }

  Map<String, dynamic> _precomputeAllIndicators(List<KlineModel> data) {
    if (data.isEmpty) {
      return {
        'volumes': <VolumeData>[],
        'ma5': <double>[],
        'ma10': <double>[],
        'ma30': <double>[],
        'macd': <MacdData>[],
        'kdj': <KdjData>[],
        'rsi': <double>[],
        'boll': <BollData>[],
        'dmi': <DmiData>[],
        'cci': <double>[],
        'wr': <double>[],
        'obv': <double>[],
        'dma': <DmaData>[],
        'bbi': <double>[],
      };
    }

    final closes = data.map((d) => d.close).toList();
    final volumes = data
        .map((d) => VolumeData(volume: d.volume, isUp: d.close >= d.open))
        .toList();

    final ma5 = IndicatorCalculator.calculateSMA(closes, 5);
    final ma10 = IndicatorCalculator.calculateSMA(closes, 10);
    final ma30 = IndicatorCalculator.calculateSMA(closes, 30);

    final macdResult = IndicatorCalculator.calculateMACD(data);
    final macdData = <MacdData>[];
    for (int i = 0; i < macdResult.macd.length; i++) {
      macdData.add(MacdData(
        macd: macdResult.macd[i],
        diff: i < macdResult.dif.length ? macdResult.dif[i] : 0,
        dea: i < macdResult.dea.length ? macdResult.dea[i] : 0,
      ));
    }

    final kdjResult = IndicatorCalculator.calculateKDJ(data);
    final kdjData = <KdjData>[];
    for (int i = 0; i < kdjResult.k.length; i++) {
      kdjData.add(KdjData(
        k: kdjResult.k[i],
        d: kdjResult.d[i],
        j: kdjResult.j[i],
      ));
    }

    final rsiResult = IndicatorCalculator.calculateRSI(data);
    final bollResult = IndicatorCalculator.calculateBoll(data);
    final bollData = <BollData>[];
    for (int i = 0; i < bollResult.mb.length; i++) {
      bollData.add(BollData(
        mb: bollResult.mb[i],
        up: bollResult.up[i],
        dn: bollResult.dn[i],
      ));
    }

    final dmiResult = IndicatorCalculator.calculateDMI(data);
    final dmiData = <DmiData>[];
    for (int i = 0; i < dmiResult.plusDI.length; i++) {
      dmiData.add(DmiData(
        plusDi: dmiResult.plusDI[i],
        minusDi: dmiResult.minusDI[i],
        adx: dmiResult.adx[i],
      ));
    }

    final cciResult = IndicatorCalculator.calculateCCI(data);
    final wrResult = IndicatorCalculator.calculateWR(data);
    final obvResult = IndicatorCalculator.calculateOBV(data);

    final dmaResult = IndicatorCalculator.calculateDMA(data);
    final dmaData = <DmaData>[];
    for (int i = 0; i < dmaResult.dma.length; i++) {
      dmaData.add(DmaData(
        dma: dmaResult.dma[i],
        ama: dmaResult.ama[i],
      ));
    }

    final bbiResult = IndicatorCalculator.calculateBBI(data);

    print(
        '🔵 [BattleProvider] 预计算指标: ma5[0..4]=[${ma5.take(5).toList()}], macd[0..4]=[${macdData.take(5).map((m) => m.macd).toList()}]');

    return {
      'volumes': volumes,
      'ma5': ma5,
      'ma10': ma10,
      'ma30': ma30,
      'macd': macdData,
      'kdj': kdjData,
      'rsi': rsiResult.values,
      'boll': bollData,
      'dmi': dmiData,
      'cci': cciResult.values,
      'wr': wrResult.values,
      'obv': obvResult.values,
      'dma': dmaData,
      'bbi': bbiResult.values,
    };
  }

  String _generateCacheKey(String symbol, int visibleKlineCount) {
    return '${symbol}_$visibleKlineCount';
  }

  bool _coversRange(
    IndicatorCache cache,
    DateTime requestStart,
    DateTime requestEnd,
  ) {
    return !requestStart.isBefore(cache.startDate) &&
        !requestEnd.isAfter(cache.endDate);
  }

  void _applyCachedData(IndicatorCache cache) {
    state = state.copyWith(
      allKlineData: cache.klineData,
      precomputedMa5: (cache.indicators['ma5'] as List<double>?) ?? [],
      precomputedMa10: (cache.indicators['ma10'] as List<double>?) ?? [],
      precomputedMa30: (cache.indicators['ma30'] as List<double>?) ?? [],
    );
  }

  /// 生成随机训练起始索引（换股时使用）
  /// 确保有足够的历史数据和训练空间
  int _generateRandomStartIndex(List<KlineModel> data) {
    if (data.isEmpty) return 0;

    final minRequiredDays =
        BattleConfig.defaultHistoryDays + BattleConfig.defaultTrainingDays;
    if (data.length < minRequiredDays) {
      return data.length ~/ 2;
    }

    // 在有效范围内随机选择起始索引
    final minIndex = BattleConfig.defaultHistoryDays;
    final maxIndex = data.length - BattleConfig.defaultTrainingDays;

    // 使用固定种子生成可预测的随机数，基于当前时间
    final seed = DateTime.now().millisecondsSinceEpoch;
    final random = Random(seed);

    return minIndex + random.nextInt(maxIndex - minIndex + 1);
  }

  int _findStartDayIndex(List<KlineModel> data, DateTime? targetDate) {
    if (data.isEmpty) return -1;

    if (targetDate == null) {
      // 如果没有指定日期，从数据的合适位置开始（确保有足够的历史数据和训练空间）
      final minRequiredDays =
          BattleConfig.defaultHistoryDays + BattleConfig.defaultTrainingDays;
      if (data.length >= minRequiredDays) {
        return BattleConfig.defaultHistoryDays;
      } else if (data.length > BattleConfig.defaultHistoryDays) {
        return BattleConfig.defaultHistoryDays;
      } else {
        return data.length ~/ 2; // 数据不够时从中间开始
      }
    }

    // 查找目标日期
    for (int i = 0; i < data.length; i++) {
      final klineDate = DateTime.fromMillisecondsSinceEpoch(data[i].timestamp);
      if (klineDate.year == targetDate.year &&
          klineDate.month == targetDate.month &&
          klineDate.day == targetDate.day) {
        return i;
      }
    }

    // 如果找不到精确日期，找第一个大于目标日期的
    for (int i = 0; i < data.length; i++) {
      final klineDate = DateTime.fromMillisecondsSinceEpoch(data[i].timestamp);
      if (klineDate.isAfter(targetDate) ||
          klineDate.isAtSameMomentAs(targetDate)) {
        return i;
      }
    }

    return data.isNotEmpty ? data.length - 1 : -1;
  }

  void nextDay() {
    if (state.currentDayIndex >= state.trainingEndIndex) {
      print(
          '🔵 [BattleProvider] 到达训练终点，不再推进: currentDayIndex=${state.currentDayIndex}, trainingEndIndex=${state.trainingEndIndex}');
      return;
    }

    if (state.currentDayIndex >= state.allKlineData.length - 1) {
      return;
    }

    final newIndex = state.currentDayIndex + 1;
    state = state.copyWith(
      currentDayIndex: newIndex,
      phase: TrainingPhase.closing,
      visibleStartIndex: max(0, newIndex - state.visibleKlineCount + 1),
    );
    // 异步更新上证振幅
    Future.microtask(() => _updateShanghaiAmplitude());
  }

  void setPhase(TrainingPhase phase) {
    state = state.copyWith(phase: phase);
    // 异步更新上证振幅
    Future.microtask(() => _updateShanghaiAmplitude());
  }

  void handleNextStep() {
    if (state.isReplayMode) {
      if (state.phase == TrainingPhase.opening) {
        setPhase(TrainingPhase.closing);
      } else {
        if (state.currentDayIndex < state.allKlineData.length - 1) {
          nextDay();
          setPhase(TrainingPhase.opening);
        }
      }
      return;
    }

    if (state.currentDayIndex == state.trainingEndIndex &&
        state.phase == TrainingPhase.closing) {
      _handleTrainingEnd();
      return;
    }

    if (state.isTrainingComplete) {
      print(
          '🔵 [BattleProvider] 训练已完成，不再推进: currentDayIndex=${state.currentDayIndex}, trainingEndIndex=${state.trainingEndIndex}');
      return;
    }

    if (state.phase == TrainingPhase.opening) {
      setPhase(TrainingPhase.closing);
    } else {
      if (state.currentDayIndex < state.allKlineData.length - 1) {
        nextDay();
        setPhase(TrainingPhase.opening);
      }
    }
  }

  void _handleTrainingEnd() async {
    print('🔵 [BattleProvider] 开始处理训练结束，持仓数量: ${state.positionQuantity}');
    if (state.positionQuantity > 0) {
      await _executeAutoLiquidation();
      print('🔵 [BattleProvider] 清算完成，当前交易点数: ${state.tradePoints.length}');
    } else {
      print('🔵 [BattleProvider] 没有持仓，跳过清算');
    }
    print('🔵 [BattleProvider] 训练完成，触发最终状态更新');
    state = state.copyWith(
      phase: TrainingPhase.closing,
      isFinalized: true,
    );
  }

  Future<void> _executeAutoLiquidation() async {
    final klineData = state.allKlineData;
    final liquidationIndex = state.trainingEndIndex;

    print(
        '🔵 [BattleProvider] 开始自动清算，清算索引: $liquidationIndex, 总K线数: ${klineData.length}');

    if (liquidationIndex < 0 || liquidationIndex >= klineData.length) {
      print('⚠️ [BattleProvider] 清算日索引无效: $liquidationIndex');
      return;
    }

    final liquidationPrice = klineData[liquidationIndex].close;
    print('🔵 [BattleProvider] 清算价格: $liquidationPrice');

    await _liquidateAllPositions(liquidationPrice, liquidationIndex);

    print(
        '✅ [BattleProvider] 自动清算完成: 收盘价=$liquidationPrice, 索引=$liquidationIndex');
  }

  Future<void> _liquidateAllPositions(double price, int index) async {
    final quantity = state.positionQuantity;
    if (quantity <= 0) return;

    final sellRevenue = price * quantity;
    final profit = sellRevenue - state.positionCost;

    print(
        '🔵 [BattleProvider] 准备清算: 数量=$quantity, 成本=${state.positionCost}, 营收=$sellRevenue, 利润=$profit');

    // 先更新财务数据
    state = state.copyWith(
      accountBalance: state.accountBalance + sellRevenue,
      positionQuantity: 0,
      positionCost: 0,
      totalProfitLoss: state.totalProfitLoss + profit,
    );

    final liquidationTrade = TradePoint(
      index: index,
      price: price,
      isBuy: false,
      label: '${AppStrings.tradeSellLabel}清算',
      date: state.allKlineData[index].dateTime,
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    // 更新交易记录
    final newTradePoints = [...state.tradePoints, liquidationTrade];
    state = state.copyWith(
      tradePoints: newTradePoints,
    );

    // 调整可见范围，确保最后一天（清算日）可见
    final newVisibleStartIndex = max(0, index - state.visibleKlineCount + 1);
    state = state.copyWith(
      visibleStartIndex: newVisibleStartIndex,
    );

    print(
        '✅ [BattleProvider] 清算交易记录已添加: 价格=$price, 数量=$quantity, 利润=$profit, 总交易数=${newTradePoints.length}');
    print('✅ [BattleProvider] 可见起始索引调整为: $newVisibleStartIndex, 当前天索引: $index');
  }

  void previousDay() {
    if (state.currentDayIndex <= state.historyDays) {
      return;
    }

    final newIndex = state.currentDayIndex - 1;
    state = state.copyWith(
      currentDayIndex: newIndex,
      phase: TrainingPhase.opening,
      visibleStartIndex: max(0, newIndex - state.visibleKlineCount + 1),
    );
    _updateShanghaiAmplitude();
  }

  Future<void> buy(double price, double quantity) async {
    if (state.isReplayMode) return;
    if (quantity <= 0) return;

    // 验证是否有足够余额
    final cost = price * quantity;
    if (cost > state.accountBalance) {
      print(
          '🔴 [BattleProvider] buy: 余额不足，需要 $cost，可用 ${state.accountBalance}');
      return;
    }

    // 直接使用用户指定的数量，不再重新计算
    final newTradePoint = TradePoint(
      index: state.currentDayIndex,
      price: price,
      isBuy: true,
      label:
          '${AppStrings.tradeBuyLabel}${state.tradePoints.where((t) => t.isBuy).length + 1}',
      date: state.currentKline?.dateTime ?? DateTime.now(),
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    // 计算新的持仓总成本
    final newPositionCost = state.positionCost + cost;
    final newPositionQuantity = state.positionQuantity + quantity;

    print('🔵 [BattleProvider] buy: 价格=$price, 数量=$quantity, 成本=$cost');
    print(
        '🔵 [BattleProvider] buy: 新持仓数量=$newPositionQuantity, 新总成本=$newPositionCost');
    print(
        '🔵 [BattleProvider] buy: 平均成本=${newPositionQuantity > 0 ? newPositionCost / newPositionQuantity : 0}');

    state = state.copyWith(
      accountBalance: state.accountBalance - cost,
      positionQuantity: newPositionQuantity,
      positionCost: newPositionCost,
      tradePoints: [...state.tradePoints, newTradePoint],
    );
  }

  Future<void> sell(double price, double quantity) async {
    if (state.isReplayMode || !state.hasPosition) return;
    if (quantity <= 0) return;
    if (quantity > state.positionQuantity) {
      print(
          '🔴 [BattleProvider] sell: 卖出数量超过持仓，想要卖出 $quantity，持仓 ${state.positionQuantity}');
      return;
    }

    // 计算卖出收入和对应成本
    final sellRevenue = price * quantity;
    final sellCostRatio = quantity / state.positionQuantity;
    final sellCost = state.positionCost * sellCostRatio;
    final profit = sellRevenue - sellCost;

    // 计算新的持仓数量和总成本
    final newPositionQuantity = state.positionQuantity - quantity;
    final newPositionCost =
        newPositionQuantity > 0 ? state.positionCost - sellCost : 0.0;

    final newTradePoint = TradePoint(
      index: state.currentDayIndex,
      price: price,
      isBuy: false,
      label:
          '${AppStrings.tradeSellLabel}${state.tradePoints.where((t) => !t.isBuy).length + 1}',
      date: state.currentKline?.dateTime ?? DateTime.now(),
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    print('🔵 [BattleProvider] sell: 价格=$price, 数量=$quantity, 收入=$sellRevenue');
    print('🔵 [BattleProvider] sell: 卖出成本=$sellCost, 利润=$profit');
    print(
        '🔵 [BattleProvider] sell: 新持仓数量=$newPositionQuantity, 新总成本=$newPositionCost');

    state = state.copyWith(
      accountBalance: state.accountBalance + sellRevenue,
      positionQuantity: newPositionQuantity,
      positionCost: newPositionCost,
      totalProfitLoss: state.totalProfitLoss + profit,
      tradePoints: [...state.tradePoints, newTradePoint],
    );
  }

  bool zoomIn() {
    final newCount = (state.visibleKlineCount / BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    if (newCount <= BattleConfig.minVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(state.lastZoomBoundaryTime);
      if (shouldAlert) {
        state = state.copyWith(
          visibleKlineCount: BattleConfig.minVisibleKlineCount,
          lastZoomBoundaryTime: DateTime.now(),
        );
      } else {
        state = state.copyWith(
            visibleKlineCount: BattleConfig.minVisibleKlineCount);
      }
      return shouldAlert;
    }

    final newStart = max(0, state.currentDayIndex - newCount + 1);
    state = state.copyWith(
      visibleKlineCount: newCount.clamp(1, state.currentDayIndex + 1),
      visibleStartIndex: newStart,
    );
    return false;
  }

  bool zoomOut() {
    final newCount = (state.visibleKlineCount * BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    if (newCount >= BattleConfig.maxVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(state.lastZoomBoundaryTime);
      if (shouldAlert) {
        state = state.copyWith(
          visibleKlineCount: BattleConfig.maxVisibleKlineCount,
          lastZoomBoundaryTime: DateTime.now(),
        );
      } else {
        state = state.copyWith(
            visibleKlineCount: BattleConfig.maxVisibleKlineCount);
      }
      return shouldAlert;
    }

    final newStart = max(0, state.currentDayIndex - newCount + 1);
    state = state.copyWith(
      visibleKlineCount: newCount.clamp(1, state.currentDayIndex + 1),
      visibleStartIndex: newStart,
    );
    return false;
  }

  bool slideLeft() {
    final leftBoundary = state.initialStartIndex - state.visibleKlineCount;
    final newStart = state.visibleStartIndex - BattleConfig.slideStepCount;

    if (newStart <= leftBoundary) {
      final shouldAlert = _shouldShowBoundaryAlert(state.lastLeftBoundaryTime);
      if (shouldAlert) {
        state = state.copyWith(
          visibleStartIndex: leftBoundary,
          lastLeftBoundaryTime: DateTime.now(),
        );
      } else {
        state = state.copyWith(visibleStartIndex: leftBoundary);
      }
      return shouldAlert;
    }

    state = state.copyWith(visibleStartIndex: newStart);
    return false;
  }

  bool slideRight() {
    final maxStart = (state.currentDayIndex + 1 - state.visibleKlineCount)
        .clamp(0, state.currentDayIndex);
    final newStart = state.visibleStartIndex + BattleConfig.slideStepCount;

    if (newStart >= maxStart) {
      final shouldAlert = _shouldShowBoundaryAlert(state.lastRightBoundaryTime);
      if (shouldAlert) {
        state = state.copyWith(
          visibleStartIndex: maxStart,
          lastRightBoundaryTime: DateTime.now(),
        );
      } else {
        state = state.copyWith(visibleStartIndex: maxStart);
      }
      return shouldAlert;
    }

    state = state.copyWith(visibleStartIndex: newStart);
    return false;
  }

  bool _shouldShowBoundaryAlert(DateTime? lastTime) {
    if (lastTime == null) return true;
    final diff = DateTime.now().difference(lastTime).inSeconds;
    return diff >= BattleConfig.boundaryDebounceSeconds;
  }

  void updateTopIndicator(String indicator) {
    state = state.copyWith(selectedTopIndicator: indicator);
  }

  void updateBottomIndicator(String indicator) {
    state = state.copyWith(selectedBottomIndicator: indicator);
  }

  void updatePeriod(String period) {
    state = state.copyWith(selectedPeriod: period);
  }

  void reset() {
    state = const BattleState();
  }

  List<KlineData> get displayKlineData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.allKlineData
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .map((e) => KlineData(
              date: e.dateTime,
              open: e.open,
              high: e.high,
              low: e.low,
              close: e.close,
              volume: e.volume,
            ))
        .toList();
  }

  List<TradePoint> get visibleTradePoints {
    if (state.tradePoints.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.tradePoints
        .where((point) =>
            point.index >= startIndex &&
            point.index < startIndex + state.visibleKlineCount)
        .map((point) => TradePoint(
              index: point.index - startIndex,
              price: point.price,
              isBuy: point.isBuy,
              label: point.label,
              date: point.date,
              tradeId: point.tradeId,
              quantity: point.quantity,
            ))
        .toList();
  }

  List<MacdData> get displayMacdData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedMacd
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<VolumeData> get displayVolumes {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedVolumes
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get ma5Data {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedMa5
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get ma10Data {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedMa10
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get ma30Data {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedMa30
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<KdjData> get displayKdjData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedKdj
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get displayRsiData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedRsi
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<BollData> get displayBollData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedBoll
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<DmiData> get displayDmiData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedDmi
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get displayCciData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedCci
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get displayWrData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedWr
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get displayObvData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedObv
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<DmaData> get displayDmaData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedDma
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  List<double> get displayBbiData {
    if (state.allKlineData.isEmpty) return [];

    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);

    return state.precomputedBbi
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  Future<double?> _fetchShanghaiAmplitude(
      List<KlineModel> klineData, int dayIndex) async {
    if (dayIndex < 0 || dayIndex >= klineData.length) {
      return null;
    }

    final currentDate = klineData[dayIndex].dateTime;
    final phase = state.phase;

    try {
      // B5-v3 修复：使用 getShanghaiIndexAmplitude 并传入 dataVersion
      // 确保股票切换时缓存正确失效
      final amplitude = await _indexCacheManager.getShanghaiIndexAmplitude(
        currentDate,
        phase: phase == TrainingPhase.opening ? 'opening' : 'closing',
        dataVersion: state.currentSymbol, // 股票切换时强制重新计算
      );
      return amplitude;
    } catch (e) {
      print('⚠️ [BattleProvider] 获取上证综指振幅失败: $e');
      return null;
    }
  }

  Future<void> _updateShanghaiAmplitude() async {
    print(
        '🔍 [BattleProvider] _updateShanghaiAmplitude 开始, currentDayIndex=${state.currentDayIndex}');
    final amplitude = await _fetchShanghaiAmplitude(
        state.allKlineData, state.currentDayIndex);
    print(
        '🔍 [BattleProvider] _updateShanghaiAmplitude 完成, amplitude=$amplitude%');
    state = state.copyWith(shanghaiAmplitude: amplitude);
  }

  Future<void> _preloadShanghaiIndexData(List<KlineModel> klineData) async {
    if (klineData.isEmpty) return;

    print('📊 [BattleProvider] 开始预加载上证指数数据...');

    final startDate = klineData.first.dateTime;
    final endDate = klineData.last.dateTime;

    await _indexCacheManager.preloadIndexData(
      '000001.XSHG',
      'day',
      startDate,
      endDate,
      onProgress: (loaded, total) {
        if (loaded == total) {
          print('📊 [BattleProvider] 上证指数预加载完成: $loaded/$total 条');
        }
      },
    );

    print(
        '📊 [BattleProvider] 上证指数预加载统计: ${_indexCacheManager.getCacheStats()}');
  }
}

class _CandidateStock {
  final String symbol;
  final String marketCode;
  const _CandidateStock({required this.symbol, required this.marketCode});
}
