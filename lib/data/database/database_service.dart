// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:math';
import 'package:drift/drift.dart';
import 'app_database.dart';
import 'daos/daos.dart';
import '../services/stock_data_sync_service.dart';
import '../models/index_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'exceptions/database_exceptions.dart';

enum InitializationStatus {
  uninitialized,
  initializing,
  completed,
  failed,
}

/// 数据库服务单例
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static DatabaseService get instance => _instance;

  /// 工厂方法：注入指定 AppDatabase（仅用于测试）
  /// REQ-056: 换股随机性与上证走势同步 — pickRandomStartDate 测试需要
  static DatabaseService fromDatabase(AppDatabase testDb) {
    return DatabaseService._(testDb);
  }

  /// 私有构造：仅供 fromDatabase 使用
  DatabaseService._(AppDatabase testDb) : db = testDb {
    _status = InitializationStatus.completed;
  }

  DatabaseService._internal();

  late final AppDatabase db;

  InitializationStatus _status = InitializationStatus.uninitialized;
  bool _isInitializing = false;

  InitializationStatus get status => _status;

  bool get isInitialized => _status == InitializationStatus.completed;

  /// 初始化数据库
  /// [maxRetries] 最大重试次数，默认为3次
  /// [initialDelayMs] 初始退避延迟(毫秒)，默认为1000ms
  Future<void> initialize({
    int maxRetries = 3,
    int initialDelayMs = 1000,
  }) async {
    if (_isInitializing) {
      logService.warn('数据库正在初始化中，等待完成...');
      while (_isInitializing) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      if (_status != InitializationStatus.completed) {
        throw DatabaseInitializationException('数据库初始化失败');
      }
      return;
    }

    if (_status == InitializationStatus.completed) {
      logService.info('数据库已初始化完成，跳过初始化');
      return;
    }

    _isInitializing = true;
    _status = InitializationStatus.initializing;

    logService.info('开始初始化数据库服务');
    db = AppDatabase();

    int retryCount = 0;
    while (retryCount < maxRetries) {
      try {
        await _initData();
        _status = InitializationStatus.completed;
        _isInitializing = false;
        logService.info('数据库服务初始化完成');
        return;
      } catch (e) {
        retryCount++;
        if (retryCount >= maxRetries) {
          _status = InitializationStatus.failed;
          _isInitializing = false;
          logService.error('数据库初始化失败，已达到最大重试次数: $maxRetries');
          throw DatabaseInitializationException(
            '数据库初始化失败，已达到最大重试次数',
            cause: e,
          );
        }

        final delayMs = initialDelayMs * pow(2, retryCount - 1);
        logService.warn('数据库初始化失败，正在进行第 $retryCount 次重试，等待 ${delayMs}ms...');
        await Future.delayed(Duration(milliseconds: delayMs.toInt()));
      }
    }

    _isInitializing = false;
    _status = InitializationStatus.failed;
    throw DatabaseInitializationException('数据库初始化失败');
  }

  /// 初始化基础数据
  Future<void> _initData() async {
    try {
      logService.info('开始初始化基础数据');

      await db.configDao.initMarketData();
      logService.info('市场数据初始化成功');

      await db.configDao.initSystemConfigs();
      logService.info('系统配置初始化成功');

      logService.info('基础数据初始化完成');
    } catch (e, stackTrace) {
      logService.error('基础数据初始化失败', error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 检查数据库中是否已经有数据
  Future<bool> _checkHasExistingData() async {
    try {
      // 检查 symbols 表是否有数据
      final symbolCount = await db
          .customSelect(
            'SELECT COUNT(*) as count FROM symbols',
          )
          .getSingle();

      final count = symbolCount.data['count'] as int? ?? 0;

      if (count > 0) {
        logService.info('检测到已有 $count 支股票数据');
        return true;
      }

      // 也可以检查 kline_data 表
      final klineCount = await db
          .customSelect(
            'SELECT COUNT(*) as count FROM kline_data LIMIT 1',
          )
          .getSingle();

      final klineDataCount = klineCount.data['count'] as int? ?? 0;

      if (klineDataCount > 0) {
        logService.info('检测到已有K线数据');
        return true;
      }

      return false;
    } catch (e) {
      // 如果查询失败，可能表还不存在
      logService.warn('检查现有数据失败: $e');
      return false;
    }
  }

  /// 获取数据库实例
  AppDatabase get database => db;

  /// 获取用户DAO
  UserDao get userDao => db.userDao;

  /// 获取K线DAO
  KlineDao get klineDao => db.klineDao;

  /// 获取市场DAO
  MarketDao get marketDao => db.marketDao;

  /// 获取训练DAO
  TrainingDao get trainingDao => db.trainingDao;

  /// 获取交易DAO
  TradeDao get tradeDao => db.tradeDao;

  /// 获取分析DAO
  AnalysisDao get analysisDao => db.analysisDao;

  /// 获取配置DAO
  ConfigDao get configDao => db.configDao;

  /// 获取选股DAO
  StockFilterDao get stockFilterDao => db.stockFilterDao;

  /// 关闭数据库连接
  Future<void> close() async {
    await db.close();
  }

  /// 重置数据库（开发测试用）
  Future<void> reset() async {
    await db.close();
    // 重新初始化
    await initialize();
  }

  /// 获取指数数据
  Future<IndexModel?> getIndexData(
      String symbol, String period, DateTime date) async {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    logService.debug(
        '🔍 [DatabaseService] getIndexData: symbol=$symbol, period=$period, date=$dateStr');

    final result = await (db.select(db.indexData)
          ..where((t) =>
              t.symbol.equals(symbol) &
              t.period.equals(period) &
              t.tradeDate.equals(dateStr)))
        .getSingleOrNull();

    if (result != null) {
      logService.debug(
          '✅ [DatabaseService] getIndexData: 找到数据 close=${result.close}');
    } else {
      logService.debug('❌ [DatabaseService] getIndexData: 未找到数据');
    }

    if (result != null) {
      return IndexModel(
        symbol: result.symbol,
        period: result.period,
        tradeDate: result.tradeDate,
        open: result.open,
        close: result.close,
        high: result.high,
        low: result.low,
        volume: result.volume ?? 0,
        amount: result.amount,
        prevClose: result.prevClose,
        marketCode: result.marketCode,
        indexType: result.indexType,
      );
    }

    return null;
  }

  /// 获取指数数据范围
  Future<List<IndexModel>> getIndexDataRange(
    String symbol,
    String period,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final startDateStr =
        '${startDate.year}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}';
    final endDateStr =
        '${endDate.year}-${endDate.month.toString().padLeft(2, '0')}-${endDate.day.toString().padLeft(2, '0')}';

    final results = await (db.select(db.indexData)
          ..where((t) =>
              t.symbol.equals(symbol) &
              t.period.equals(period) &
              t.tradeDate.isBetweenValues(startDateStr, endDateStr))
          ..orderBy([(t) => OrderingTerm(expression: t.tradeDate)]))
        .get();

    return results
        .map((result) => IndexModel(
              symbol: result.symbol,
              period: result.period,
              tradeDate: result.tradeDate,
              open: result.open,
              close: result.close,
              high: result.high,
              low: result.low,
              volume: result.volume ?? 0,
              amount: result.amount,
              prevClose: result.prevClose,
              marketCode: result.marketCode,
              indexType: result.indexType,
            ))
        .toList();
  }

  /// 获取前一天的指数数据
  Future<IndexModel?> getPreviousIndexData(
      String symbol, String period, DateTime date) async {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final results = await (db.select(db.indexData)
          ..where((t) =>
              t.symbol.equals(symbol) &
              t.period.equals(period) &
              t.tradeDate.isSmallerThan(Constant(dateStr)))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.tradeDate, mode: OrderingMode.desc)
          ])
          ..limit(1))
        .get();

    if (results.isNotEmpty) {
      final result = results.first;
      return IndexModel(
        symbol: result.symbol,
        period: result.period,
        tradeDate: result.tradeDate,
        open: result.open,
        close: result.close,
        high: result.high,
        low: result.low,
        volume: result.volume ?? 0,
        amount: result.amount,
        prevClose: result.prevClose,
        marketCode: result.marketCode,
        indexType: result.indexType,
      );
    }

    return null;
  }
}
