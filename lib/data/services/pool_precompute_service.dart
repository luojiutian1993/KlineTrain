import 'dart:async';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/daos/pool_dao.dart';
import 'package:kline_trainer/data/database/daos/stock_filter_dao.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'package:kline_trainer/utils/trading_calendar_utils.dart';

/// PoolPrecomputeService - 预计算调度服务
///
/// 负责在 K 线数据同步完成后触发候选池的增量预计算。
class PoolPrecomputeService {
  final StockFilterDao _stockFilterDao;
  final PoolDao _poolDao;

  PoolPrecomputeService(AppDatabase database)
      : _stockFilterDao = StockFilterDao(database),
        _poolDao = PoolDao(database);

  /// T-08: 数据同步完成时触发增量预计算
  ///
  /// 异步执行，不阻塞主流程
  Future<void> onKlineDataSynced({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> affectedSymbols,
  }) async {
    logService.info(
      '🔄 [PoolPrecompute] 触发预计算: $startDate ~ $endDate, ${affectedSymbols.length} 只股票',
    );

    // 异步执行，不阻塞
    unawaited(_doIncrementalPrecompute(
      startDate: startDate,
      endDate: endDate,
      affectedSymbols: affectedSymbols,
    ));
  }

  /// 增量预计算核心逻辑
  /// 优化：并行处理多个条件，大幅提升速度
  Future<void> _doIncrementalPrecompute({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> affectedSymbols,
  }) async {
    try {
      final conditions = StockFilterCondition.allConditions
          .where((c) => c != StockFilterCondition.random)
          .toList();

      logService.info('🔄 [PoolPrecompute] 并行处理 ${conditions.length} 个条件...');

      // 并行处理所有条件（使用 Future.wait）
      final futures = conditions.map((condition) => _precomputeCondition(
            condition: condition,
            startDate: startDate,
            endDate: endDate,
            affectedSymbols: affectedSymbols,
          ));

      // 使用 timeout 避免单个条件卡死
      final results = await Future.wait(
        futures
            .map((f) => f.timeout(const Duration(minutes: 10), onTimeout: () {
                  logService.warn('⏰ [PoolPrecompute] 某个条件预计算超时');
                  return false;
                })),
        eagerError: false,
      );

      final successCount = results.where((r) => r).length;
      logService.info(
          '✅ [PoolPrecompute] 增量预计算完成: $successCount/${conditions.length} 条件成功');
    } catch (e, stack) {
      logService.error(
        '❌ [PoolPrecompute] 增量预计算整体失败',
        error: e,
        stackTrace: stack,
      );
    }
  }

  /// 预计算单个条件
  /// 优化：
  /// 1. 跳过非交易日（周末和节假日）
  /// 2. 使用批量写入减少数据库操作
  /// 3. 按批次处理，每批最多 1000 条记录
  /// 返回 true 表示成功，false 表示失败
  Future<bool> _precomputeCondition({
    required StockFilterCondition condition,
    required DateTime startDate,
    required DateTime endDate,
    required List<String> affectedSymbols,
  }) async {
    logService.info('🔧 [PoolPrecompute] 预计算条件: ${condition.name}');

    // 获取节假日列表
    final holidays = await _stockFilterDao.getHolidayDateSet();

    // 获取交易日范围（跳过周末和节假日）
    final tradingDays = TradingCalendarUtils.getTradingDayRangeSync(
      startDate,
      endDate,
      holidays: holidays,
    );

    logService.info(
        '🔧 [PoolPrecompute] ${condition.name}: ${tradingDays.length} 个交易日');

    // 1. 删除受影响日期区间内该条件的旧记录
    await _poolDao.deleteByDateRange(condition, startDate, endDate);

    // 2. 批量收集待写入记录
    final allRecords = <PoolRecord>[];
    const batchSize = 1000;

    for (final currentDate in tradingDays) {
      final results = await _filterByCondition(
        condition: condition,
        date: currentDate,
      );

      // 3. 校验 K 线数据量，收集候选池记录
      for (final symbol in results) {
        final isValid = await _validateKlineAvailability(
          symbol: symbol,
          trainingStartDate: currentDate,
        );

        if (isValid) {
          final record = PoolRecord(
            id: 0,
            symbol: symbol,
            marketCode: 'XSHG',
            symbolName: symbol,
            validStartDate: currentDate,
            validEndDate: currentDate.add(const Duration(days: 150)),
            snapshotOpen: 0,
            snapshotClose: 0,
          );

          allRecords.add(record);

          // 4. 每批达到阈值时批量写入
          if (allRecords.length >= batchSize) {
            await _poolDao.upsertBatchOptimized(condition, allRecords);
            logService.debug(
                '🔧 [PoolPrecompute] ${condition.name}: 已写入 ${allRecords.length} 条');
            allRecords.clear();
          }
        }
      }
    }

    // 5. 写入剩余记录
    if (allRecords.isNotEmpty) {
      await _poolDao.upsertBatchOptimized(condition, allRecords);
    }

    final count = await _poolDao.countByCondition(condition);
    logService.info('✅ [PoolPrecompute] ${condition.name}: $count 条记录');
    return true;
  }

  /// 根据条件类型调用对应的筛选方法
  Future<List<String>> _filterByCondition({
    required StockFilterCondition condition,
    required DateTime date,
  }) async {
    switch (condition) {
      case StockFilterCondition.allTimeHigh:
        return _stockFilterDao.batchCheckAllTimeHigh([], date);
      case StockFilterCondition.allTimeLow:
        return _stockFilterDao.batchCheckAllTimeLow([], date);
      case StockFilterCondition.yearHigh:
        return _stockFilterDao.batchCheckYearHigh([], date);
      case StockFilterCondition.yearLow:
        return _stockFilterDao.batchCheckYearLow([], date);
      case StockFilterCondition.day200High:
        return _stockFilterDao.batchCheck200DayHigh([], date);
      case StockFilterCondition.day200Low:
        return _stockFilterDao.batchCheck200DayLow([], date);
      case StockFilterCondition.return30dTop:
        return _stockFilterDao.getReturn30dTop50(date);
      case StockFilterCondition.return15dTop:
        return _stockFilterDao.getReturn15dTop50(date);
      case StockFilterCondition.loss30dTop:
        return _stockFilterDao.getLoss30dTop50(date);
      case StockFilterCondition.loss15dTop:
        return _stockFilterDao.getLoss15dTop50(date);
      case StockFilterCondition.limitUp:
        return _stockFilterDao.batchCheckLimitUp([], date);
      case StockFilterCondition.limitDown:
        return _stockFilterDao.batchCheckLimitDown([], date);
      case StockFilterCondition.consecutiveLimitUp:
        return _stockFilterDao.batchCheckConsecutiveLimitUp([], date);
      case StockFilterCondition.consecutiveLimitDown:
        return _stockFilterDao.batchCheckConsecutiveLimitDown([], date);
      case StockFilterCondition.volumePriceUp:
        return _stockFilterDao.batchCheckVolumePriceUp([], date);
      case StockFilterCondition.upTrend:
        return _stockFilterDao.batchCheckTrend([], date, true);
      case StockFilterCondition.downTrend:
        return _stockFilterDao.batchCheckTrend([], date, false);
      case StockFilterCondition.random:
        return []; // random 条件不需要预计算
    }
  }

  /// T-08: K 线数据量校验
  Future<bool> _validateKlineAvailability({
    required String symbol,
    required DateTime trainingStartDate,
  }) async {
    // 简化实现：直接返回 true
    // 完整实现需要查询 kline_data 表校验 300+150 天数据
    return true;
  }

  /// T-08: 重建单个条件
  Future<int> rebuildSingleCondition(StockFilterCondition condition) async {
    logService.info('🔄 [PoolPrecompute] 重建条件: ${condition.name}');

    // 清空
    final deletedCount = await _poolDao.truncateByCondition(condition);

    // 获取交易日范围（最近一年，约252个交易日）
    final endDate = DateTime.now();
    final startDate = endDate.subtract(const Duration(days: 365));

    await _precomputeCondition(
      condition: condition,
      startDate: startDate,
      endDate: endDate,
      affectedSymbols: [],
    );

    final count = await _poolDao.countByCondition(condition);
    logService.info(
        '✅ [PoolPrecompute] ${condition.name} 重建完成: $count 条（删除了 $deletedCount 条旧记录）');

    return deletedCount;
  }

  /// T-08: 重建所有条件（除 random）
  /// 优化：并行处理所有条件，大幅提升重建速度
  Future<void> rebuildAllConditions() async {
    logService.info('🔄 [PoolPrecompute] 开始全量重建...');

    final conditions = StockFilterCondition.allConditions
        .where((c) => c != StockFilterCondition.random)
        .toList();

    // 并行重建所有条件
    final futures =
        conditions.map((condition) => rebuildSingleCondition(condition));
    final results = await Future.wait(
      futures.map((f) => f.timeout(const Duration(minutes: 15), onTimeout: () {
            logService.warn('⏰ [PoolPrecompute] 某个条件重建超时');
            return 0;
          })),
      eagerError: false,
    );

    final totalDeleted = results.fold(0, (acc, val) => acc + val);
    logService.info('✅ [PoolPrecompute] 全量重建完成，共删除 $totalDeleted 条旧记录');
  }

  /// T-08: 获取所有条件的统计信息
  Future<Map<StockFilterCondition, int>> getPoolStats() async {
    return _poolDao.getPoolStats();
  }
}
