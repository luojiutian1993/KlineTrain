import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/core/enums/stock_filter_condition.dart';
import 'package:kline_trainer/data/models/stock_filter_result_model.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';

void main() {
  setUp(() {
    StockCandidatePoolService.instance.clear();
  });

  group('StockCandidatePoolService - buildFromFilterResult (Task-2.1)', () {
    test('根据筛选结果构建候选池', () {
      final pool = StockCandidatePoolService.instance;
      final items = List.generate(
        10,
        (i) => StockFilterResultModel(
          symbol: 'SH60001$i',
          symbolName: '股票$i',
          marketCode: 'XSHG',
          closePrice: 10.0 + i,
          changePercent: 1.0,
        ),
      );
      final criteria = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
      );

      // 异步转同步
      pool.buildFromFilterResult(items: items, criteria: criteria);

      // 容量上限 5
      expect(pool.currentSize, equals(StockCandidatePoolService.minSize));
    });

    test('筛选结果少于 5 只时,池容量为实际数', () {
      final pool = StockCandidatePoolService.instance;
      final items = [
        StockFilterResultModel(
          symbol: 'SH600001',
          symbolName: '股票1',
          marketCode: 'XSHG',
          closePrice: 10.0,
          changePercent: 1.0,
        ),
        StockFilterResultModel(
          symbol: 'SH600002',
          symbolName: '股票2',
          marketCode: 'XSHG',
          closePrice: 11.0,
          changePercent: 1.0,
        ),
      ];
      final criteria = BattleStockFilterCriteria(
        condition: StockFilterCondition.upTrend,
      );

      pool.buildFromFilterResult(items: items, criteria: criteria);

      expect(pool.currentSize, equals(2));
    });
  });

  group('StockCandidatePoolService - pickNext (Task-2.1)', () {
    test('从候选池取下一只', () async {
      final pool = StockCandidatePoolService.instance;
      final items = List.generate(
        5,
        (i) => StockFilterResultModel(
          symbol: 'SH60001$i',
          symbolName: '股票$i',
          marketCode: 'XSHG',
          closePrice: 10.0,
          changePercent: 1.0,
        ),
      );
      pool.buildFromFilterResult(
        items: items,
        criteria:
            BattleStockFilterCriteria(condition: StockFilterCondition.upTrend),
      );

      final picked = await pool.pickNext();
      expect(picked, isNotNull);
      expect(picked!.symbol, matches(RegExp(r'^SH60001[0-4]$')));
    });

    test('excludeSymbol 时,选出的股票不等于该 symbol', () async {
      final pool = StockCandidatePoolService.instance;
      final items = List.generate(
        5,
        (i) => StockFilterResultModel(
          symbol: 'SH60001$i',
          symbolName: '股票$i',
          marketCode: 'XSHG',
          closePrice: 10.0,
          changePercent: 1.0,
        ),
      );
      pool.buildFromFilterResult(
        items: items,
        criteria:
            BattleStockFilterCriteria(condition: StockFilterCondition.upTrend),
      );

      final picked = await pool.pickNext(excludeSymbol: 'SH600010');
      expect(picked, isNotNull);
      expect(picked!.symbol, isNot('SH600010'));
    });

    test('候选池耗尽且无法补齐时返回 null', () async {
      final pool = StockCandidatePoolService.instance;
      // 不构建池,直接尝试取
      final picked = await pool.pickNext();
      expect(picked, isNull);
    });
  });

  group('StockCandidatePoolService - markInvalid (Task-5.2)', () {
    test('从候选池移除指定股票', () {
      final pool = StockCandidatePoolService.instance;
      pool.buildFromFilterResult(
        items: List.generate(
          5,
          (i) => StockFilterResultModel(
            symbol: 'SH60001$i',
            symbolName: '股票$i',
            marketCode: 'XSHG',
            closePrice: 10.0,
            changePercent: 1.0,
          ),
        ),
        criteria:
            BattleStockFilterCriteria(condition: StockFilterCondition.upTrend),
      );

      pool.markInvalid('SH600010');
      expect(pool.currentSize, equals(4));
    });
  });
}
