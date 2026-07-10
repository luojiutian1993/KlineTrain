import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/daos/holiday_dao.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/data/services/data_sufficiency_checker.dart';
import 'package:kline_trainer/data/services/trading_day_calculator.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

class StockSelectionResult {
  final String? symbol;
  final List<KlineModel> data;
  final DataSufficiencyResult? sufficiencyCheck;
  final bool isAutoSelected;
  final String? error;

  StockSelectionResult({
    this.symbol,
    required this.data,
    this.sufficiencyCheck,
    required this.isAutoSelected,
    this.error,
  });
}

class StockSelector {
  final KlineRepository _repository;
  final HolidayDao _holidayDao;
  final TradingDayCalculator _tradingDayCalculator;
  final DataSufficiencyChecker _sufficiencyChecker;
  final DatabaseService _dbService;

  StockSelector({
    required KlineRepository repository,
    required HolidayDao holidayDao,
    required TradingDayCalculator tradingDayCalculator,
    required DataSufficiencyChecker sufficiencyChecker,
    required DatabaseService dbService,
  })  : _repository = repository,
        _holidayDao = holidayDao,
        _tradingDayCalculator = tradingDayCalculator,
        _sufficiencyChecker = sufficiencyChecker,
        _dbService = dbService;

  Future<StockSelectionResult> selectSufficientStock({
    DateTime? preferredStartDate,
    required int totalRequiredDays,
  }) async {
    final symbolsData = await _dbService.klineDao.getSymbols();
    final symbols = symbolsData.map((s) => s.symbol).toList();

    for (final symbol in symbols) {
      logService.debug('🔵 [StockSelector] 检查股票: $symbol');

      final data = await _loadKlineDataForSymbol(symbol, preferredStartDate);
      if (data.isEmpty) {
        logService.debug('⚠️ [StockSelector] 股票 $symbol 无数据');
        continue;
      }

      final sufficiencyCheck = await _sufficiencyChecker.checkSufficiency(
        data: data,
        requiredTradingDays: totalRequiredDays,
      );

      if (sufficiencyCheck.isSufficient) {
        logService.debug('✅ [StockSelector] 找到数据充足的股票: $symbol');
        logService.debug('  - 可用交易日: ${sufficiencyCheck.availableDays}');
        logService.debug('  - 需求交易日: ${sufficiencyCheck.requiredDays}');
        logService.debug('  - 自动选择: ${preferredStartDate == null}');

        return StockSelectionResult(
          symbol: symbol,
          data: data,
          sufficiencyCheck: sufficiencyCheck,
          isAutoSelected: preferredStartDate == null,
        );
      } else {
        logService.debug(
            '⚠️ [StockSelector] 股票 $symbol 数据不足，可用: ${sufficiencyCheck.availableDays}，需求: ${sufficiencyCheck.requiredDays}');
      }
    }

    logService.debug('🔴 [StockSelector] 没有找到数据充足的股票');

    return StockSelectionResult(
      symbol: null,
      data: [],
      sufficiencyCheck: null,
      isAutoSelected: false,
      error: '没有找到数据充足的股票',
    );
  }

  Future<List<KlineModel>> _loadKlineDataForSymbol(
      String symbol, DateTime? startDate) async {
    // CR-004: 3 段式数据加载 = 33 指标预热 + 300 历史背景 + 150 训练周期 = 483
    // 统一引用 BattleConfig.minKlineDataDays (483)
    final totalRequiredDays = BattleConfig.minKlineDataDays;
    final preloadDays = BattleConfig.defaultHistoryDays; // 300
    final indicatorPreloadDays =
        33; // 见 AppConstants (可考虑加 BattleConfig.indicatorPreloadDays)

    // 使用数据库最新日期，而不是 DateTime.now()
    // 避免数据日期范围与系统日期不匹配导致的问题
    final dbLatestDate = await _repository.getLatestDate();
    final now = dbLatestDate ?? DateTime.now();

    final estimatedCalendarDays =
        await _tradingDayCalculator.tradingDaysToCalendarDays(
      totalRequiredDays,
      now,
    );

    DateTime dataStartTime;
    if (startDate != null) {
      final totalCalendarDays =
          await _tradingDayCalculator.tradingDaysToCalendarDays(
        preloadDays + indicatorPreloadDays,
        startDate,
      );
      dataStartTime = startDate.subtract(Duration(days: totalCalendarDays));
    } else {
      dataStartTime = now.subtract(Duration(days: estimatedCalendarDays));
    }

    return await _repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStartTime,
      endTime: now,
    );
  }
}
