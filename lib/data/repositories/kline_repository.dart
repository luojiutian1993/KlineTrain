// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:math';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:kline_trainer/data/api/kline_api.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/utils/indicator_calculator.dart';
import 'package:kline_trainer/data/services/cache/cache_manager.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

part 'kline_repository.g.dart';

@riverpod
KlineRepository klineRepository(KlineRepositoryRef ref) {
  return KlineRepository();
}

class KlineRepository {
  final KlineApi? _api;
  final CacheManager _cacheManager = CacheManager();
  DatabaseService? _dbService;
  // K线数据范围缓存: symbol_period_start_end -> List<KlineModel>
  final Map<String, List<KlineModel>> _klineRangeCache = {};

  /// 工厂方法：注入指定 AppDatabase（仅用于测试）
  /// REQ-056: 换股随机性与上证走势同步 — pickRandomStartDate 测试需要
  static KlineRepository forTesting(AppDatabase db) {
    return KlineRepository._(db);
  }

  /// 私有构造：仅供 forTesting 使用
  KlineRepository._(AppDatabase testDb) : _api = null {
    _dbService = DatabaseService.fromDatabase(testDb);
  }

  KlineRepository() : _api = KlineApi();

  Future<DatabaseService> _getDbService() async {
    if (_dbService == null) {
      _dbService = DatabaseService.instance;
    }
    return _dbService!;
  }

  Future<List<KlineModel>> fetchKlineDataFromDb({
    String symbol = 'SH600000',
    String period = 'day',
    int limit = 100,
  }) async {
    try {
      final dbService = await _getDbService();
      final dbData = await dbService.klineDao.getKlineData(
        symbol,
        period,
        limit: limit,
      );

      if (dbData.isEmpty) {
        return [];
      }

      return dbData
          .map((item) => KlineModel(
                symbol: item.symbol,
                timestamp: item.tradeDate.millisecondsSinceEpoch,
                open: item.open,
                high: item.high,
                low: item.low,
                close: item.close,
                volume: item.volume,
                turnover: item.amount,
              ))
          .toList();
    } catch (e) {
      return [];
    }
  }

  Future<List<KlineModel>> fetchKlineDataFromDbWithDateRange({
    required String symbol,
    required String period,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    // 优先从内部缓存获取
    final cacheKey =
        '${symbol}_${period}_${startTime.millisecondsSinceEpoch}_${endTime.millisecondsSinceEpoch}';
    final cached = _klineRangeCache[cacheKey];
    if (cached != null) {
      logService.debug(
          '📦 [KlineRepository] 从缓存获取K线范围数据: $symbol, count=${cached.length}');
      return cached;
    }

    logService
        .debug('🔴🔴🔴 [5.Repository查询] fetchKlineDataFromDbWithDateRange 开始');
    logService.debug('🔴🔴🔴 [5.Repository查询] 参数:');
    logService.debug('🔴🔴🔴 [5.Repository查询]   - symbol: $symbol');
    logService.debug('🔴🔴🔴 [5.Repository查询]   - period: $period');
    logService.debug('🔴🔴🔴 [5.Repository查询]   - startTime: $startTime');
    logService.debug('🔴🔴🔴 [5.Repository查询]   - endTime: $endTime');
    try {
      final dbService = await _getDbService();
      logService.debug(
          '🔴🔴🔴 [5.Repository查询] 获取到dbService，调用 klineDao.getKlineDataRange');
      final dbData = await dbService.klineDao.getKlineDataRange(
        symbol,
        period,
        startTime,
        endTime,
      );

      logService
          .debug('🔴🔴🔴 [5.Repository查询] klineDao返回数据: ${dbData.length} 条');
      if (dbData.isEmpty) {
        logService.debug('🔴🔴🔴 [5.Repository查询] 数据为空，返回空列表');
        return [];
      }

      final result = dbData
          .map((item) => KlineModel(
                symbol: item.symbol,
                timestamp: item.tradeDate.millisecondsSinceEpoch,
                open: item.open,
                high: item.high,
                low: item.low,
                close: item.close,
                volume: item.volume,
                turnover: item.amount,
              ))
          .toList();
      logService.debug(
          '🔴🔴🔴 [5.Repository查询] 转换完成，返回 ${result.length} 条KlineModel');

      // 缓存到内部缓存
      _klineRangeCache[cacheKey] = result;
      logService.debug(
          '📦 [KlineRepository] 缓存K线范围数据: $symbol, count=${result.length}');
      return result;
    } catch (e) {
      logService.debug('🔴🔴🔴 [5.Repository查询] 异常: $e');
      return [];
    }
  }

  Future<List<KlineModel>> _aggregateFromDailyData(
      String symbol, String targetPeriod) async {
    try {
      final dbService = await _getDbService();
      List<KlineDataData> aggregatedData;

      switch (targetPeriod) {
        case 'week':
          aggregatedData =
              await dbService.klineDao.aggregateWeeklyKline(symbol);
          break;
        case 'month':
          aggregatedData =
              await dbService.klineDao.aggregateMonthlyKline(symbol);
          break;
        case 'quarter':
          aggregatedData =
              await dbService.klineDao.aggregateQuarterlyKline(symbol);
          break;
        case 'year':
          aggregatedData =
              await dbService.klineDao.aggregateYearlyKline(symbol);
          break;
        default:
          return [];
      }

      if (aggregatedData.isEmpty) {
        return [];
      }

      final result = aggregatedData
          .map((item) => KlineModel(
                symbol: item.symbol,
                timestamp: item.tradeDate.millisecondsSinceEpoch,
                open: item.open,
                high: item.high,
                low: item.low,
                close: item.close,
                volume: item.volume,
                turnover: item.amount,
              ))
          .toList();

      await _saveToDatabase(result, targetPeriod);
      return result;
    } catch (e) {
      return [];
    }
  }

  Future<List<KlineModel>> fetchKlineData({
    String symbol = 'SH600000',
    String timeframe = 'day',
    int limit = 100,
  }) async {
    try {
      final cacheKey = '${symbol}_${timeframe}_$limit';

      final cachedData = await _cacheManager.getWithNamespace<List<KlineModel>>(
        CacheNamespaces.kline,
        cacheKey,
      );
      if (cachedData != null && cachedData.isNotEmpty) {
        return cachedData.take(limit).toList();
      }

      final dbData = await fetchKlineDataFromDb(
        symbol: symbol,
        period: timeframe,
        limit: limit,
      );

      if (dbData.isNotEmpty) {
        if (_validateKlineData(dbData)) {
          await _cacheManager.setWithNamespace(
            CacheNamespaces.kline,
            cacheKey,
            dbData,
            ttl: CacheTtl.medium,
          );
          return dbData.take(limit).toList();
        } else {
          return _generateMockData(symbol, limit);
        }
      }

      if (timeframe != 'day') {
        final aggregatedData = await _aggregateFromDailyData(symbol, timeframe);
        if (aggregatedData.isNotEmpty) {
          if (_validateKlineData(aggregatedData)) {
            await _cacheManager.setWithNamespace(
              CacheNamespaces.kline,
              cacheKey,
              aggregatedData,
              ttl: CacheTtl.medium,
            );
            return aggregatedData.take(limit).toList();
          } else {
            return _generateMockData(symbol, limit);
          }
        }
      }

      if (_api != null) {
        final apiData = await _api.fetchKlineData(
          symbol: symbol,
          timeframe: timeframe,
          limit: limit,
        );

        if (apiData.isNotEmpty) {
          if (_validateKlineData(apiData)) {
            await _saveToDatabase(apiData, timeframe);
            await _cacheManager.setWithNamespace(
              CacheNamespaces.kline,
              cacheKey,
              apiData,
              ttl: CacheTtl.medium,
            );
            return apiData;
          } else {
            return _generateMockData(symbol, limit);
          }
        }

        return _generateMockData(symbol, limit);
      }

      // _api 为 null（测试场景）：直接返回 mock 数据
      return _generateMockData(symbol, limit);
    } catch (e) {
      return _generateMockData(symbol, limit);
    }
  }

  MACDResult calculateMACD(List<KlineModel> data) {
    return IndicatorCalculator.calculateMACD(data);
  }

  BollResult calculateBoll(List<KlineModel> data) {
    return IndicatorCalculator.calculateBoll(data);
  }

  KDJResult calculateKDJ(List<KlineModel> data) {
    return IndicatorCalculator.calculateKDJ(data);
  }

  RSIResult calculateRSI(List<KlineModel> data) {
    return IndicatorCalculator.calculateRSI(data);
  }

  WRResult calculateWR(List<KlineModel> data) {
    return IndicatorCalculator.calculateWR(data);
  }

  Future<void> _saveToDatabase(List<KlineModel> data, String period) async {
    try {
      final dbService = await _getDbService();
      final companions = data.map((item) {
        return KlineDataCompanion.insert(
          symbol: item.symbol,
          marketCode: '',
          period: period,
          tradeDate: DateTime.fromMillisecondsSinceEpoch(item.timestamp),
          open: item.open,
          high: item.high,
          low: item.low,
          close: item.close,
          volume: item.volume,
          amount: item.turnover,
        );
      }).toList();

      await dbService.klineDao.batchInsertKline(companions);
    } catch (e) {}
  }

  Future<List<KlineModel>> fetchRealtimeKline(String symbol) async {
    try {
      if (_api == null) return _generateMockData(symbol, 1);
      return await _api.fetchRealtimeKline(symbol);
    } catch (e) {
      return _generateMockData(symbol, 1);
    }
  }

  Future<bool> hasKlineDataInDb(String symbol, String period) async {
    try {
      final dbService = await _getDbService();
      final count = await dbService.klineDao.countKlineData(symbol, period);
      return count > 0;
    } catch (e) {
      return false;
    }
  }

  List<KlineModel> _generateMockData(String symbol, int count) {
    final data = <KlineModel>[];
    final now = DateTime.now();
    final random = Random(12345);
    double basePrice = 10.0;

    for (int i = count - 1; i >= 0; i--) {
      final timestamp = now.subtract(Duration(days: i)).millisecondsSinceEpoch;
      final open = basePrice + (i % 10 - 5) * 0.1;
      final close = open + (i % 7 - 3) * 0.15;
      final high = close > open ? close + 0.2 : open + 0.2;
      final low = close < open ? close - 0.2 : open - 0.2;

      final baseVolume = 10000000.0;
      final periodicVariation = sin(i / 10) * 3000000.0;
      final randomVariation = (random.nextDouble() - 0.5) * 4000000.0;
      final volume = (baseVolume + periodicVariation + randomVariation).clamp(
        3000000.0,
        30000000.0,
      );

      data.add(
        KlineModel(
          symbol: symbol,
          timestamp: timestamp,
          open: double.parse(open.toStringAsFixed(2)),
          high: double.parse(high.toStringAsFixed(2)),
          low: double.parse(low.toStringAsFixed(2)),
          close: double.parse(close.toStringAsFixed(2)),
          volume: volume,
          turnover: volume * close,
        ),
      );

      basePrice = close;
    }

    return data;
  }

  bool _validateKlineData(List<KlineModel> data) {
    if (data.isEmpty) return false;

    final volumes = data.map((d) => d.volume).toList();
    final minVolume = volumes.reduce((a, b) => a < b ? a : b);
    final maxVolume = volumes.reduce((a, b) => a > b ? a : b);

    if (maxVolume / minVolume < 1.1) {
      return false;
    }

    return true;
  }

  Future<void> clearCache() async {
    await _cacheManager.clearNamespace(CacheNamespaces.kline);
  }

  Future<String> getStockName(String symbol) async {
    try {
      final dbService = await _getDbService();
      final symbolData = await dbService.marketDao.getSymbolByCode(symbol);
      return symbolData?.name ?? symbol;
    } catch (e) {
      return symbol;
    }
  }

  Future<Map<String, String>?> getStockInfo(String symbol) async {
    try {
      final dbService = await _getDbService();
      final symbolData = await dbService.marketDao.getSymbolByCode(symbol);
      if (symbolData == null) return null;
      return {
        'name': symbolData.name,
        'marketCode': symbolData.marketCode,
        'industry': symbolData.industry ?? '',
        'sector': symbolData.sector ?? '',
        'lastPrice': symbolData.lastPrice?.toString() ?? '',
        'change': symbolData.change?.toString() ?? '',
      };
    } catch (e) {
      return null;
    }
  }

  /// 获取数据库中 K 线数据的最新日期
  /// 用于避免 DateTime.now() 与数据日期不匹配的问题
  Future<DateTime?> getLatestDate() async {
    try {
      final dbService = await _getDbService();
      return await dbService.stockFilterDao.getLatestKlineDate();
    } catch (e) {
      return null;
    }
  }
}
