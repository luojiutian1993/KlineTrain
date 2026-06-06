// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/daos/holiday_dao.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/data/services/data_sufficiency_checker.dart';
import 'package:kline_trainer/data/services/trading_day_calculator.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/services/training_config_service.dart';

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
      print('🔵 [StockSelector] 检查股票: $symbol');

      final data = await _loadKlineDataForSymbol(symbol, preferredStartDate);
      if (data.isEmpty) {
        print('⚠️ [StockSelector] 股票 $symbol 无数据');
        continue;
      }

      final sufficiencyCheck = await _sufficiencyChecker.checkSufficiency(
        data: data,
        requiredTradingDays: totalRequiredDays,
      );

      if (sufficiencyCheck.isSufficient) {
        print('✅ [StockSelector] 找到数据充足的股票: $symbol');
        print('  - 可用交易日: ${sufficiencyCheck.availableDays}');
        print('  - 需求交易日: ${sufficiencyCheck.requiredDays}');
        print('  - 自动选择: ${preferredStartDate == null}');

        return StockSelectionResult(
          symbol: symbol,
          data: data,
          sufficiencyCheck: sufficiencyCheck,
          isAutoSelected: preferredStartDate == null,
        );
      } else {
        print(
            '⚠️ [StockSelector] 股票 $symbol 数据不足，可用: ${sufficiencyCheck.availableDays}，需求: ${sufficiencyCheck.requiredDays}');
      }
    }

    print('🔴 [StockSelector] 没有找到数据充足的股票');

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

    final estimatedCalendarDays =
        await _tradingDayCalculator.tradingDaysToCalendarDays(
      totalRequiredDays,
      DateTime.now(),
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
      dataStartTime =
          DateTime.now().subtract(Duration(days: estimatedCalendarDays));
    }

    return await _repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStartTime,
      endTime: DateTime.now(),
    );
  }
}
