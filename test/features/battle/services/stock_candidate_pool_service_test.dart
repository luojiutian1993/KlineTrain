// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/tables/tables.dart';
import 'package:kline_trainer/data/repositories/kline_repository.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';
import 'package:drift/native.dart';

void main() {
  group('StockCandidatePoolService.markUsed + _usedSymbols 跟踪', () {
    setUp(() {
      final service = StockCandidatePoolService.instance;
      service.clearUsed();
      service.clear();
    });

    test('调用 markUsed 后 getUsedSymbols 包含该 symbol', () {
      final service = StockCandidatePoolService.instance;
      service.markUsed('600519');
      final used = service.getUsedSymbols();
      expect(used.contains('600519'), isTrue);
    });

    test('多次 markUsed 同一 symbol，getUsedSymbols 大小不变（Set 自动去重）', () {
      final service = StockCandidatePoolService.instance;
      service.markUsed('600519');
      service.markUsed('600519');
      service.markUsed('600519');

      final used = service.getUsedSymbols();
      expect(used.length, 1);
      expect(used.contains('600519'), isTrue);
    });

    test('clearUsed 后 getUsedSymbols 为空 Set', () {
      final service = StockCandidatePoolService.instance;
      service.markUsed('600519');
      service.markUsed('600000');
      expect(service.getUsedSymbols().length, 2);

      service.clearUsed();
      expect(service.getUsedSymbols(), isEmpty);
    });
  });

  group('StockCandidatePoolService.pickRandomStartDate', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('传入 symbol 返回的 DateTime 介于该股票 T_first+33 和 T_last-150 之间', () async {
      // 插入 500 天测试数据，baseDate 是第一天
      final baseDate = DateTime(2024, 1, 1);
      await _insertKlineData(db, '600519', 'XSHG', 500, baseDate);

      // 先验证 db 数据已正确插入
      final dbData =
          await db.klineDao.getKlineData('600519', 'day', limit: 1000);
      expect(dbData.length, 500);
      expect(dbData.first.tradeDate.year, 2024);
      expect(dbData.first.tradeDate.month, 1);
      expect(dbData.first.tradeDate.day, 1);
      expect(dbData.last.tradeDate.year, 2025);
      // 500 天后：2024-01-01 + 499 = 2025-05-14
      expect(dbData.last.tradeDate.day, 14);

      final repository = KlineRepository.forTesting(db);
      final service =
          StockCandidatePoolService.forTesting(repository: repository);
      service.clearUsed();
      service.clear();

      final result = await service.pickRandomStartDate(symbol: '600519');

      expect(result, isNotNull);
      // T_first = baseDate（第 0 天）
      // T_last = baseDate + 499 天（第 499 天）
      final tFirst = baseDate;
      final tLast = baseDate.add(const Duration(days: 499));
      final minAllowed = tFirst.add(const Duration(days: 33));
      final maxAllowed = tLast.subtract(const Duration(days: 150));

      // 范围 [T_first+33, T_last-150]
      expect(result!.isAfter(minAllowed.subtract(const Duration(seconds: 1))),
          isTrue,
          reason: 'result=$result 应在 minAllowed=$minAllowed 之后');
      expect(
          result.isBefore(maxAllowed.add(const Duration(seconds: 1))), isTrue,
          reason: 'result=$result 应在 maxAllowed=$maxAllowed 之前');
    });

    test('传入无数据的 symbol 抛 ArgumentError', () async {
      final repository = KlineRepository.forTesting(db);
      final service =
          StockCandidatePoolService.forTesting(repository: repository);
      service.clearUsed();
      service.clear();

      expect(
        () => service.pickRandomStartDate(symbol: 'NONEXISTENT'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('StockCandidatePoolService.refillPool', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('池中 14 只 + refillPool(targetSize: 15) → 池容量恢复为 15', () async {
      // 准备 20 只数据充足的股票（足够补到 15 只）
      final baseDate = DateTime(2024, 1, 1);
      for (int i = 0; i < 20; i++) {
        final sym = '60000${i.toString().padLeft(2, '0')}';
        await _insertKlineData(db, sym, 'XSHG', 500, baseDate);
      }

      final repository = KlineRepository.forTesting(db);
      final service = StockCandidatePoolService.forTesting(
        repository: repository,
        klineDb: db,
      );
      service.clearUsed();
      service.clear();

      // 构建 14 只的池
      await service.buildRandomPool(size: 14);
      expect(service.activeSize, 14);

      // 异步补到 15
      await service.refillPool(targetSize: 15);
      expect(service.activeSize, greaterThanOrEqualTo(15));
    });

    test('池中 15 只 + refillPool → 池容量不变（无重复添加）', () async {
      final baseDate = DateTime(2024, 1, 1);
      for (int i = 0; i < 20; i++) {
        final sym = '60000${i.toString().padLeft(2, '0')}';
        await _insertKlineData(db, sym, 'XSHG', 500, baseDate);
      }

      final repository = KlineRepository.forTesting(db);
      final service = StockCandidatePoolService.forTesting(
        repository: repository,
        klineDb: db,
      );
      service.clearUsed();
      service.clear();

      await service.buildRandomPool(size: 15);
      final beforeSize = service.activeSize;
      expect(beforeSize, 15);

      await service.refillPool(targetSize: 15);
      expect(service.activeSize, 15); // 不变
    });

    test('候选池耗尽 + refillPool → 静默返回，池容量不变', () async {
      // 只有 2 只数据充足的股票
      final baseDate = DateTime(2024, 1, 1);
      await _insertKlineData(db, '600519', 'XSHG', 500, baseDate);
      await _insertKlineData(db, '600000', 'XSHG', 500, baseDate);

      final repository = KlineRepository.forTesting(db);
      final service = StockCandidatePoolService.forTesting(
        repository: repository,
        klineDb: db,
      );
      service.clearUsed();
      service.clear();

      await service.buildRandomPool(size: 2);
      expect(service.activeSize, 2);

      // 标记 2 只都用了
      service.markUsed('600519');
      service.markUsed('600000');

      // refillPool 应静默返回（候选池耗尽）
      await service.refillPool(targetSize: 15);
      // 池容量保持（不会添加新股票）
      expect(service.activeSize, 2);
    });
  });

  group('StockCandidatePoolService.buildRandomPool 容量升级 + 降级', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('数据库有 30 只 + buildRandomPool(size: 15) → 池容量 == 15（截断到 size）',
        () async {
      final baseDate = DateTime(2024, 1, 1);
      for (int i = 0; i < 30; i++) {
        final sym = '6000${i.toString().padLeft(3, '0')}';
        await _insertKlineData(db, sym, 'XSHG', 500, baseDate);
      }

      final service = StockCandidatePoolService.forTesting(klineDb: db);
      service.clearUsed();
      service.clear();

      final result = await service.buildRandomPool(size: 15);
      expect(result.length, 15);
      expect(service.activeSize, 15);
    });

    test('数据库有 8 只 + buildRandomPool(size: 15) → 池容量 == 8（降级到实际数）', () async {
      final baseDate = DateTime(2024, 1, 1);
      for (int i = 0; i < 8; i++) {
        final sym = '6000${i.toString().padLeft(3, '0')}';
        await _insertKlineData(db, sym, 'XSHG', 500, baseDate);
      }

      final service = StockCandidatePoolService.forTesting(klineDb: db);
      service.clearUsed();
      service.clear();

      final result = await service.buildRandomPool(size: 15);
      expect(result.length, 8); // 降级：返回实际可用数
      expect(service.activeSize, 8);
    });

    test('数据库无股票 + buildRandomPool(size: 15) → 返回空 List', () async {
      // 不插入任何数据
      final service = StockCandidatePoolService.forTesting(klineDb: db);
      service.clearUsed();
      service.clear();

      final result = await service.buildRandomPool(size: 15);
      expect(result, isEmpty);
      expect(service.activeSize, 0);
    });

    test('返回的 List 中 symbol 互不重复', () async {
      final baseDate = DateTime(2024, 1, 1);
      for (int i = 0; i < 20; i++) {
        final sym = '6000${i.toString().padLeft(3, '0')}';
        await _insertKlineData(db, sym, 'XSHG', 500, baseDate);
      }

      final service = StockCandidatePoolService.forTesting(klineDb: db);
      service.clearUsed();
      service.clear();

      final result = await service.buildRandomPool(size: 15);
      expect(result.length, 15);
      final symbols = result.map((c) => c.symbol).toSet();
      expect(symbols.length, result.length, reason: 'symbol 集合大小应等于列表大小');
    });
  });
}

/// 辅助方法：插入指定天数的测试K线数据
Future<void> _insertKlineData(
  AppDatabase db,
  String symbol,
  String marketCode,
  int days,
  DateTime baseDate,
) async {
  for (int i = 0; i < days; i++) {
    final date = baseDate.add(Duration(days: i));
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await db.customStatement(
      'INSERT INTO kline_data (symbol, market_code, period, trade_date, open, high, low, close, volume, amount) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        symbol,
        marketCode,
        'day',
        dateStr,
        100.0,
        110.0,
        90.0,
        105.0,
        1000000.0,
        100000000.0,
      ],
    );
  }
}
