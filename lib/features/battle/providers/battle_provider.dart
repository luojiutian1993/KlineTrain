// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:async';
import 'dart:math';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:kline_trainer/data/cache/replay_cache.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:intl/intl.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'package:kline_trainer/shared/utils/debug_log_manager.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/services/training_config_service.dart';
import 'package:kline_trainer/features/battle/services/indicator_cache_service.dart';
import 'package:kline_trainer/data/services/trading_day_calculator.dart';
import 'package:kline_trainer/data/services/data_sufficiency_checker.dart';
import 'package:kline_trainer/data/services/stock_selector.dart';
import 'package:kline_trainer/data/repositories/index_data_cache_manager.dart';
import 'package:kline_trainer/data/repositories/stock_filter_repository.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/providers/asset_summary_provider.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';
import 'package:kline_trainer/features/battle/services/performance_monitor_service.dart';
import 'package:kline_trainer/features/battle/services/random_start_date_calculator.dart';
import 'package:kline_trainer/shared/constants/app_strings.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/shared/notifiers/training_notifier.dart';
import 'package:kline_trainer/providers/auth_provider.dart';
import 'battle_data_processor.dart';
import 'battle_view_controller.dart';
import 'battle_trading_service.dart';
import 'battle_navigation.dart';
import 'battle_initializer.dart';
import 'battle_replay_service.dart';
import 'package:kline_trainer/features/battle/services/condition_order_checker.dart';
import 'package:kline_trainer/features/battle/models/grid_execution_result.dart';
import 'package:kline_trainer/features/battle/services/period_aggregator_cache.dart';
import 'package:kline_trainer/features/battle/services/period_kline_builder.dart';

part 'battle_provider.g.dart';

@riverpod
class Battle extends _$Battle {
  // 字段改为 late final，允许子类按需懒初始化
  // 修复：测试桩 Battle 子类在父类构造时不会触发 KlineRepository → dotenv
  late final KlineRepository _repository = KlineRepository();
  late final TradingDayCalculator _tradingDayCalculator;
  late final DataSufficiencyChecker _sufficiencyChecker;
  late final StockSelector _stockSelector;
  late final IndexDataCacheManager _indexCacheManager;
  late final IndicatorCacheService _indicatorCacheService;
  late final BattleDataProcessor _dataProcessor;
  late final BattleViewController _viewController;
  late final BattleTradingService _tradingService;
  late final BattleNavigation _navigation;
  late final BattleInitializer _initializer;
  late final BattleReplayService _replayService;
  late final ConditionOrderChecker _conditionOrderChecker;

  /// [REQ-055] 多周期K线聚合缓存
  late final PeriodAggregatorCache _periodCache;
  late final PeriodKlineBuilder _periodBuilder;

  /// [性能优化] displayKlineState 缓存
  /// 避免每次访问都重新计算所有指标
  DisplayKlineState? _cachedDisplayKlineState;
  int? _cachedCurrentDayIndex;
  int? _cachedVisibleStartIndex;
  int? _cachedVisibleKlineCount;
  KlineTimeframe? _cachedTimeframe;
  int? _cachedTradePointsHash;
  String? _cachedSymbol;

  /// [性能优化] 清除 displayKlineState 缓存
  void _clearDisplayKlineStateCache() {
    _cachedDisplayKlineState = null;
    _cachedCurrentDayIndex = null;
    _cachedVisibleStartIndex = null;
    _cachedVisibleKlineCount = null;
    _cachedTimeframe = null;
    _cachedTradePointsHash = null;
    _cachedSymbol = null;
  }

  /// 当前训练会话 ID（[REQ-054] 用于条件单绑定）
  /// - 新训练开始时立即创建 active training_sessions 记录
  /// - 复盘模式时直接使用传入的 sessionId
  int _currentSessionId = 0;

  /// 当前用户 ID
  /// 默认用户为 1（与 BattleTradingService._executeSaveTrainingRecord 一致）
  int _currentUserId = 1;

  /// 获取当前 sessionId（供条件单 Notifier 使用）
  int get currentSessionId => _currentSessionId;

  /// 获取当前 userId
  int get currentUserId => _currentUserId;

  /// [REQ-054] 确保当前有一个 active training_session
  ///
  /// 场景：
  /// - 训练开始时（initialize*），session 还未创建 → 立即创建占位 active 记录
  /// - 复盘时（loadReplayMode），sessionId 已存在 → 直接返回
  ///
  /// 该方法会更新 `_currentSessionId` 和 `state.currentSessionId`。
  Future<int> ensureActiveSession() async {
    if (_currentSessionId != 0) {
      return _currentSessionId;
    }
    if (state.isReplayMode) {
      // 复盘模式不应进入条件单创建
      return 0;
    }

    try {
      final dbService = DatabaseService.instance;
      final sessionId = await dbService.trainingDao.createSession(
        TrainingSessionsCompanion.insert(
          userId: _currentUserId,
          symbol: state.currentSymbol,
          marketCode:
              state.currentMarketCode.isEmpty ? 'SH' : state.currentMarketCode,
          period: 'day',
          startDate: state.trainingStartDate ?? DateTime.now(),
          endDate: state.trainingStartDate ?? DateTime.now(),
          status: 'active',
        ),
      );
      _currentSessionId = sessionId;
      state = state.copyWith(currentSessionId: sessionId);
      return sessionId;
    } catch (e) {
      logService.debug('🔴 [BattleProvider] ensureActiveSession 异常: $e');
      return 0;
    }
  }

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
    _dataProcessor = BattleDataProcessor();
    _viewController = BattleViewController();
    _tradingService = BattleTradingService();
    _navigation = BattleNavigation();
    _initializer = BattleInitializer();
    _replayService = BattleReplayService();
    // [REQ-054] 初始化条件单监控引擎
    _conditionOrderChecker = ConditionOrderChecker(
      tradingService: _tradingService,
      db: DatabaseService.instance.db,
      userId: _currentUserId,
    );

    // [REQ-055] 初始化多周期聚合缓存和构建器
    _periodCache = PeriodAggregatorCache();
    _periodBuilder = PeriodKlineBuilder(_periodCache);
  }

  /// [REQ-056] Task-10: 初始化股票
  ///
  /// [randomStartDay]: 由 StockCandidatePoolService.pickRandomStartDate 计算的随机训练起始日。
  /// 传入时优先于原 computedInitialIndices 的默认逻辑，
  /// 用于实现"每次换股都是完全随机日期"的 AC-002。
  Future<void> initializeWithSymbol({
    required String symbol,
    String? name,
    String? marketCode,
    DateTime? startDate,
    // Task-10: 随机起始日（由 pickRandomStartDate 计算）
    DateTime? randomStartDay,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      logService.debug(
          '🔵 [BattleProvider] initializeWithSymbol: symbol=$symbol, startDate=$startDate');

      var klineData = await _dataProcessor.loadKlineData(symbol, startDate);
      var currentSymbol = symbol;
      var currentStartDate = startDate;

      // CR-004: 数据充足性检查标准 283 → 483 (3 段式数据加载)
      final totalRequiredDays = AppConstants.minKlineDataDays;

      var sufficiencyCheck = await _sufficiencyChecker.checkSufficiency(
        data: klineData,
        requiredTradingDays: totalRequiredDays,
      );

      if (!sufficiencyCheck.isSufficient) {
        logService.debug('⚠️ [BattleProvider] 当前股票数据不足，自动切换...');

        final stockSelection = await _stockSelector.selectSufficientStock(
          preferredStartDate: startDate,
          totalRequiredDays: totalRequiredDays,
        );

        if (stockSelection.symbol != null) {
          logService.debug(
              '✅ [BattleProvider] 已切换到数据充足的股票: ${stockSelection.symbol}');

          if (stockSelection.isAutoSelected) {
            logService.debug('ℹ️ [BattleProvider] 随机选择了数据充足的股票');
          } else {
            logService.debug(
                'ℹ️ [BattleProvider] 原股票数据不足，已自动切换到 ${stockSelection.symbol}');
          }

          currentSymbol = stockSelection.symbol!;
          klineData = stockSelection.data;
          sufficiencyCheck = stockSelection.sufficiencyCheck!;
          currentStartDate = stockSelection.isAutoSelected ? null : startDate;
        } else {
          logService.debug('🔴 [BattleProvider] 没有找到数据充足的股票');

          state = state.copyWith(
            isLoading: false,
            hasAvailableData: false,
            errorMessage: AppStrings.noDataInDatabase,
          );
          return;
        }
      }

      logService.debug(
          '🔵 [BattleProvider] initializeWithSymbol: klineData.length=${klineData.length}');
      logService
          .debug('🔵 [BattleProvider] 数据充足性: ${sufficiencyCheck.isSufficient}');

      if (klineData.isEmpty) {
        logService.debug('🔴 [BattleProvider] initializeWithSymbol: K线数据为空');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      // Task-10: 委托给 BattleInitializer 计算初始索引
      // CR-004: computeInitialIndices 的 defaultTrainingDays 应是训练周期(150)而非总数(483)
      // 因为 3 段式数据加载 = 33 预热(不展示) + 300 历史(可滑动) + 150 训练(用户步进)
      // 训练周期 150 不变
      // Task-10: randomStartDay 传入时优先于默认逻辑
      // 将 DateTime randomStartDay 转换为索引
      int? randomStartDayIndex;
      if (randomStartDay != null) {
        randomStartDayIndex = klineData.indexWhere((k) {
          final kDate = k.dateTime;
          return kDate.year == randomStartDay.year &&
              kDate.month == randomStartDay.month &&
              kDate.day == randomStartDay.day;
        });
        if (randomStartDayIndex < 0) randomStartDayIndex = null;
      }
      final initialIndices = _initializer.computeInitialIndices(
        klineData: klineData,
        defaultTrainingDays: BattleConfig.defaultTrainingDays,
        defaultHistoryDays: BattleConfig.defaultHistoryDays,
        visibleKlineCount: BattleConfig.defaultVisibleKlineCount,
        randomStartDay: randomStartDayIndex,
      );
      final startDayIndex = initialIndices.currentDayIndex;
      final trainingDays = initialIndices.trainingDays;
      logService.debug(
          '🔵 [BattleProvider] initializeWithSymbol: startDayIndex=$startDayIndex');

      // B4 修复：使用指标缓存，避免重复计算
      // 先查缓存，命中则跳过计算；未命中则计算并缓存
      final cache = await _indicatorCacheService.getOrCompute(
        symbol: currentSymbol,
        marketCode: marketCode ?? '',
        data: klineData,
        computeFn: _dataProcessor.precomputeIndicators,
      );
      final computed = cache.indicators;

      // 使用 BattleInitializer 计算的起始索引（固定值，确保训练周期为150天）
      logService.debug('🔍 [BattleProvider] 训练起始索引: $startDayIndex');

      // 确保visibleStartIndex有效
      final visibleStartIndex =
          (startDayIndex - BattleConfig.defaultVisibleKlineCount + 1)
              .clamp(0, startDayIndex);

      logService.debug(
          '🔵 [BattleProvider] initializeWithSymbol: trainingDays=$trainingDays, visibleStartIndex=$visibleStartIndex');

      // B5-v2+B2-v2 修复：恢复上证指数预加载
      // 预加载数据到 _dataCache，确保 calculateAmplitude 能找到 prevData 和 todayData
      // _needsReload 改为"被包含时不重载"避免重复全量加载
      await _preloadShanghaiIndexData(klineData);

      // 使用起始索引计算振幅（传入 currentSymbol 确保换股时缓存正确失效）
      final shanghaiAmplitude = await _fetchShanghaiAmplitude(
          klineData, startDayIndex, currentSymbol);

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
        currentDayIndex: startDayIndex.clamp(0, klineData.length - 1),
        initialStartIndex: startDayIndex.clamp(0, klineData.length - 1),
        visibleStartIndex: visibleStartIndex,
        trainingDays: trainingDays,
        phase: TrainingPhase.opening,
        isLoading: false,
        hasAvailableData: true,
        tradePoints: [],
        shanghaiAmplitude: shanghaiAmplitude,
        // B5-v3 修复：确保换股时上证周期与股票周期同步
        shanghaiIndexPeriod: '日K',
        // Task-10: 同步 usedSymbols、randomStartDate、poolRefreshTrigger
        usedSymbols: {...state.usedSymbols, currentSymbol},
        randomStartDate: randomStartDay,
        poolRefreshTrigger: state.poolRefreshTrigger,
      );
      logService.debug('🔵 [BattleProvider] initializeWithSymbol: 状态更新完成');
    } catch (e, stackTrace) {
      logService.debug('🔴 [BattleProvider] initializeWithSymbol 异常: $e');
      logService.debug('🔴 [BattleProvider] 堆栈: $stackTrace');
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

      logService.debug(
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
        logService.debug('🔴 [BattleProvider] initializeWithFilter: 筛选结果为空');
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
      logService.debug('🔴 [BattleProvider] initializeWithFilter 异常: $e');
      logService.debug('🔴 [BattleProvider] 堆栈: $stackTrace');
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
      logService
          .debug('🔵 [BattleProvider] initializeNewTrainingFromReplay: 开始新训练');

      // 委托给 BattleInitializer 计算新训练重置状态
      final reset = _initializer.computeNewTrainingReset(
        scenario: BattleEntryScenario.newTrainingFromReplay,
        initialBalance: state.initialBalance,
      );
      state = state.copyWith(
        entryScenario: reset.entryScenario,
        filterCriteria:
            reset.shouldClearFilterCriteria ? null : state.filterCriteria,
        isReplayMode: reset.isReplayMode,
        tradePoints: reset.tradePoints.cast(),
        positionQuantity: reset.positionQuantity,
        positionCost: reset.positionCost,
        totalProfitLoss: reset.totalProfitLoss,
        accountBalance: reset.accountBalance,
        isFinalized: reset.isFinalized,
      );

      // 清空旧候选池,重建随机池
      final pool = StockCandidatePoolService.instance;
      await pool.buildRandomPool(size: StockCandidatePoolService.minSize);

      if (pool.currentSize == 0) {
        logService.debug(
            '🔴 [BattleProvider] initializeNewTrainingFromReplay: 候选池为空');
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
      logService.debug(
          '🔵 [BattleProvider] initializeNewTrainingFromReplay: 新训练开始 ${picked.symbol}');
    } catch (e, stackTrace) {
      logService
          .debug('🔴 [BattleProvider] initializeNewTrainingFromReplay 异常: $e');
      logService.debug('🔴 [BattleProvider] 堆栈: $stackTrace');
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
    // [REQ-054] 换股前先清理旧条件单
    await _expireActiveConditionalOrders();

    // [REQ-055] 清空周期聚合缓存
    _periodCache.clear(state.currentSymbol);

    // [性能优化] 清空 displayKlineState 缓存
    _clearDisplayKlineStateCache();

    // 委托给 BattleInitializer 判断是否可以换股
    if (!_initializer.shouldSwitchStock(isLoading: state.isLoading)) return;
    state = state.copyWith(isLoading: true, errorMessage: null);

    // 启动性能监控
    final perfMonitor = PerformanceMonitorService.instance;
    perfMonitor.startOperation('switchStock');

    try {
      // 委托给 BattleInitializer 判断走哪个池
      if (_initializer.shouldSwitchFromFilteredPool(
        scenario: state.entryScenario,
      )) {
        await _switchFromFilteredPool();
      } else {
        await _switchFromRandomPool();
      }
    } catch (e, stackTrace) {
      logService.debug('🔴 [BattleProvider] switchStock 异常: $e');
      logService.debug('🔴 [BattleProvider] 堆栈: $stackTrace');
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

  /// 场景1/3:从随机候选池换股（Task-10 重构）
  ///
  /// AC-007: 异步补充池容量（unawaited，不阻塞主流程）
  /// AC-002: pickRandomStartDate 计算随机起始日
  /// AC-008: markUsed 跟踪已用股票
  Future<void> _switchFromRandomPool() async {
    final pool = StockCandidatePoolService.instance;

    // Task-10: 异步补充池容量到 15 只（AC-007）
    unawaited(pool.refillPool(targetSize: 15));

    final next = await pool.pickNext(excludeSymbol: state.currentSymbol);
    if (next == null) {
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: '暂无可训练股票',
      );
      return;
    }

    // Task-10: 标记已用（AC-008）
    pool.markUsed(next.symbol);

    // Task-10: 先加载数据，再在加载范围内计算随机起始日（避免日期不匹配）
    DateTime? randomStartDay;
    try {
      // 先加载数据（使用默认的483天范围）
      final klineData = await _dataProcessor.loadKlineData(next.symbol, null);

      // 在已加载的数据范围内计算随机起始日（AC-002）
      final calculator = RandomStartDateCalculator();
      randomStartDay = calculator.compute(
        klineData: klineData,
        minBufferDays: 33,
        trainingDays: BattleConfig.defaultTrainingDays,
      );

      logService.debug(
          '🔵 [BattleProvider] _switchFromRandomPool: ${next.symbol} 随机起始日=$randomStartDay (数据范围: ${klineData.first.dateTime} ~ ${klineData.last.dateTime})');
    } catch (e) {
      logService
          .debug('⚠️ [BattleProvider] _switchFromRandomPool: 计算随机起始日失败: $e');
      // 降级：不传 randomStartDay，使用默认逻辑
    }

    await _resetAndLoadNewStock(
      next,
      randomStartDay: randomStartDay,
    );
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
      logService.debug('🔵 [BattleProvider] 场景2换股:候选池耗尽,重新筛选');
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

  /// 重置交易状态并加载新股票（Task-10 重构）
  /// 失败时自动从候选池移除该股票,并递归尝试下一只(深度限制 3)
  /// [randomStartDay]: 随机起始日（由 pickRandomStartDate 计算，AC-002）
  Future<void> _resetAndLoadNewStock(
    CandidateStock next, {
    int retryDepth = 0,
    // Task-10: 随机起始日
    DateTime? randomStartDay,
  }) async {
    // B3 修复：设置 loading 状态，UI 显示"换股中..."
    state = state.copyWith(isLoading: true, errorMessage: null);

    // B6 修复：换股时清理旧股票的缓存，避免内存累积导致卡顿
    // B5-v3 修复：同时清理上证指数缓存，因为上证数据与股票日期范围相关
    if (state.currentSymbol.isNotEmpty) {
      logService
          .debug('🧹 [_resetAndLoadNewStock] 清理旧股票缓存: ${state.currentSymbol}');
      _indexCacheManager.clearCacheBySymbol(state.currentSymbol);
      logService.debug('🧹 [_resetAndLoadNewStock] 清理上证指数缓存...');
      _indexCacheManager.clearShanghaiIndexCache(); // 清理上证指数缓存
      logService.debug('🧹 [_resetAndLoadNewStock] 缓存清理完成');
    }

    if (retryDepth >= 3) {
      logService
          .debug('🔴 [BattleProvider] _resetAndLoadNewStock: 连续 3 次加载失败,停止');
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
      logService.debug(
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
    // [修复] 换股时保留账户余额和累计盈亏，只清空交易相关状态
    state = state.copyWith(
      currentSymbol: next.symbol,
      currentSymbolName: next.symbolName ?? next.symbol,
      currentMarketCode: next.marketCode,
      tradePoints: const [],
      positionQuantity: 0.0,
      positionCost: 0.0,
      // 移除这两行显式赋值，保留原值
      // totalProfitLoss: 0.0,  // [修复] 不重置，保留累计盈亏
      // accountBalance: state.initialBalance,  // [修复] 不重置，保留账户余额
      isFinalized: false,
      isReplayMode: false,
    );

    try {
      // Task-10: 传入 randomStartDay 控制训练起始日（AC-002）
      await initializeWithSymbol(
        symbol: next.symbol,
        name: next.symbolName,
        marketCode: next.marketCode,
        randomStartDay: randomStartDay,
      );
      // 检查数据是否有效
      if (!state.hasAvailableData) {
        logService.debug(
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
        await _resetAndLoadNewStock(nextStock,
            retryDepth: retryDepth + 1, randomStartDay: randomStartDay);
      }
    } catch (e) {
      logService.debug('🔴 [BattleProvider] _resetAndLoadNewStock 异常: $e');
      pool.markInvalid(next.symbol);
      final nextStock = await pool.pickNext(excludeSymbol: state.currentSymbol);
      if (nextStock == null) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: '暂无可训练股票',
        );
        return;
      }
      await _resetAndLoadNewStock(nextStock,
          retryDepth: retryDepth + 1, randomStartDay: randomStartDay);
    }
  }

  Future<void> initializeRandom() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      logService.debug('🔵 [BattleProvider] initializeRandom: 开始随机选股');

      // 设置场景标识
      state = state.copyWith(entryScenario: BattleEntryScenario.directEntry);

      // [修复] 加载上一笔训练的资产数据作为初始余额
      await _loadLastSessionBalance();

      // 先构建候选池(容量下限 5)
      final pool = StockCandidatePoolService.instance;
      await pool.buildRandomPool(size: StockCandidatePoolService.minSize);

      if (pool.currentSize == 0) {
        logService.debug('🔴 [BattleProvider] initializeRandom: 候选池为空,无符合条件股票');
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
        logService
            .debug('🔴 [BattleProvider] initializeRandom: pickNext 返回 null');
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.noDataInDatabase,
        );
        return;
      }

      logService.debug(
          '🔵 [BattleProvider] initializeRandom: 选股结果: ${candidate.symbol} (候选池剩余 ${pool.currentSize})');

      await initializeWithSymbol(
        symbol: candidate.symbol,
        name: candidate.symbolName,
        marketCode: candidate.marketCode,
      );
      logService.debug('🔵 [BattleProvider] initializeRandom: 初始化完成');
    } catch (e, stackTrace) {
      logService.debug('🔴 [BattleProvider] initializeRandom 异常: $e');
      logService.debug('🔴 [BattleProvider] 堆栈: $stackTrace');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.loadFailedRetry,
      );
    }
  }

  Future<void> loadReplayMode(int sessionId) async {
    // 委托给 BattleReplayService 判断是否应进入复盘模式
    if (!_replayService.shouldEnterReplayMode(sessionId: sessionId)) {
      logService.debug('🔴 [loadReplayMode] 无效的 sessionId: $sessionId');
      return;
    }
    state = state.copyWith(isLoading: true, isReplayMode: true);

    try {
      final cache = ReplayCache();
      final dbService = DatabaseService.instance;

      // 优先从缓存获取 session
      var session = cache.getSession(sessionId);
      if (session == null) {
        logService.debug('🔵 [loadReplayMode] session 未在缓存中，从数据库获取');
        session = await dbService.trainingDao.getSession(sessionId);
        if (session != null) {
          cache.addSession(session);
        }
      } else {
        logService.debug('🔵 [loadReplayMode] session 从缓存获取');
      }

      // 从缓存获取交易记录（按需加载）
      final trades = await cache.getTrades(sessionId);

      logService.debug('🔵 [loadReplayMode] sessionId=$sessionId');
      logService.debug('🔵 [loadReplayMode] trades count=${trades.length}');
      logService.debug(
          '🔵 [loadReplayMode] session: ${session?.symbol} ${session?.startDate} ~ ${session?.endDate}');

      if (session == null) {
        state = state.copyWith(
          isLoading: false,
          hasAvailableData: false,
          errorMessage: AppStrings.recordNotFound,
        );
        return;
      }

      // [REQ-054] 记录 sessionId / userId 供条件单 Notifier 使用
      _currentSessionId = sessionId;
      _currentUserId = session.userId;
      state = state.copyWith(
        currentSessionId: sessionId,
        currentUserId: session.userId,
      );

      // CR-004-Fix-Round3: 扩展数据缓冲
      // 旧值 220 天（日历日）≈ 150 交易日历史 + 150 训练 = 300 交易日
      // 问题：训练起点 foundIdx 约 150，max(defaultHistoryDays=300, foundIdx=150) = 300
      //       但数据只有 300 条，min(300, 299) = 299 → 把训练起点推到数据末尾
      //       导致复盘默认视图跳过整个训练周期、步长显示 1/150、S 标记不可见
      // 新值：使用 BattleConfig.defaultHistoryDays (300) 作为日历日 + 50% 周末节假日缓冲
      //       300 * 1.5 = 450 日历日 ≈ 300 交易日历史 + 150 训练 = 450 交易日
      //       此时 foundIdx 约 300，max(300, 300) = 300，正确对齐训练起点
      // CR-004-Fix-Round5: 加载 K 线数据的方式与实战一致
      // 修复前：基于 session.startDate - 450天 计算 startTime
      //   问题：session.startDate 是随机生成的错误日期，导致加载的 K 线数据与实战不同
      // 修复后：从数据库最新日期往前推 (defaultHistoryDays + defaultTrainingDays) 天
      final totalDataDays =
          BattleConfig.defaultHistoryDays + BattleConfig.defaultTrainingDays;
      final now = DateTime.now();
      final endTime = now;
      final startTime = now.subtract(Duration(days: totalDataDays + 60));

      DebugLogManager.log(
          DebugLogCategory.replayLoad, 'CR004-Fix-Round5: 加载K线数据方式修复');
      DebugLogManager.log(DebugLogCategory.replayLoad,
          '查询范围: $startTime ~ $endTime (总数据天数: $totalDataDays)');

      // 优先从 ReplayCache 获取K线数据
      var klineData = cache.getKline(session.symbol, startTime, endTime);
      if (klineData == null) {
        logService.debug('🔵 [loadReplayMode] K线数据未在缓存中，从数据库加载');
        klineData = await _repository.fetchKlineDataFromDbWithDateRange(
          symbol: session.symbol,
          period: 'day',
          startTime: startTime,
          endTime: endTime,
        );
        // 缓存到 ReplayCache
        cache.putKline(session.symbol, startTime, endTime, klineData);
      } else {
        logService
            .debug('🔵 [loadReplayMode] K线数据从缓存获取: ${klineData.length} 条');
      }

      logService.debug('🔵 [loadReplayMode] 加载到K线数据: ${klineData.length} 条');

      if (klineData.isEmpty) {
        klineData = state.allKlineData;
        logService
            .debug('🔵 [loadReplayMode] K线数据为空，使用当前数据: ${klineData.length} 条');
      }

      logService.debug(
          '🔵 [loadReplayMode] K线数据日期范围: ${klineData.first.dateTime} ~ ${klineData.last.dateTime}');

      final tradePoints = <TradePoint>[];

      for (final trade in trades) {
        final tradeDateStr = trade.tradeDate ?? '';
        final tradeDate = DateTime.tryParse(tradeDateStr);
        if (tradeDate == null) {
          logService.debug('⚠️ [loadReplayMode] 无法解析交易日期: $tradeDateStr');
          continue;
        }

        final tradeIndex = klineData.indexWhere((k) {
          final kDate = k.dateTime;
          return kDate.year == tradeDate.year &&
              kDate.month == tradeDate.month &&
              kDate.day == tradeDate.day;
        });

        logService.debug(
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

      logService.debug(
          '🔵 [loadReplayMode] 最终 tradePoints count=${tradePoints.length}');

      // 使用指标缓存服务，避免重复计算
      final indicatorCache = await _indicatorCacheService.getOrCompute(
        symbol: session.symbol,
        marketCode: session.marketCode,
        data: klineData,
        computeFn: _dataProcessor.precomputeIndicators,
      );
      final computed = indicatorCache.indicators;

      // CR-004-Fix-Round5: 使用 validatedStartIndex 计算复盘索引
      // 如果有保存的 initialStartIndex，使用它；否则基于 K 线数据实际长度计算
      int usedStartIndex;
      if (session.initialStartIndex != null &&
          session.initialStartIndex! < klineData.length) {
        usedStartIndex = session.initialStartIndex!;
        DebugLogManager.log(DebugLogCategory.replayLoad,
            '使用 session.initialStartIndex: $usedStartIndex');
      } else {
        usedStartIndex =
            max(0, klineData.length - BattleConfig.defaultTrainingDays);
        DebugLogManager.log(DebugLogCategory.replayLoad,
            '使用计算值 usedStartIndex: $usedStartIndex');
      }

      // CR-004-Fix: 用 computeReplayIndices 计算索引，确保 trainingDays 是配置值 (150)
      // 修复前: trainingDays: klineData.length，导致步长显示 klineData.length/klineData.length (~283)
      final replayIndices = _replayService.computeReplayIndices(
        klineData: klineData,
        startDate: session.startDate,
        visibleKlineCount: state.visibleKlineCount,
      );

      // CR-004-Fix-Round4: currentDayIndex 必须严格等于 trainingEndIndex
      // 修复前：currentDayIndex = klineData.length - 1（可能 != 训练周期最后一天）
      //   场景：K线数据 320 条（300 历史 + 150 训练但只查到 320），foundIdx=300
      //         trainingEndIndex = 300 + 150 - 1 = 449
      //         但 klineData.length - 1 = 319
      //         currentDayIndex (319) < trainingEndIndex (449)
      //         → 步长显示 (319 - 300 + 1) = 20/150（最后一天被裁切）
      // 修复后：currentDayIndex = min(foundIdx + trainingDays - 1, klineData.length - 1)
      //   确保指向训练周期最后一天（如果数据足够），否则取数据末尾
      final computedTrainingEndIndex =
          replayIndices.startDayIndex + replayIndices.trainingDays - 1;
      final clampedTrainingEndIndex =
          computedTrainingEndIndex < klineData.length
              ? computedTrainingEndIndex
              : klineData.length - 1;

      state = state.copyWith(
        isLoading: false,
        // [BUG-FIX] 添加 currentSymbol 和 currentSymbolName，确保复盘页面显示正确的股票信息
        currentSymbol: session.symbol,
        currentSymbolName:
            session.symbolName ?? session.symbol.split('.').first,
        currentMarketCode: session.marketCode,
        // CR-004-Fix-Round4: 严格指向训练周期最后一天
        currentDayIndex: clampedTrainingEndIndex,
        // CR-004-Fix: 用 computeReplayIndices 的 initialStartIndex，与 defaultHistoryDays 对齐
        // CR-004-Fix-Round5: 优先使用 usedStartIndex
        initialStartIndex: usedStartIndex,
        // CR-004-Fix-Round4: visibleStartIndex 来自 computeReplayIndices
        //   - 包含 50 天指标预热（修复 Bug#2：MACD 等指标最左侧横线）
        //   - 确保训练周期最后一天在可见窗口内
        visibleStartIndex: replayIndices.visibleStartIndex,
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
        // CR-004-Fix: 用配置值 (150) 替代 klineData.length
        trainingDays: replayIndices.trainingDays,
      );

      logService.debug(
          '🔵 [loadReplayMode] 完成，state tradePoints count=${state.tradePoints.length}');
    } catch (e) {
      logService.debug('🔴 [loadReplayMode] 异常: $e');
      state = state.copyWith(
        isLoading: false,
        hasAvailableData: false,
        errorMessage: AppStrings.replayLoadFailed,
      );
    }
  }

  /// 仅保存训练记录，不进入复盘页面
  /// 用于训练完成弹窗中点击"换股"按钮前保存记录
  Future<int> saveTrainingRecordOnly() async {
    logService.debug('🔵 [saveTrainingRecordOnly] 开始执行');

    final dbService = DatabaseService.instance;
    final now = DateTime.now();

    // 从 AuthProvider 获取当前用户
    final currentUser = ref.read(currentUserNotifierProvider);
    logService
        .debug('🔵 [saveTrainingRecordOnly] currentUser: ${currentUser?.dbId}');
    if (currentUser == null || currentUser.dbId == null) {
      logService.debug('🔴 [saveTrainingRecordOnly] 用户未登录，抛出异常');
      throw StateError('用户未登录，无法保存训练记录');
    }
    final userId = currentUser.dbId!;
    logService.debug('🔵 [saveTrainingRecordOnly] userId: $userId');

    // CR-004-Fix-Round2: 防御性补清算
    // 场景：_handleTrainingEnd 中止于 race condition (e.g. isReplayMode 误判)
    // 如果进入保存时 state.positionQuantity 仍 > 0 且非复盘模式,执行清算
    if (state.positionQuantity > 0 && !state.isReplayMode) {
      logService.debug(
          '⚠️ [saveTrainingRecordOnly] 检测到未清算持仓: ${state.positionQuantity} 股, 触发防御性补清算');
      await _executeAutoLiquidation();
      logService.debug(
          '✅ [saveTrainingRecordOnly] 防御性清算完成, tradePoint 总数: ${state.tradePoints.length}');
    }

    final finalCapital = state.accountBalance + state.positionValue;

    // 委托给 BattleReplayService 计算训练汇总
    final summary = _replayService.computeFinalSummaryUpdate(
      initialBalance: state.initialBalance,
      finalBalance: finalCapital,
      trades: state.tradePoints,
    );
    final profitRate = summary.profitRate * 100;
    final winCount = summary.winCount;
    final winRate = state.tradePoints.isEmpty
        ? 0.0
        : winCount / state.tradePoints.length * 100;

    final endDate = state.allKlineData.isNotEmpty
        ? state.allKlineData[state.trainingEndIndex].dateTime
        : now;

    // [REQ-054] 统计条件单使用情况
    final conditionOrders = await dbService.tradeDao.getSessionOrdersByType(
      state.currentSessionId,
      'grid',
    );
    final conditionOrderCount = conditionOrders.length;
    final conditionOrderTriggered =
        conditionOrders.where((o) => o.status == 'triggered').length;

    logService.debug(
        '🔵 [saveTrainingRecordOnly] 准备创建session: symbol=${state.currentSymbol}, symbolName=${state.currentSymbolName}');
    final sessionId = await dbService.trainingDao.createSession(
      TrainingSessionsCompanion.insert(
        userId: userId,
        symbol: state.currentSymbol,
        // [BUG-FIX] 保存股票名称到数据库，避免记录页面硬编码问题
        symbolName: Value(state.currentSymbolName),
        marketCode: state.currentMarketCode,
        period: 'day',
        // CR-004-Fix: 始终使用配置的训练周期天数 (150) 计算 startDate
        // 修复前：endDate.subtract(Duration(days: state.trainingDays))
        //   当 state.trainingStartDate=null 时，用 state.trainingDays (CR-004 前 = 283)
        //   导致 session.startDate 错位（训练开始日 - 133 天）
        startDate: state.trainingStartDate ??
            endDate.subtract(Duration(days: BattleConfig.defaultTrainingDays)),
        endDate: endDate,
        status: 'completed',
        initialCapital: Value(state.initialBalance),
        currentCapital: Value(finalCapital),
        totalProfit: Value(state.totalProfitLoss),
        profitRate: Value(profitRate),
        tradeCount: Value(state.tradePoints.length),
        winCount: Value(winCount),
        winRate: Value(winRate),
        // [REQ-054] 条件单统计
        conditionOrderCount: Value(conditionOrderCount),
        conditionOrderTriggered: Value(conditionOrderTriggered),
        createdAt: Value(now),
      ),
    );
    logService
        .debug('✅ [saveTrainingRecordOnly] session创建成功: sessionId=$sessionId');

    final tradeList = <Trade>[];
    logService.debug(
        '🔵 [saveTrainingRecordOnly] 开始保存交易记录: tradePoints.length=${state.tradePoints.length}');
    for (final point in state.tradePoints) {
      final tradeDateStr = DateFormat('yyyy-MM-dd').format(point.date);
      // CR-004-Fix-Round4: 清算 tradePoint 标记 triggerSource='system'
      // 修复 Bug#3：训练详情页"清算"标签
      // 修复 Bug#4：复盘/详情页区分"清算 S" 与"普通 S"
      // 判断标准：清算 tradePoint 的 label 包含"清算"字样（由 _liquidateAllPositions 创建）
      final isLiquidation = point.label.contains('清算');
      final triggerSourceValue = isLiquidation ? 'system' : 'manual';
      final tradeId = await dbService.trainingDao.addTrade(
        TradesCompanion.insert(
          sessionId: sessionId,
          userId: userId,
          symbol: state.currentSymbol,
          marketCode: state.currentMarketCode,
          type: point.isBuy ? AppStrings.tradeBuy : AppStrings.tradeSell,
          price: point.price,
          quantity: point.quantity.toInt(),
          amount: point.price * point.quantity,
          tradeDate: tradeDateStr,
          // CR-004-Fix-Round4: 写入 triggerSource 以区分清算/手动交易
          triggerSource: Value(triggerSourceValue),
          createdAt: Value(now),
        ),
      );

      tradeList.add(Trade(
        id: tradeId,
        sessionId: sessionId,
        userId: userId,
        symbol: state.currentSymbol,
        marketCode: state.currentMarketCode,
        type: point.isBuy ? AppStrings.tradeBuy : AppStrings.tradeSell,
        orderType: 'market',
        price: point.price,
        quantity: point.quantity.toInt(),
        amount: point.price * point.quantity,
        fee: 0.0,
        profit: 0.0,
        profitRate: 0.0,
        // CR-004-Fix-Round4: 同步 triggerSource 到内存 Trade
        triggerSource: triggerSourceValue,
        tradeDate: tradeDateStr,
        createdAt: now,
      ));

      logService.debug(
          '🔵 [saveTrainingRecordOnly] 保存交易: ${point.isBuy ? "买入" : "卖出"} $tradeDateStr price=${point.price}');
    }

    final trainingSession = TrainingSession(
      id: sessionId,
      userId: userId,
      symbol: state.currentSymbol,
      marketCode: state.currentMarketCode,
      period: 'day',
      startDate: state.trainingStartDate ??
          endDate.subtract(Duration(days: state.trainingDays)),
      endDate: endDate,
      status: 'completed',
      initialCapital: state.initialBalance,
      currentCapital: finalCapital,
      totalProfit: state.totalProfitLoss,
      profitRate: profitRate,
      tradeCount: state.tradePoints.length,
      winCount: winCount,
      winRate: winRate,
      maxDrawdown: 0.0,
      avgHoldDuration: 0,
      profitLossRatio: 0.0,
      conditionOrderCount: conditionOrderCount,
      conditionOrderTriggered: conditionOrderTriggered,
      duration: 0,
      createdAt: now,
      updatedAt: now,
    );

    final cache = ReplayCache();
    cache.addSession(trainingSession);
    cache.addTrades(sessionId, tradeList);

    logService.debug('✅ [BattleProvider] 训练记录已保存: sessionId=$sessionId');
    logService.debug('📦 [BattleProvider] 训练记录已同步到缓存');

    logService.debug('🔵 [saveTrainingRecordOnly] 通知 TrainingNotifier 刷新...');
    TrainingNotifier.instance.notifyTrainingSaved();
    logService.debug('🔵 [saveTrainingRecordOnly] TrainingNotifier 通知完成');

    // [修复] 通知资产摘要刷新，确保首页数据同步
    ref.read(assetSummaryProvider.notifier).refresh();

    logService.debug('✅ [saveTrainingRecordOnly] 返回 sessionId=$sessionId');
    return sessionId;
  }

  /// 保存训练记录并进入复盘页面
  Future<int> saveTrainingRecordAndEnterReplay() async {
    final sessionId = await saveTrainingRecordOnly();
    await loadReplayMode(sessionId);
    return sessionId;
  }

  Future<void> loadRetrainMode(int sessionId) async {
    // 委托给 BattleInitializer 计算 retrain 模式更新
    final retrainUpdate = _initializer.computeRetrainModeUpdate();
    state = state.copyWith(isReplayMode: retrainUpdate.isReplayMode);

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

  void nextDay() {
    final (newIndex, newStart, canProceed) = _navigation.nextDay(state);
    if (!canProceed) {
      logService.debug(
          '🔵 [BattleProvider] 到达训练终点，不再推进: currentDayIndex=${state.currentDayIndex}, trainingEndIndex=${state.trainingEndIndex}');
      return;
    }

    state = state.copyWith(
      currentDayIndex: newIndex,
      phase: TrainingPhase.closing,
      visibleStartIndex: newStart,
    );
    // 异步更新上证振幅
    Future.microtask(() => _updateShanghaiAmplitude());
    // [REQ-054] 异步检查条件单
    Future.microtask(() => _checkConditionalOrders());
  }

  // ────── [REQ-054] 条件单监控 ──────
  // _conditionOrderChecker 字段已统一在类顶部定义（line 62）

  /// [REQ-054] 在 nextDay 后检查并触发网格条件单
  ///
  /// 调用时机：仅在 closing 阶段触发（与现有 _updateShanghaiAmplitude 一致）
  /// 异步执行，不阻塞 nextDay 同步路径。
  Future<void> _checkConditionalOrders() async {
    if (state.isReplayMode) return;
    if (state.isFinalized) return;
    if (state.allKlineData.isEmpty) return;
    if (state.currentSessionId == 0) return;

    final klineModel = state.allKlineData[state.currentDayIndex];
    final newKline = KlineData(
      date: klineModel.dateTime,
      open: klineModel.open,
      high: klineModel.high,
      low: klineModel.low,
      close: klineModel.close,
      volume: klineModel.volume,
    );

    logService.debug('🔵 [BattleProvider] 检查条件单: day=${state.currentDayIndex}, '
        'high=${newKline.high.toStringAsFixed(2)}, low=${newKline.low.toStringAsFixed(2)}');

    // stateGetter/stateSetter 让监控引擎能读写最新 BattleState
    final summary = await _conditionOrderChecker.checkAll(
      stateGetter: () => state,
      stateSetter: (newState) => state = newState,
      newKline: newKline,
      currentDayIndex: state.currentDayIndex,
    );

    if (!summary.hasAny) return;

    logService.debug('🔵 [BattleProvider] 条件单检查完成: '
        '成功=${summary.successCount}档 / 失败=${summary.failedCount}档, '
        '买入=${summary.totalBuyQuantity}股 / 卖出=${summary.totalSellQuantity}股');

    // 刷新条件单状态（K线图叠加层/列表实时反映）
    await _refreshConditionalOrderState();

    // Toast 提示
    _showGridTriggerToast(summary);
  }

  Future<void> _refreshConditionalOrderState() async {
    // ConditionalOrderSheet 每次打开都从 DB 重新加载，
    // K线图叠加层监听 ConditionalOrderNotifier.state.levelsByOrderId，
    // TODO(REQ-054): 后续通过 Riverpod 全局 notifier 实现跨组件刷新
  }

  void _showGridTriggerToast(GridExecutionSummary summary) {
    // 需求 AC-CO-011/012：合并提示"网格触发：买入 X 股 + 卖出 Y 股 / 失败 Z 档"
    // 同时输出资产区域关键字段供核对
    logService.debug('🔵 [BattleProvider] 网格触发汇总: '
        '成功=${summary.successCount}档 / 失败=${summary.failedCount}档, '
        '买入=${summary.totalBuyQuantity}股 / 卖出=${summary.totalSellQuantity}股, '
        '当前资产: 余额=${state.accountBalance.toStringAsFixed(2)}, '
        '持仓=${state.positionQuantity.toStringAsFixed(2)}股, '
        '成本=${state.positionCost.toStringAsFixed(2)}');
  }

  void setPhase(TrainingPhase phase) {
    state = state.copyWith(phase: phase);
    // 异步更新上证振幅
    Future.microtask(() => _updateShanghaiAmplitude());
  }

  /// 处理下一步（CR-004-Fix-Round2: 修复 race condition）
  ///
  /// 修复历史：
  /// - v1.0: handleNextStep 同步调用 _handleTrainingEnd() 但不 await
  ///   导致 UI 立即 rebuild 显示 isTrainingComplete=true → Dialog
  ///   用户点击"查看复盘"时,清算 await 链可能未完成,tradePoint 丢失到 DB
  /// - v1.1: 改为 async,在 handleEnd 时 await _handleTrainingEnd()
  ///   保证清算 tradePoint 已添加到 state.tradePoints 后,UI 才 rebuild
  Future<void> handleNextStep() async {
    if (state.isReplayMode) {
      final (setClosing, nextDayAndOpen) =
          _navigation.handleReplayNextStep(state);
      if (setClosing) {
        setPhase(TrainingPhase.closing);
      } else if (nextDayAndOpen) {
        nextDay();
        setPhase(TrainingPhase.opening);
      }
      return;
    }

    final (handleEnd, nextDayFlag, setClosing) =
        _navigation.handleNextStep(state);
    DebugLogManager.log(DebugLogCategory.navigation,
        'handleEnd=$handleEnd, nextDayFlag=$nextDayFlag, setClosing=$setClosing');
    DebugLogManager.log(DebugLogCategory.navigation,
        'currentDayIndex=${state.currentDayIndex}, trainingEndIndex=${state.trainingEndIndex}');
    DebugLogManager.log(DebugLogCategory.navigation,
        'isFinalized=${state.isFinalized}, positionQuantity=${state.positionQuantity}');
    if (handleEnd) {
      // CR-004-Fix-Round2: 必须 await,确保 state.tradePoints 包含清算 tradePoint
      await _handleTrainingEnd();
      return;
    }
    if (setClosing) {
      setPhase(TrainingPhase.closing);
    } else if (nextDayFlag) {
      nextDay();
      // CR-004-Fix-Round5: nextDay() 后再次检查是否到达训练终点
      // 场景：closing 阶段点击"下一步"前进一天
      //       如果前进后 currentDayIndex >= trainingEndIndex，需要触发训练结束
      if (state.currentDayIndex >= state.trainingEndIndex) {
        DebugLogManager.log(DebugLogCategory.navigation,
            'nextDay 后 currentDayIndex=${state.currentDayIndex} >= trainingEndIndex=${state.trainingEndIndex}，触发 _handleTrainingEnd');
        await _handleTrainingEnd();
        return;
      }
      setPhase(TrainingPhase.opening);
    }
  }

  /// 处理训练结束（CR-004-Fix-Round2: 修复 race condition）
  ///
  /// 返回 Future<void> 让 handleNextStep 能 await,确保 state.tradePoints
  /// 在 UI rebuild 前已包含清算 tradePoint
  Future<void> _handleTrainingEnd() async {
    DebugLogManager.log(DebugLogCategory.trainingEnd, '开始执行');
    DebugLogManager.log(
        DebugLogCategory.trainingEnd, '持仓数量: ${state.positionQuantity}');
    DebugLogManager.log(
        DebugLogCategory.trainingEnd, 'isFinalized: ${state.isFinalized}');
    DebugLogManager.log(DebugLogCategory.trainingEnd,
        'tradePoints.length: ${state.tradePoints.length}');

    // CR-004-Fix-Round5: 先设置 isFinalized = true，确保 shouldAutoLiquidate 能正确判断
    // 修复问题：isFinalized 在清算后才设置，导致清算被跳过
    state = state.copyWith(
      phase: TrainingPhase.closing,
      isFinalized: true,
    );
    DebugLogManager.log(
        DebugLogCategory.trainingEnd, '已更新 state.isFinalized = true');

    // 委托给 BattleReplayService 判断是否需要自动清算
    if (_replayService.shouldAutoLiquidate(
      hasPosition: state.positionQuantity > 0,
      isFinalized: true,
    )) {
      DebugLogManager.log(
          DebugLogCategory.trainingEnd, '调用 _executeAutoLiquidation()');
      await _executeAutoLiquidation();
      DebugLogManager.log(DebugLogCategory.trainingEnd,
          '清算完成，tradePoints.length: ${state.tradePoints.length}');
    } else {
      DebugLogManager.log(DebugLogCategory.trainingEnd, '没有持仓，跳过清算');
    }
    DebugLogManager.log(DebugLogCategory.trainingEnd, '执行完成');
  }

  Future<void> _executeAutoLiquidation() async {
    final klineData = state.allKlineData;
    final liquidationIndex = state.trainingEndIndex;

    logService.debug(
        '🔵 [BattleProvider] 开始自动清算，清算索引: $liquidationIndex, 总K线数: ${klineData.length}');

    if (liquidationIndex < 0 || liquidationIndex >= klineData.length) {
      logService.debug('⚠️ [BattleProvider] 清算日索引无效: $liquidationIndex');
      return;
    }

    final liquidationPrice = klineData[liquidationIndex].close;
    logService.debug('🔵 [BattleProvider] 清算价格: $liquidationPrice');

    await _liquidateAllPositions(liquidationPrice, liquidationIndex);

    // [REQ-054] 训练清算时，将所有 active 条件单标记为 expired
    await _expireActiveConditionalOrders();

    logService.debug(
        '✅ [BattleProvider] 自动清算完成: 收盘价=$liquidationPrice, 索引=$liquidationIndex');
  }

  Future<void> _liquidateAllPositions(double price, int index) async {
    final quantity = state.positionQuantity;
    if (quantity <= 0) return;

    // 委托给 BattleReplayService 计算清算结果
    final liquidationTimestamp = index < state.allKlineData.length
        ? state.allKlineData[index].timestamp
        : 0;
    final result = _replayService.computeLiquidationResult(
      positionQuantity: quantity,
      positionCost: state.positionCost,
      lastClosePrice: price,
      accountBalance: state.accountBalance,
      currentDayIndex: index,
      currentDayTimestamp: liquidationTimestamp,
    );

    final sellRevenue = price * quantity;
    final profit = result.profitLoss;

    logService.debug(
        '🔵 [BattleProvider] 准备清算: 数量=$quantity, 成本=${state.positionCost}, 营收=$sellRevenue, 利润=$profit');

    // 应用 BattleReplayService 的清算结果
    state = state.copyWith(
      accountBalance: result.newAccountBalance,
      positionQuantity: result.newPositionQuantity,
      positionCost: result.newPositionCost,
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
    // CR-004-Fix-Round5: 调试 visibleKlineCount
    DebugLogManager.log(DebugLogCategory.trainingEnd,
        'visibleKlineCount=${state.visibleKlineCount}');
    DebugLogManager.log(DebugLogCategory.trainingEnd,
        '计算: max(0, $index - ${state.visibleKlineCount} + 1)');

    final newVisibleStartIndex = max(0, index - state.visibleKlineCount + 1);
    DebugLogManager.log(DebugLogCategory.trainingEnd,
        'newVisibleStartIndex=$newVisibleStartIndex');
    DebugLogManager.log(DebugLogCategory.trainingEnd,
        '清算索引=$index 是否在可见范围 [$newVisibleStartIndex, ${newVisibleStartIndex + state.visibleKlineCount - 1}] 内: ${index >= newVisibleStartIndex && index < newVisibleStartIndex + state.visibleKlineCount}');

    state = state.copyWith(
      visibleStartIndex: newVisibleStartIndex,
    );

    logService.debug(
        '✅ [BattleProvider] 清算交易记录已添加: 价格=$price, 数量=$quantity, 利润=$profit, 总交易数=${newTradePoints.length}');
    logService.debug(
        '✅ [BattleProvider] 可见起始索引调整为: $newVisibleStartIndex, 当前天索引: $index');
  }

  // ────── [REQ-054] 条件单清理 ──────

  /// [REQ-054] 将当前 session 的所有 active 条件单标记为 expired
  ///
  /// 调用场景：
  /// - 训练清算时（_executeAutoLiquidation 内）
  /// - 换股时（switchStock 内）
  ///
  /// 同事务调用方负责。
  Future<void> _expireActiveConditionalOrders() async {
    if (state.currentSessionId == 0) return;
    try {
      final affected = await DatabaseService.instance.db.tradeDao
          .expireSessionActiveOrders(state.currentSessionId);
      logService.debug('🔵 [BattleProvider] 条件单 expired: $affected 条');
    } catch (e) {
      logService.debug('🔴 [BattleProvider] 条件单 expired 失败: $e');
    }
  }

  void previousDay() {
    final (newIndex, newStart, canProceed) = _navigation.previousDay(state);
    if (!canProceed) return;
    state = state.copyWith(
      currentDayIndex: newIndex,
      phase: TrainingPhase.opening,
      visibleStartIndex: newStart,
    );
    _updateShanghaiAmplitude();
  }

  Future<void> buy(double price, double quantity) async {
    final result = _tradingService.buy(state, price, quantity);
    if (!result.$1) return;

    logService.debug(
        '🔵 [BattleProvider] buy: 价格=$price, 数量=$quantity, 成本=${price * quantity}');
    logService.debug(
        '🔵 [BattleProvider] buy: 新持仓数量=${result.$3}, 新总成本=${result.$4}');
    logService.debug(
        '🔵 [BattleProvider] buy: 平均成本=${result.$3 > 0 ? result.$4 / result.$3 : 0}');

    state = state.copyWith(
      accountBalance: result.$2,
      positionQuantity: result.$3,
      positionCost: result.$4,
      positionLots: result.$5,
      tradePoints: [...state.tradePoints, result.$6!],
    );
  }

  Future<void> sell(double price, double quantity) async {
    final result = _tradingService.sell(state, price, quantity);
    if (!result.$1) return;

    logService.debug(
        '🔵 [BattleProvider] sell: 价格=$price, 数量=$quantity, 收入=${price * quantity}');
    logService.debug('🔵 [BattleProvider] sell: 卖出成本, 利润=${result.$6}');
    logService.debug(
        '🔵 [BattleProvider] sell: 新持仓数量=${result.$3}, 新总成本=${result.$4}');

    state = state.copyWith(
      accountBalance: result.$2,
      positionQuantity: result.$3,
      positionCost: result.$4,
      positionLots: result.$5,
      totalProfitLoss: state.totalProfitLoss + result.$6,
      tradePoints: [...state.tradePoints, result.$7!],
    );
  }

  bool zoomIn() {
    final result = _viewController.zoomIn(
      state.visibleKlineCount,
      state.currentDayIndex,
      state.visibleStartIndex,
      state.lastZoomBoundaryTime,
    );
    if (result.$1) {
      state = state.copyWith(
        visibleKlineCount: result.$2,
        visibleStartIndex: result.$3,
        lastZoomBoundaryTime: DateTime.now(),
      );
    } else {
      state = state.copyWith(
        visibleKlineCount: result.$2,
        visibleStartIndex: result.$3,
      );
    }
    return result.$1;
  }

  bool zoomOut() {
    // [Bug-Fix] 获取原始数据长度，用于缩放边界检查
    // 使用 totalDataLength，确保可以缩小到显示全部数据（类似左滑到最左端）
    final displayState = displayKlineState;
    final totalDataLength = displayState.totalDataLength;

    final result = _viewController.zoomOut(
      state.visibleKlineCount,
      state.currentDayIndex,
      state.visibleStartIndex,
      state.lastZoomBoundaryTime,
      totalDataLength: totalDataLength,
    );
    if (result.$1) {
      state = state.copyWith(
        visibleKlineCount: result.$2,
        visibleStartIndex: result.$3,
        lastZoomBoundaryTime: DateTime.now(),
      );
    } else {
      state = state.copyWith(
        visibleKlineCount: result.$2,
        visibleStartIndex: result.$3,
      );
    }
    return result.$1;
  }

  bool slideLeft() {
    final result = _viewController.slideLeft(
      state.visibleStartIndex,
      state.initialStartIndex,
      state.visibleKlineCount,
      state.lastLeftBoundaryTime,
    );
    if (result.$1) {
      state = state.copyWith(
        visibleStartIndex: result.$2,
        lastLeftBoundaryTime: DateTime.now(),
      );
    } else {
      state = state.copyWith(visibleStartIndex: result.$2);
    }
    return result.$1;
  }

  bool slideRight() {
    final result = _viewController.slideRight(
      state.visibleStartIndex,
      state.currentDayIndex,
      state.visibleKlineCount,
      state.lastRightBoundaryTime,
    );
    if (result.$1) {
      state = state.copyWith(
        visibleStartIndex: result.$2,
        lastRightBoundaryTime: DateTime.now(),
      );
    } else {
      state = state.copyWith(visibleStartIndex: result.$2);
    }
    return result.$1;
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

  // ────── [REQ-055] 多周期K线切换 ──────

  /// 切换K线粒度周期
  /// - 不写数据库
  /// - 不触发"换股""条件单""清仓"等业务逻辑
  /// - 不改变 currentDayIndex
  /// - 同步更新 shanghaiIndexPeriod（修复：上证周期需与股票周期同步）
  void setKlineTimeframe(KlineTimeframe tf) {
    if (state.klineTimeframe == tf) return;
    // 同步上证周期与股票周期
    final periodLabel = switch (tf) {
      KlineTimeframe.day => '日K',
      KlineTimeframe.week => '周K',
      KlineTimeframe.month => '月K',
      KlineTimeframe.quarter => '季K',
      KlineTimeframe.year => '年K',
    };
    state = state.copyWith(
      klineTimeframe: tf,
      shanghaiIndexPeriod: periodLabel,
      isKlineTimeframeLoading: true,
    );
    // 下一帧异步设置 loading=false
    Future.microtask(() {
      state = state.copyWith(isKlineTimeframeLoading: false);
    });
  }

  /// [REQ-055] 获取当前周期的displayKlineState
  ///
  /// [Bug-Fix] 传递 visibleStartIndexOverride 以支持滑动操作时保持位置
  /// [性能优化] 使用缓存，避免每次访问都重新计算所有指标
  DisplayKlineState get displayKlineState {
    // 缓存有效性检查
    final currentSymbol =
        state.allKlineData.isNotEmpty ? state.allKlineData.first.symbol : null;
    final currentTradePointsHash = state.tradePoints.length;

    if (_cachedDisplayKlineState != null &&
        _cachedCurrentDayIndex == state.currentDayIndex &&
        _cachedVisibleStartIndex == state.visibleStartIndex &&
        _cachedVisibleKlineCount == state.visibleKlineCount &&
        _cachedTimeframe == state.klineTimeframe &&
        _cachedTradePointsHash == currentTradePointsHash &&
        _cachedSymbol == currentSymbol) {
      return _cachedDisplayKlineState!;
    }

    // 重新计算
    final result = _periodBuilder.build(
      allKlineData: state.allKlineData,
      tradePoints: state.tradePoints,
      precomputedMa5: state.precomputedMa5,
      precomputedMa10: state.precomputedMa10,
      precomputedMa30: state.precomputedMa30,
      precomputedVolumes: state.precomputedVolumes,
      precomputedMacd: state.precomputedMacd,
      precomputedKdj: state.precomputedKdj,
      precomputedRsi: state.precomputedRsi,
      precomputedBoll: state.precomputedBoll,
      precomputedDmi: state.precomputedDmi,
      precomputedCci: state.precomputedCci,
      precomputedWr: state.precomputedWr,
      precomputedObv: state.precomputedObv,
      precomputedDma: state.precomputedDma,
      precomputedBbi: state.precomputedBbi,
      currentDayIndex: state.currentDayIndex,
      tf: state.klineTimeframe,
      visibleKlineCount: state.visibleKlineCount,
      // [Bug-Fix] 滑动操作时传入 visibleStartIndexOverride，保持滑动位置
      visibleStartIndexOverride: state.visibleStartIndex,
    );

    // 更新缓存
    _cachedDisplayKlineState = result;
    _cachedCurrentDayIndex = state.currentDayIndex;
    _cachedVisibleStartIndex = state.visibleStartIndex;
    _cachedVisibleKlineCount = state.visibleKlineCount;
    _cachedTimeframe = state.klineTimeframe;
    _cachedTradePointsHash = currentTradePointsHash;
    _cachedSymbol = currentSymbol;

    return result;
  }

  /// [REQ-055] 获取displayTradePoints
  List<TradePoint> get displayTradePoints =>
      displayKlineState.displayTradePoints;

  // ────── [上证指数对比] Task-07 新增 ──────

  /// Task-07: 切换"上证"复选框状态
  /// - 仅更新 state.showShanghaiIndex，不触发预加载
  /// - 预加载阶段已在 initializeWithSymbol 完成（Task-08）
  void toggleShanghaiIndex(bool show) {
    state = state.copyWith(showShanghaiIndex: show);
  }

  /// Task-07: 获取当前周期的上证数据
  /// - 根据 state.shanghaiIndexPeriod 映射到 IndexDataCacheManager 的 period
  /// - 同步返回 List<IndexModel>（来自缓存，未命中时返回空列表）
  /// - 按可视范围过滤：根据股票K线的日期范围，查找对应的上证数据
  /// - [Bug-Fix] 按日期匹配而非索引匹配，确保上证和股票按日对齐
  /// - [Bug-Fix] 接收 displayKlineState 参数，确保可见范围一致
  /// - [v1.2] BR-024: 使用 _periodCache 共享缓存确保聚合逻辑一致
  List<IndexModel> displayShanghaiIndexData({DisplayKlineState? displayState}) {
    // 使用传入的 displayState 或自动获取
    final effectiveDisplayState = displayState ?? this.displayKlineState;
    final displayKlineData = effectiveDisplayState.displayKlineData;
    if (displayKlineData.isEmpty) return const [];

    // [v1.2 BR-024] 获取可见范围的起始索引和数量
    final startIndex = effectiveDisplayState.effectiveVisibleStartIndex;
    final visibleCount = effectiveDisplayState.effectiveVisibleKlineCount;
    final endIndex =
        (startIndex + visibleCount).clamp(0, displayKlineData.length);

    // [v1.2 BR-024] 获取日线上证数据
    final allShanghaiData =
        _indexCacheManager.getCachedDataByPeriod('000001.XSHG', 'day');
    if (allShanghaiData.isEmpty) {
      logService.debug('⚠️ [displayShanghaiIndexData] 上证数据为空');
      return const [];
    }

    // [v1.2 BR-024] 将日线上证数据转换为 KlineModel 格式
    final shanghaiKlineData = allShanghaiData
        .map((i) => KlineModel(
              symbol: i.symbol,
              timestamp: i.tradeDate.isNotEmpty
                  ? DateTime.tryParse(i.tradeDate)?.millisecondsSinceEpoch ?? 0
                  : 0,
              open: i.open,
              high: i.high,
              low: i.low,
              close: i.close,
              volume: i.volume,
              turnover: 0,
            ))
        .toList();

    // [v1.2 BR-024] 使用同一个 _periodCache 获取聚合后的上证数据
    final aggregatedShanghai = _periodCache.getOrCompute(
      '000001.XSHG',
      state.klineTimeframe,
      shanghaiKlineData,
    );

    // [v1.2 BR-024] 将上证数据按日期存入 Map
    final shanghaiDateMap = <String, KlineModel>{};
    for (final sh in aggregatedShanghai) {
      final dateStr = sh.dateTime.toIso8601String().substring(0, 10);
      shanghaiDateMap[dateStr] = sh;
    }

    // [v1.2 BR-024] 根据 displayKlineData 的日期，对齐上证数据
    // 返回的长度应等于 visibleCount
    final result = <IndexModel>[];
    for (int i = startIndex; i < endIndex; i++) {
      final kline = displayKlineData[i];
      final dateStr = kline.dateTime.toIso8601String().substring(0, 10);
      final sh = shanghaiDateMap[dateStr];

      if (sh != null) {
        result.add(IndexModel(
          symbol: sh.symbol,
          tradeDate: dateStr,
          open: sh.open,
          high: sh.high,
          low: sh.low,
          close: sh.close,
          volume: sh.volume,
          period: state.klineTimeframe.value,
          marketCode: 'XSHG',
          indexType: 'shanghai',
        ));
      } else {
        // [v1.2 BR-024] 如果该日期没有上证数据，填充空数据
        result.add(IndexModel(
          symbol: '000001.XSHG',
          tradeDate: dateStr,
          open: 0,
          high: 0,
          low: 0,
          close: 0,
          volume: 0,
          period: state.klineTimeframe.value,
          marketCode: 'XSHG',
          indexType: 'shanghai',
        ));
      }
    }

    // [Debug] 验证日期范围和长度
    logService.debug(
        '🔍 [displayShanghaiIndexData] BR-024 上证对齐: displayKlineData.length=${displayKlineData.length}, '
        'startIndex=$startIndex, visibleCount=$visibleCount, result.length=${result.length}');

    return result;
  }

  /// Task-07 + Task-13 辅助：显示名 → 缓存周期键映射
  /// - '日K'  → 'day'
  /// - '周K'  → 'week'
  /// - '月K'  → 'month'
  /// - '季K'  → 'quarter'
  /// - '年K'  → 'year'
  /// - 其他值 → null（视为未知周期，返回空列表）
  @visibleForTesting
  static String? mapDisplayNameToPeriodKey(String displayName) {
    switch (displayName) {
      case '日K':
        return 'day';
      case '周K':
        return 'week';
      case '月K':
        return 'month';
      case '季K':
        return 'quarter';
      case '年K':
        return 'year';
      default:
        return null;
    }
  }

  void reset() {
    state = const BattleState();
  }

  /// [修复] 加载上一笔训练的资产数据作为初始余额
  Future<void> _loadLastSessionBalance() async {
    try {
      final currentUser = ref.read(currentUserNotifierProvider);
      if (currentUser == null || currentUser.dbId == null) {
        return;
      }

      final dbService = DatabaseService.instance;
      final latestSession =
          await dbService.trainingDao.getLatestSession(currentUser.dbId!);

      if (latestSession != null) {
        logService.debug(
            '🔵 [_loadLastSessionBalance] 加载上一笔训练余额: ${latestSession.currentCapital}');
        state = state.copyWith(
          accountBalance: latestSession.currentCapital,
          initialBalance: latestSession.currentCapital,
        );
      } else {
        logService.debug('🔵 [_loadLastSessionBalance] 无历史训练，使用默认余额');
      }
    } catch (e) {
      logService.debug('⚠️ [_loadLastSessionBalance] 加载失败: $e');
    }
  }

  // 通用显示数据获取方法（日线专用）
  List<T> _getDisplayData<T>(List<T> source) {
    if (state.allKlineData.isEmpty || source.isEmpty) return [];
    final endIndex =
        (state.currentDayIndex + 1).clamp(0, state.allKlineData.length);
    final maxStart = (endIndex - state.visibleKlineCount).clamp(0, endIndex);
    final startIndex = state.visibleStartIndex.clamp(0, maxStart);
    return source
        .skip(startIndex)
        .take(min(state.visibleKlineCount, endIndex - startIndex))
        .toList();
  }

  // 非日线显示数据获取方法（周/月/季/年专用）
  // 使用 _mapDayIndexToDisplayIndex 将日线索引转换为周期K线索引
  List<T> _getPeriodDisplayData<T>(List<T> source) {
    if (source.isEmpty) return [];
    if (state.klineTimeframe == KlineTimeframe.day) {
      return _getDisplayData(source);
    }
    final periodState = displayKlineState;
    if (periodState == null) return [];

    final displayDataLength = periodState.displayKlineData.length;
    if (displayDataLength == 0) return [];

    // 将日线索引转换为周期K线索引
    final periodEndIndex = _mapDayIndexToDisplayIndex(state.currentDayIndex);

    // 计算周期K线的起始索引
    // 日线 visibleStartIndex 对应到周期K线的起始索引
    final periodStartIndex =
        _mapDayIndexToDisplayIndex(state.visibleStartIndex);

    // [Bug-Fix] 确保 safeStart 从 0 开始，而不是超出范围的值
    // 如果 periodStartIndex >= displayDataLength，说明 visibleStartIndex 对应的是未来数据
    // 应该从索引 0 开始显示
    final effectiveStartIndex = periodStartIndex < displayDataLength
        ? periodStartIndex
        : max(0, displayDataLength - 1);

    // 确保在有效范围内
    final safeStart = max(0, effectiveStartIndex).toInt();
    final safeEnd = min(periodEndIndex + 1, displayDataLength);
    final count = max(0, safeEnd - safeStart).toInt();

    if (source.length < safeStart || count <= 0) return [];
    return source.sublist(safeStart, safeStart + count);
  }

  // 将日线索引转换为周期K线索引
  int _mapDayIndexToDisplayIndex(int dayIndex) {
    if (state.klineTimeframe == KlineTimeframe.day) return dayIndex;
    final periodState = displayKlineState;
    if (periodState == null) return dayIndex;

    final daily = state.allKlineData;
    final display = periodState.displayKlineData;
    final tf = state.klineTimeframe;

    // 边界检查
    if (dayIndex >= daily.length) return display.length - 1;
    if (dayIndex < 0) return 0;

    final dayDate = daily[dayIndex].dateTime;

    // 找到 dayDate 所属的 display K 线
    for (int i = 0; i < display.length; i++) {
      final periodStart = display[i].dateTime;
      // 使用 _getPeriodEndDate 的相同逻辑
      DateTime periodEnd;
      switch (tf) {
        case KlineTimeframe.week:
          // 找到下一个周五
          final daysUntilFriday = (DateTime.friday - periodStart.weekday) % 7;
          periodEnd = periodStart.add(Duration(days: daysUntilFriday));
          break;
        case KlineTimeframe.month:
          periodEnd = DateTime(periodStart.year, periodStart.month + 1, 0);
          break;
        case KlineTimeframe.quarter:
          final quarterEndMonth = ((periodStart.month - 1) ~/ 3 + 1) * 3;
          periodEnd = DateTime(periodStart.year, quarterEndMonth + 1, 0);
          break;
        case KlineTimeframe.year:
          periodEnd = DateTime(periodStart.year, 12, 31);
          break;
        default:
          periodEnd = periodStart;
      }

      DateTime actualPeriodStart;
      switch (tf) {
        case KlineTimeframe.week:
          final daysFromMonday = periodStart.weekday - DateTime.monday;
          actualPeriodStart =
              periodStart.subtract(Duration(days: daysFromMonday));
          break;
        default:
          actualPeriodStart = DateTime(periodStart.year, periodStart.month, 1);
      }

      // dayDate 应该在 [actualPeriodStart, periodEnd] 范围内
      if (!dayDate.isBefore(actualPeriodStart) && !dayDate.isAfter(periodEnd)) {
        return i;
      }
    }

    return display.length - 1;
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

  // [Bug-Fix] 使用 displayKlineState 的指标数据，支持周期切换
  List<MacdData> get displayMacdData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayMacd);
    }
    return _getDisplayData(state.precomputedMacd);
  }

  List<VolumeData> get displayVolumes {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayVolumes);
    }
    return _getDisplayData(state.precomputedVolumes);
  }

  List<double> get ma5Data {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayMa5);
    }
    return _getDisplayData(state.precomputedMa5);
  }

  List<double> get ma10Data {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayMa10);
    }
    return _getDisplayData(state.precomputedMa10);
  }

  List<double> get ma30Data {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayMa30);
    }
    return _getDisplayData(state.precomputedMa30);
  }

  List<KdjData> get displayKdjData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayKdj);
    }
    return _getDisplayData(state.precomputedKdj);
  }

  List<double> get displayRsiData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayRsi);
    }
    return _getDisplayData(state.precomputedRsi);
  }

  List<BollData> get displayBollData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayBoll);
    }
    return _getDisplayData(state.precomputedBoll);
  }

  List<DmiData> get displayDmiData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayDmi);
    }
    return _getDisplayData(state.precomputedDmi);
  }

  List<double> get displayCciData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayCci);
    }
    return _getDisplayData(state.precomputedCci);
  }

  List<double> get displayWrData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayWr);
    }
    return _getDisplayData(state.precomputedWr);
  }

  List<double> get displayObvData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayObv);
    }
    return _getDisplayData(state.precomputedObv);
  }

  List<DmaData> get displayDmaData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayDma);
    }
    return _getDisplayData(state.precomputedDma);
  }

  List<double> get displayBbiData {
    if (state.klineTimeframe != KlineTimeframe.day) {
      // 非日线：使用聚合后的数据，但仍然需要根据 visibleStartIndex 切片显示
      return _getPeriodDisplayData(displayKlineState.displayBbi);
    }
    return _getDisplayData(state.precomputedBbi);
  }

  Future<double?> _fetchShanghaiAmplitude(
      List<KlineModel> klineData, int dayIndex,
      [String? dataVersion]) async {
    if (dayIndex < 0 || dayIndex >= klineData.length) {
      return null;
    }

    // [临时禁用日志] 上证振幅计算日志过多，干扰调试
    // final currentDate = klineData[dayIndex].dateTime;
    // final phase = state.phase;
    // final version = dataVersion ?? state.currentSymbol;
    // logService.debug('🔍 [_fetchShanghaiAmplitude] currentDate=$currentDate, phase=$phase, dataVersion=$version');

    try {
      // B5-v3 修复：使用 getShanghaiIndexAmplitude 并传入 dataVersion
      // 确保股票切换时缓存正确失效
      final amplitude = await _indexCacheManager.getShanghaiIndexAmplitude(
        klineData[dayIndex].dateTime,
        phase: state.phase == TrainingPhase.opening ? 'opening' : 'closing',
        dataVersion: dataVersion ?? state.currentSymbol,
      );
      // logService.debug('🔍 [_fetchShanghaiAmplitude] 计算结果 amplitude=$amplitude%');
      return amplitude;
    } catch (e) {
      // logService.debug('⚠️ [BattleProvider] 获取上证综指振幅失败: $e');
      return null;
    }
  }

  Future<void> _updateShanghaiAmplitude() async {
    // logService.debug('🔍 [BattleProvider] _updateShanghaiAmplitude 开始, currentDayIndex=${state.currentDayIndex}');
    final amplitude = await _fetchShanghaiAmplitude(
        state.allKlineData, state.currentDayIndex);
    // logService.debug('🔍 [BattleProvider] _updateShanghaiAmplitude 完成, amplitude=$amplitude%');
    state = state.copyWith(shanghaiAmplitude: amplitude);
  }

  Future<void> _preloadShanghaiIndexData(List<KlineModel> klineData) async {
    if (klineData.isEmpty) return;

    logService.debug('📊 [BattleProvider] 开始预加载五周期上证指数数据...');

    final startDate = klineData.first.dateTime;
    final endDate = klineData.last.dateTime;

    // Task-08: 切换为五周期一次性预加载
    // 旧实现：preloadIndexData(symbol, 'day', ...) — 仅日线
    // 新实现：preloadAllPeriods(symbol, ...) — 一次预加载 5 周期
    // 性能：~88ms / 5000 条数据（Task-03 验证）
    await _indexCacheManager.preloadAllPeriods(
      '000001.XSHG',
      startDate,
      endDate,
      onProgress: (loaded, total) {
        if (loaded == total) {
          logService
              .debug('📊 [BattleProvider] 上证指数五周期预加载完成: $loaded/$total 条');
        }
      },
    );

    logService.debug(
        '📊 [BattleProvider] 上证指数预加载统计: ${_indexCacheManager.getCacheStats()}');
  }
}
