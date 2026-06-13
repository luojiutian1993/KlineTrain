import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/models/position_lot.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/shared/constants/api_endpoints.dart';

enum TrainingPhase {
  opening,
  closing,
}

/// 候选池状态统计
class CandidateStockPoolStats {
  final int currentSize;
  final int minSize;
  final bool isDepleted;

  const CandidateStockPoolStats({
    required this.currentSize,
    required this.minSize,
    this.isDepleted = false,
  });

  /// [REQ-056] Task-08: 候选池是否降级（currentSize < minSize）
  /// 当数据库中数据充足的股票少于 minSize 时即为降级
  bool get isDegraded => currentSize < minSize;

  /// [REQ-056] Task-08: 降级提示文案
  /// 仅在降级时返回非空字符串
  String? get warningMessage =>
      isDegraded ? '候选股票不足：仅 $currentSize 只可用（目标 $minSize）' : null;
}

class BattleState {
  final String currentSymbol;
  final String currentSymbolName;
  final String currentMarketCode;
  final DateTime? trainingStartDate;
  final int trainingDays;
  final int historyDays;
  final int initialStartIndex; // 新增：保存训练起始索引
  final TrainingPhase phase;
  final bool isReplayMode;
  final bool hasAvailableData;
  final String? errorMessage;

  // [REQ-054] 条件单相关：当前 session / user ID
  final int currentSessionId;
  final int currentUserId;

  // 换股功能:场景与选股条件(本次新增)
  final BattleEntryScenario entryScenario;
  final BattleStockFilterCriteria? filterCriteria;
  final CandidateStockPoolStats? poolStats;

  final double accountBalance;
  final double initialBalance;
  final double positionQuantity;
  final double positionCost;
  final double totalProfitLoss;
  final List<PositionLot> positionLots;

  final List<KlineModel> allKlineData;
  final List<TradePoint> tradePoints;

  // 预计算的指标数据（与 allKlineData 一一对应）
  final List<VolumeData> precomputedVolumes;
  final List<MacdData> precomputedMacd;
  final List<KdjData> precomputedKdj;
  final List<double> precomputedRsi;
  final List<BollData> precomputedBoll;
  final List<DmiData> precomputedDmi;
  final List<double> precomputedCci;
  final List<double> precomputedWr;
  final List<double> precomputedObv;
  final List<DmaData> precomputedDma;
  final List<double> precomputedBbi;
  final List<double> precomputedMa5;
  final List<double> precomputedMa10;
  final List<double> precomputedMa30;

  final int currentDayIndex;
  final int visibleStartIndex;
  final int visibleKlineCount;
  final double zoomScale;
  final DateTime? lastLeftBoundaryTime;
  final DateTime? lastRightBoundaryTime;
  final DateTime? lastZoomBoundaryTime;

  final String selectedPeriod;
  final String selectedTopIndicator;
  final String selectedBottomIndicator;

  final bool isLoading;
  final bool isFinalized;
  final double? shanghaiAmplitude;

  // Task-06 新增：上证指数对比功能
  // - showShanghaiIndex: 复选框状态（默认 false）
  // - shanghaiIndexPeriod: 上证显示周期，跟随 selectedPeriod
  final bool showShanghaiIndex;
  final String shanghaiIndexPeriod;

  // [REQ-055] 多周期K线切换
  // - klineTimeframe: 当前K线周期（日/周/月/季/年）
  // - isKlineTimeframeLoading: 切周期时的加载状态
  final KlineTimeframe klineTimeframe;
  final bool isKlineTimeframeLoading;

  // [REQ-056] Task-08: 换股随机性与上证走势同步
  // - usedSymbols: 当前训练会话已用股票（同会话优先不重复）
  // - randomStartDate: 换股随机起始日（每次换股重新计算）
  // - poolRefreshTrigger: 池刷新触发器（换股后递增，触发依赖该值的 Provider 重新计算）
  final Set<String> usedSymbols;
  final DateTime? randomStartDate;
  final int poolRefreshTrigger;

  const BattleState({
    this.currentSymbol = AppConstants.klineSymbol,
    this.currentSymbolName = '',
    this.currentMarketCode = '',
    this.trainingStartDate,
    this.trainingDays = AppConstants.defaultTrainingDays,
    this.historyDays = AppConstants.defaultHistoryDays,
    this.initialStartIndex = AppConstants.defaultHistoryDays, // 默认值
    this.phase = TrainingPhase.opening,
    this.isReplayMode = false,
    this.hasAvailableData = true,
    this.errorMessage,
    this.currentSessionId = 0, // [REQ-054] 0 表示未初始化（不展示条件单）
    this.currentUserId = 1, // [REQ-054] 默认用户 1
    // 换股功能:场景与选股条件
    this.entryScenario = BattleEntryScenario.directEntry,
    this.filterCriteria,
    this.poolStats,
    this.accountBalance = AppConstants.defaultInitialBalance,
    this.initialBalance = AppConstants.defaultInitialBalance,
    this.positionQuantity = 0.0,
    this.positionCost = 0.0,
    this.totalProfitLoss = 0.0,
    this.positionLots = const [],
    this.allKlineData = const [],
    this.tradePoints = const [],
    this.precomputedVolumes = const [],
    this.precomputedMacd = const [],
    this.precomputedKdj = const [],
    this.precomputedRsi = const [],
    this.precomputedBoll = const [],
    this.precomputedDmi = const [],
    this.precomputedCci = const [],
    this.precomputedWr = const [],
    this.precomputedObv = const [],
    this.precomputedDma = const [],
    this.precomputedBbi = const [],
    this.precomputedMa5 = const [],
    this.precomputedMa10 = const [],
    this.precomputedMa30 = const [],
    this.currentDayIndex = 0,
    this.visibleStartIndex = 0,
    this.visibleKlineCount = AppConstants.defaultVisibleKlineCount,
    this.zoomScale = 1.0,
    this.lastLeftBoundaryTime,
    this.lastRightBoundaryTime,
    this.lastZoomBoundaryTime,
    this.selectedPeriod = '日K',
    this.selectedTopIndicator = '成交量',
    this.selectedBottomIndicator = 'MACD',
    this.isLoading = false,
    this.isFinalized = false,
    this.shanghaiAmplitude,
    // Task-06 默认值：复选框未选中、周期与 K 线一致
    this.showShanghaiIndex = false,
    this.shanghaiIndexPeriod = '日K',
    // [REQ-055] 默认值：日线、不加载
    this.klineTimeframe = KlineTimeframe.day,
    this.isKlineTimeframeLoading = false,
    // [REQ-056] Task-08 默认值
    this.usedSymbols = const <String>{},
    this.randomStartDate,
    this.poolRefreshTrigger = 0,
  });

  BattleState copyWith({
    String? currentSymbol,
    String? currentSymbolName,
    String? currentMarketCode,
    DateTime? trainingStartDate,
    int? trainingDays,
    int? historyDays,
    int? initialStartIndex,
    TrainingPhase? phase,
    bool? isReplayMode,
    bool? hasAvailableData,
    String? errorMessage,
    int? currentSessionId, // [REQ-054]
    int? currentUserId, // [REQ-054]
    // 换股功能
    BattleEntryScenario? entryScenario,
    BattleStockFilterCriteria? filterCriteria,
    CandidateStockPoolStats? poolStats,
    double? accountBalance,
    double? initialBalance,
    double? positionQuantity,
    double? positionCost,
    double? totalProfitLoss,
    List<PositionLot>? positionLots,
    List<KlineModel>? allKlineData,
    List<TradePoint>? tradePoints,
    List<VolumeData>? precomputedVolumes,
    List<MacdData>? precomputedMacd,
    List<KdjData>? precomputedKdj,
    List<double>? precomputedRsi,
    List<BollData>? precomputedBoll,
    List<DmiData>? precomputedDmi,
    List<double>? precomputedCci,
    List<double>? precomputedWr,
    List<double>? precomputedObv,
    List<DmaData>? precomputedDma,
    List<double>? precomputedBbi,
    List<double>? precomputedMa5,
    List<double>? precomputedMa10,
    List<double>? precomputedMa30,
    int? currentDayIndex,
    int? visibleStartIndex,
    int? visibleKlineCount,
    double? zoomScale,
    DateTime? lastLeftBoundaryTime,
    DateTime? lastRightBoundaryTime,
    DateTime? lastZoomBoundaryTime,
    String? selectedPeriod,
    String? selectedTopIndicator,
    String? selectedBottomIndicator,
    bool? isLoading,
    bool? isFinalized,
    double? shanghaiAmplitude,
    // Task-06 copyWith 新增
    bool? showShanghaiIndex,
    String? shanghaiIndexPeriod,
    // [REQ-055] copyWith
    KlineTimeframe? klineTimeframe,
    bool? isKlineTimeframeLoading,
    // [REQ-056] Task-08 copyWith
    Set<String>? usedSymbols,
    DateTime? randomStartDate,
    int? poolRefreshTrigger,
  }) {
    return BattleState(
      currentSymbol: currentSymbol ?? this.currentSymbol,
      currentSymbolName: currentSymbolName ?? this.currentSymbolName,
      currentMarketCode: currentMarketCode ?? this.currentMarketCode,
      trainingStartDate: trainingStartDate ?? this.trainingStartDate,
      trainingDays: trainingDays ?? this.trainingDays,
      historyDays: historyDays ?? this.historyDays,
      initialStartIndex: initialStartIndex ?? this.initialStartIndex,
      phase: phase ?? this.phase,
      isReplayMode: isReplayMode ?? this.isReplayMode,
      hasAvailableData: hasAvailableData ?? this.hasAvailableData,
      errorMessage: errorMessage,
      currentSessionId: currentSessionId ?? this.currentSessionId,
      currentUserId: currentUserId ?? this.currentUserId,
      // 换股功能
      entryScenario: entryScenario ?? this.entryScenario,
      filterCriteria: filterCriteria ?? this.filterCriteria,
      poolStats: poolStats ?? this.poolStats,
      accountBalance: accountBalance ?? this.accountBalance,
      initialBalance: initialBalance ?? this.initialBalance,
      positionQuantity: positionQuantity ?? this.positionQuantity,
      positionCost: positionCost ?? this.positionCost,
      totalProfitLoss: totalProfitLoss ?? this.totalProfitLoss,
      positionLots: positionLots ?? this.positionLots,
      allKlineData: allKlineData ?? this.allKlineData,
      tradePoints: tradePoints ?? this.tradePoints,
      precomputedVolumes: precomputedVolumes ?? this.precomputedVolumes,
      precomputedMacd: precomputedMacd ?? this.precomputedMacd,
      precomputedKdj: precomputedKdj ?? this.precomputedKdj,
      precomputedRsi: precomputedRsi ?? this.precomputedRsi,
      precomputedBoll: precomputedBoll ?? this.precomputedBoll,
      precomputedDmi: precomputedDmi ?? this.precomputedDmi,
      precomputedCci: precomputedCci ?? this.precomputedCci,
      precomputedWr: precomputedWr ?? this.precomputedWr,
      precomputedObv: precomputedObv ?? this.precomputedObv,
      precomputedDma: precomputedDma ?? this.precomputedDma,
      precomputedBbi: precomputedBbi ?? this.precomputedBbi,
      precomputedMa5: precomputedMa5 ?? this.precomputedMa5,
      precomputedMa10: precomputedMa10 ?? this.precomputedMa10,
      precomputedMa30: precomputedMa30 ?? this.precomputedMa30,
      currentDayIndex: currentDayIndex ?? this.currentDayIndex,
      visibleStartIndex: visibleStartIndex ?? this.visibleStartIndex,
      visibleKlineCount: visibleKlineCount ?? this.visibleKlineCount,
      zoomScale: zoomScale ?? this.zoomScale,
      lastLeftBoundaryTime: lastLeftBoundaryTime ?? this.lastLeftBoundaryTime,
      lastRightBoundaryTime:
          lastRightBoundaryTime ?? this.lastRightBoundaryTime,
      lastZoomBoundaryTime: lastZoomBoundaryTime ?? this.lastZoomBoundaryTime,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      selectedTopIndicator: selectedTopIndicator ?? this.selectedTopIndicator,
      selectedBottomIndicator:
          selectedBottomIndicator ?? this.selectedBottomIndicator,
      isLoading: isLoading ?? this.isLoading,
      isFinalized: isFinalized ?? this.isFinalized,
      shanghaiAmplitude: shanghaiAmplitude,
      // Task-06 copyWith 同步
      showShanghaiIndex: showShanghaiIndex ?? this.showShanghaiIndex,
      shanghaiIndexPeriod: shanghaiIndexPeriod ?? this.shanghaiIndexPeriod,
      // [REQ-055] copyWith 同步
      klineTimeframe: klineTimeframe ?? this.klineTimeframe,
      isKlineTimeframeLoading:
          isKlineTimeframeLoading ?? this.isKlineTimeframeLoading,
      // [REQ-056] Task-08 copyWith 同步
      usedSymbols: usedSymbols ?? this.usedSymbols,
      randomStartDate: randomStartDate ?? this.randomStartDate,
      poolRefreshTrigger: poolRefreshTrigger ?? this.poolRefreshTrigger,
    );
  }

  bool get canStartTraining => hasAvailableData && !isLoading;

  bool get hasPosition => positionQuantity > 0;

  double get positionValue => positionQuantity * (currentKline?.close ?? 0);

  double get averageCost {
    if (positionQuantity <= 0) return 0.0;
    return positionCost / positionQuantity;
  }

  KlineModel? get currentKline {
    if (allKlineData.isEmpty ||
        currentDayIndex < 0 ||
        currentDayIndex >= allKlineData.length) {
      return null;
    }
    return allKlineData[currentDayIndex];
  }

  double get previousClose {
    if (currentDayIndex > 0 && currentDayIndex < allKlineData.length) {
      return allKlineData[currentDayIndex - 1].close;
    }
    return 0.0;
  }

  double get currentPrice {
    if (currentKline == null) return 0.0;
    return phase == TrainingPhase.opening
        ? currentKline!.open
        : currentKline!.close;
  }

  int get trainingProgress {
    final day = currentDayIndex - initialStartIndex + 1;
    if (day < 1) return 1;
    if (day > trainingDays) return trainingDays;
    return day;
  }

  int get trainingEndIndex {
    return initialStartIndex + trainingDays - 1;
  }

  bool get isTrainingComplete {
    return currentDayIndex >= trainingEndIndex;
  }

  int get currentTrainingDay {
    if (currentDayIndex < initialStartIndex) return 0;
    return (currentDayIndex - initialStartIndex + 1).clamp(1, trainingDays);
  }

  double get profitRate {
    if (positionCost <= 0) return 0;
    return ((currentPrice - positionCost) / positionCost) * 100;
  }

  double get totalAssets {
    return accountBalance + positionValue;
  }

  bool get canTrade =>
      !isReplayMode && hasAvailableData && phase == TrainingPhase.closing;

  double get marketValue => positionValue;
}
