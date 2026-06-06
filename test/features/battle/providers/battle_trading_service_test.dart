import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/position_lot.dart';
import 'package:kline_trainer/features/battle/providers/battle_trading_service.dart';

/// 创建一个测试用的 BattleState
BattleState _makeState({
  double accountBalance = 100000.0,
  double positionQuantity = 0.0,
  double positionCost = 0.0,
  bool isReplayMode = false,
  int currentDayIndex = 50,
  int visibleKlineCount = 60,
  List<TradePoint> tradePoints = const [],
}) {
  // 构造包含足够 K 线的 allKlineData，以便 hasPosition / trainingEndIndex 等 getter 正常工作
  final klineData = List<KlineModel>.generate(
    300,
    (i) => KlineModel(
      symbol: 'TEST',
      timestamp: DateTime(2020, 1, 1)
          .add(Duration(days: i))
          .millisecondsSinceEpoch,
      open: 10.0,
      high: 11.0,
      low: 9.0,
      close: 10.5,
      volume: 1000.0,
      turnover: 10000.0,
    ),
  );

  // 根据 positionCost 和 positionQuantity 自动生成 positionLots，
  // 使其与状态保持一致（FIFO 算法依赖 positionLots）
  final positionLots = positionQuantity > 0 && positionCost > 0
      ? [
          PositionLot(
            price: positionCost / positionQuantity,
            quantity: positionQuantity,
          ),
        ]
      : <PositionLot>[];

  return BattleState(
    accountBalance: accountBalance,
    positionQuantity: positionQuantity,
    positionCost: positionCost,
    positionLots: positionLots,
    isReplayMode: isReplayMode,
    currentDayIndex: currentDayIndex,
    visibleKlineCount: visibleKlineCount,
    tradePoints: tradePoints,
    allKlineData: klineData,
  );
}

void main() {
  group('BattleTradingService - buy', () {
    final service = BattleTradingService();

    test('正常买入：扣减余额、增加持仓', () {
      final state = _makeState(accountBalance: 100000.0);
      final result = service.buy(state, 10.0, 100.0);
      // 成本 = 10 * 100 = 1000
      expect(result.$1, isTrue); // success
      expect(result.$2, equals(99000.0)); // newBalance
      expect(result.$3, equals(100.0)); // newPositionQuantity
      expect(result.$4, equals(1000.0)); // newPositionCost
      expect(result.$6, isNotNull); // newTradePoint
      expect(result.$6!.isBuy, isTrue);
      expect(result.$6!.price, equals(10.0));
    });

    test('买入累积：在已有持仓上累加', () {
      final state = _makeState(
        accountBalance: 100000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      final result = service.buy(state, 12.0, 200.0);
      // 成本 = 12 * 200 = 2400
      expect(result.$1, isTrue);
      expect(result.$2, equals(97600.0));
      expect(result.$3, equals(300.0));
      expect(result.$4, equals(3400.0));
    });

    test('余额不足：拒绝买入', () {
      final state = _makeState(accountBalance: 500.0);
      final result = service.buy(state, 10.0, 100.0);
      // 成本 1000 > 余额 500
      expect(result.$1, isFalse);
      expect(result.$2, equals(500.0));
      expect(result.$3, equals(0.0));
      expect(result.$4, equals(0.0));
      expect(result.$6, isNull);
    });

    test('复盘模式下拒绝买入', () {
      final state = _makeState(accountBalance: 100000.0, isReplayMode: true);
      final result = service.buy(state, 10.0, 100.0);
      expect(result.$1, isFalse);
      expect(result.$2, equals(100000.0));
      expect(result.$6, isNull);
    });

    test('数量为 0：拒绝买入', () {
      final state = _makeState(accountBalance: 100000.0);
      final result = service.buy(state, 10.0, 0.0);
      expect(result.$1, isFalse);
    });

    test('数量为负数：拒绝买入', () {
      final state = _makeState(accountBalance: 100000.0);
      final result = service.buy(state, 10.0, -10.0);
      expect(result.$1, isFalse);
    });

    test('买入价格边界：成本恰好等于余额', () {
      final state = _makeState(accountBalance: 1000.0);
      final result = service.buy(state, 10.0, 100.0);
      expect(result.$1, isTrue);
      expect(result.$2, equals(0.0));
    });

    test('买入生成的 TradePoint 包含正确标签', () {
      final state = _makeState(accountBalance: 100000.0);
      final result = service.buy(state, 10.0, 100.0);
      // label 形如 'B1'（买1）
      expect(result.$6!.label, startsWith('B'));
      expect(result.$6!.isBuy, isTrue);
    });
  });

  group('BattleTradingService - sell', () {
    final service = BattleTradingService();

    test('正常卖出：增加余额、减少持仓、产生利润', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      // 持仓 100 股，成本 1000，均价 10
      // 现在 12 卖出 50 股，收入 600，对应成本 500，利润 100
      final result = service.sell(state, 12.0, 50.0);

      expect(result.$1, isTrue); // success
      expect(result.$2, equals(50600.0)); // newBalance
      expect(result.$3, equals(50.0)); // newPositionQuantity
      expect(result.$4, equals(500.0)); // newPositionCost (剩余)
      expect(result.$6, equals(100.0)); // profit
      expect(result.$7, isNotNull); // newTradePoint
    });

    test('全部卖出：清空持仓', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      final result = service.sell(state, 12.0, 100.0);
      // 收入 1200，成本 1000，利润 200
      expect(result.$1, isTrue);
      expect(result.$2, equals(51200.0));
      expect(result.$3, equals(0.0));
      expect(result.$4, equals(0.0));
      expect(result.$6, equals(200.0));
    });

    test('亏损卖出：利润为负', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      // 8 元卖出 50 股，收入 400，对应成本 500，亏损 100
      final result = service.sell(state, 8.0, 50.0);
      expect(result.$1, isTrue);
      expect(result.$6, equals(-100.0));
    });

    test('复盘模式下拒绝卖出', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
        isReplayMode: true,
      );
      final result = service.sell(state, 12.0, 50.0);
      expect(result.$1, isFalse);
      expect(result.$2, equals(50000.0));
    });

    test('无持仓时拒绝卖出', () {
      final state = _makeState();
      final result = service.sell(state, 12.0, 50.0);
      expect(result.$1, isFalse);
    });

    test('卖出数量超过持仓：拒绝', () {
      final state = _makeState(
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      final result = service.sell(state, 12.0, 200.0);
      expect(result.$1, isFalse);
    });

    test('卖出数量为 0：拒绝', () {
      final state = _makeState(
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      final result = service.sell(state, 12.0, 0.0);
      expect(result.$1, isFalse);
    });
  });

  group('BattleTradingService - liquidateAllPositions', () {
    final service = BattleTradingService();

    test('正常清算：清空持仓、回收资金、产生利润', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      final (newBalance, newPosQty, newPosCost, profit, trade) =
          service.liquidateAllPositions(state, 12.0, 50);

      // 收入 1200，成本 1000，利润 200
      expect(newBalance, equals(51200.0));
      expect(newPosQty, equals(0.0));
      expect(newPosCost, equals(0.0));
      expect(profit, equals(200.0));
      expect(trade, isNotNull);
      expect(trade!.isBuy, isFalse);
      expect(trade.label, contains('清算'));
    });

    test('无持仓时不产生交易', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 0.0,
        positionCost: 0.0,
      );
      final (newBalance, newPosQty, newPosCost, profit, trade) =
          service.liquidateAllPositions(state, 12.0, 50);

      expect(newBalance, equals(50000.0));
      expect(newPosQty, equals(0.0));
      expect(newPosCost, equals(0.0));
      expect(profit, equals(0.0));
      expect(trade, isNull);
    });

    test('亏损清算：利润为负', () {
      final state = _makeState(
        accountBalance: 50000.0,
        positionQuantity: 100.0,
        positionCost: 1000.0,
      );
      // 8 元清算，收入 800，成本 1000，亏损 200
      final (newBalance, _, _, profit, _) =
          service.liquidateAllPositions(state, 8.0, 50);
      expect(newBalance, equals(50800.0));
      expect(profit, equals(-200.0));
    });
  });

  group('BattleTradingService - calculateWinCount', () {
    final service = BattleTradingService();

    TradePoint makeBuy(double price, int idx) => TradePoint(
          index: idx,
          price: price,
          isBuy: true,
          label: 'B$idx',
          date: DateTime(2024, 1, 1),
          tradeId: idx,
          quantity: 100,
        );

    TradePoint makeSell(double price, int idx) => TradePoint(
          index: idx,
          price: price,
          isBuy: false,
          label: 'S$idx',
          date: DateTime(2024, 1, 1),
          tradeId: idx,
          quantity: 100,
        );

    test('没有交易时胜率为 0', () {
      final count = service.calculateWinCount([]);
      expect(count, equals(0));
    });

    test('只有买入没有卖出：胜率为 0', () {
      final points = [makeBuy(10.0, 0), makeBuy(11.0, 1)];
      final count = service.calculateWinCount(points);
      expect(count, equals(0));
    });

    test('全部盈利的卖出', () {
      final points = [
        makeBuy(10.0, 0),
        makeSell(12.0, 1),  // 盈利
        makeBuy(15.0, 2),
        makeSell(18.0, 3),  // 盈利
      ];
      final count = service.calculateWinCount(points);
      expect(count, equals(2));
    });

    test('一半盈利一半亏损', () {
      final points = [
        makeBuy(10.0, 0),
        makeSell(12.0, 1),  // 盈利
        makeBuy(15.0, 2),
        makeSell(13.0, 3),  // 亏损
      ];
      final count = service.calculateWinCount(points);
      expect(count, equals(1));
    });

    test('全部亏损', () {
      final points = [
        makeBuy(10.0, 0),
        makeSell(8.0, 1),   // 亏损
        makeBuy(15.0, 2),
        makeSell(12.0, 3),  // 亏损
      ];
      final count = service.calculateWinCount(points);
      expect(count, equals(0));
    });

    test('买卖配对：卖出数量超过买入时不计入', () {
      final points = [
        makeBuy(10.0, 0),
        makeSell(12.0, 1),
        makeSell(13.0, 2),  // 没有匹配的买入
      ];
      final count = service.calculateWinCount(points);
      expect(count, equals(1));
    });
  });
}
