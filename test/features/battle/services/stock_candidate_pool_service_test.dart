import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';

void main() {
  group('StockCandidatePoolService - 单例与基础属性', () {
    setUp(() {
      StockCandidatePoolService.instance.clear();
    });

    test('instance 为同一实例(单例)', () {
      final a = StockCandidatePoolService.instance;
      final b = StockCandidatePoolService.instance;
      expect(identical(a, b), isTrue);
    });

    test('初始 currentSize 为 0', () {
      expect(StockCandidatePoolService.instance.currentSize, equals(0));
    });

    test('clear() 后 currentSize 为 0', () {
      // 即便之前清空过,再次 clear 也不应抛异常
      StockCandidatePoolService.instance.clear();
      StockCandidatePoolService.instance.clear();
      expect(StockCandidatePoolService.instance.currentSize, equals(0));
    });

    test('markInvalid() 不抛异常', () {
      expect(
        () => StockCandidatePoolService.instance.markInvalid('SH600519'),
        returnsNormally,
      );
    });

    test('markInvalid() 后 currentSize 不变(仅标记,不立即补齐)', () {
      StockCandidatePoolService.instance.markInvalid('SH600519');
      expect(StockCandidatePoolService.instance.currentSize, equals(0));
    });
  });

  group('StockCandidatePoolService - 方法签名存在性', () {
    test('buildRandomPool 存在签名', () {
      // 仅验证签名存在,具体实现在 Task-2.1/5.1
      expect(
        StockCandidatePoolService.instance.buildRandomPool,
        isA<Function>(),
      );
    });

    test('buildFromFilterResult 存在签名', () {
      expect(
        StockCandidatePoolService.instance.buildFromFilterResult,
        isA<Function>(),
      );
    });

    test('pickNext 存在签名', () {
      expect(
        StockCandidatePoolService.instance.pickNext,
        isA<Function>(),
      );
    });
  });

  group('CandidateStock - 模型', () {
    test('构造器正确存储字段', () {
      const stock = CandidateStock(
        symbol: 'SH600519',
        marketCode: 'XSHG',
        symbolName: '贵州茅台',
      );
      expect(stock.symbol, equals('SH600519'));
      expect(stock.marketCode, equals('XSHG'));
      expect(stock.symbolName, equals('贵州茅台'));
    });

    test('symbolName 可选', () {
      const stock = CandidateStock(symbol: 'SH600519', marketCode: 'XSHG');
      expect(stock.symbolName, isNull);
    });
  });
}
