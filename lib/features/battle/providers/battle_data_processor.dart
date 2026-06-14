import 'dart:math';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/features/battle/services/training_config_service.dart';
import 'package:kline_trainer/data/utils/indicator_calculator.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/services/indicator_cache_service.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

/// 数据处理服务 - 负责K线数据加载、指标计算等
class BattleDataProcessor {
  BattleDataProcessor();

  /// 通用数据切片方法 - 用于消除重复代码
  List<T> getDisplayData<T>(
    List<T> source,
    int currentDayIndex,
    int visibleKlineCount,
    int visibleStartIndex,
    int listLength,
  ) {
    if (listLength == 0 || source.isEmpty) return [];

    final endIndex = (currentDayIndex + 1).clamp(0, listLength);
    final maxStart = (endIndex - visibleKlineCount).clamp(0, endIndex);
    final start = visibleStartIndex.clamp(0, maxStart);

    return source
        .skip(start)
        .take(min(visibleKlineCount, endIndex - start))
        .toList();
  }

  /// 预计算所有指标数据，确保与 K 线数据一一对应
  Map<String, dynamic> precomputeIndicators(List<KlineModel> data) {
    final volumes = data
        .map((d) => VolumeData(volume: d.volume, isUp: d.close >= d.open))
        .toList();

    final closes = data.map((d) => d.close).toList();
    final ma5 = computeFullMA(closes, 5);
    final ma10 = computeFullMA(closes, 10);
    final ma30 = computeFullMA(closes, 30);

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
  List<double> computeFullMA(List<double> data, int period) {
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

  /// 加载K线数据
  ///
  /// CR-004: 3 段式数据加载 = 33 指标预热 + 300 历史背景 + 150 训练周期 = 483
  /// 引用 AppConstants.minKlineDataDays (483) 替代旧 `getRequiredTradingDays() = 283` 的魔数逻辑
  Future<List<KlineModel>> loadKlineData(
    String symbol,
    DateTime? startDate,
  ) async {
    // CR-004: 训练天数、预加载天数、指标前置天数仅作日志使用
    // 实际查询天数统一引用 AppConstants.minKlineDataDays (483)
    final configService = TrainingConfigService(DatabaseService.instance);
    final trainingDays = await configService.getTrainingDays();
    final preloadDays = await configService.getPreloadDays();
    final indicatorPreloadDays = await configService.getIndicatorPreloadDays();

    // CR-004: 总查询天数 = 33 预热 + 300 历史 + 150 训练 = 483
    // 之前为 100 预加载 + 33 指标预热 + 150 训练 = 283（2 段式），已过时
    final totalRequiredDays = AppConstants.minKlineDataDays;

    // 多查询 20 天，保证满足前端需求的天数
    final bufferDays = 20;

    DateTime dataStartTime;
    final dataEndTime = DateTime.now();

    // 估算日历天数：工作日 * 1.5（考虑周末和节假日）
    // 然后加上缓冲天数
    final estimatedCalendarDays = (totalRequiredDays * 1.5).ceil() + bufferDays;

    if (startDate != null) {
      // 从训练起始日期往前推算：历史背景 + 指标前置 + 缓冲
      // CR-004: 改用 historyDays(300) + indicatorPreloadDays(33) = 333
      final historyCalendarDays =
          (BattleConfig.defaultHistoryDays * 1.5).ceil() + bufferDays;
      dataStartTime = startDate.subtract(Duration(days: historyCalendarDays));
    } else {
      dataStartTime =
          dataEndTime.subtract(Duration(days: estimatedCalendarDays));
    }

    logService.debug('🔵 [BattleDataProcessor] 数据加载计算 (CR-004 3 段式):');
    logService.debug('  - 训练天数（工作日）: $trainingDays');
    logService.debug('  - 预加载天数（工作日）: $preloadDays (仅日志)');
    logService.debug('  - 指标前置天数（工作日）: $indicatorPreloadDays');
    logService
        .debug('  - 总交易日: $totalRequiredDays (AppConstants.minKlineDataDays)');
    logService.debug('  - 缓冲天数: $bufferDays');
    logService.debug('  - 估算日历天: $estimatedCalendarDays');
    logService.debug('  - 数据加载范围: $dataStartTime ~ $dataEndTime');

    final repository = KlineRepository();
    List<KlineModel> data = await repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStartTime,
      endTime: dataEndTime,
    );

    if (data.isEmpty) {
      logService.debug('🔴 [BattleDataProcessor] 没有找到K线数据，尝试获取所有数据');
      data = await repository.fetchKlineDataFromDb(
        symbol: symbol,
        period: 'day',
        limit: 10000,
      );

      if (data.isNotEmpty) {
        final firstDate =
            DateTime.fromMillisecondsSinceEpoch(data.first.timestamp);
        final availableDays = dataEndTime.difference(firstDate).inDays;
        logService.debug(
            '⚠️ [BattleDataProcessor] 数据加载范围不足，可用: $availableDays 天，估算需求: $estimatedCalendarDays 天');
      }
    }

    return data;
  }

  /// 按需加载数据
  Future<Map<String, dynamic>?> loadDataForRange({
    required String symbol,
    required int visibleKlineCount,
    required DateTime visibleStart,
    required DateTime visibleEnd,
  }) async {
    final cacheService = IndicatorCacheService();
    final configService = TrainingConfigService(DatabaseService.instance);

    final cacheKey = '${symbol}_$visibleKlineCount';
    final cached = cacheService.get(cacheKey);

    if (cached != null &&
        !visibleStart.isBefore(cached.startDate) &&
        !visibleEnd.isAfter(cached.endDate)) {
      logService.debug('🔵 [BattleDataProcessor] 缓存命中: $cacheKey');
      return {
        'klineData': cached.klineData,
        'indicators': cached.indicators,
      };
    }

    final indicatorPreloadDays = await configService.getIndicatorPreloadDays();
    final dataStart =
        visibleStart.subtract(Duration(days: indicatorPreloadDays));

    logService.debug('🔵 [BattleDataProcessor] 按需加载: $dataStart ~ $visibleEnd');

    final repository = KlineRepository();
    final extendedData = await repository.fetchKlineDataFromDbWithDateRange(
      symbol: symbol,
      period: 'day',
      startTime: dataStart,
      endTime: visibleEnd,
    );

    if (extendedData.isEmpty) {
      return null;
    }

    final indicators = precomputeAllIndicators(extendedData);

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

  /// 预计算所有指标（备用方法）
  Map<String, dynamic> precomputeAllIndicators(List<KlineModel> data) {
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

    logService.debug(
        '🔵 [BattleDataProcessor] 预计算指标: ma5[0..4]=[${ma5.take(5).toList()}], macd[0..4]=[${macdData.take(5).map((m) => m.macd).toList()}]');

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

  /// 生成随机训练起始索引（换股时使用）
  int generateRandomStartIndex(List<KlineModel> data) {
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

  /// 查找起始日索引
  int findStartDayIndex(List<KlineModel> data, DateTime? targetDate) {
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

  /// 检查数据可用性
  Future<bool> checkDataAvailable(String symbol, String marketCode) async {
    try {
      final repository = KlineRepository();
      final data = await repository.fetchKlineDataFromDbWithDateRange(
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

  /// 生成缓存键
  String generateCacheKey(String symbol, int visibleKlineCount) {
    return '${symbol}_$visibleKlineCount';
  }

  /// 检查缓存是否覆盖指定范围
  bool coversRange(
    IndicatorCache cache,
    DateTime requestStart,
    DateTime requestEnd,
  ) {
    return !requestStart.isBefore(cache.startDate) &&
        !requestEnd.isAfter(cache.endDate);
  }
}
