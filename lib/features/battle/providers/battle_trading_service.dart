import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/position_lot.dart';
import 'package:kline_trainer/shared/constants/app_strings.dart';
import 'package:kline_trainer/shared/notifiers/training_notifier.dart';

/// 交易服务 - 负责买卖操作、清算、记录保存等
class BattleTradingService {
  /// 执行买入操作
  (
    bool success,
    double newBalance,
    double newPositionQuantity,
    double newPositionCost,
    List<PositionLot> newPositionLots,
    TradePoint? newTradePoint
  ) buy(
    BattleState state,
    double price,
    double quantity,
  ) {
    if (state.isReplayMode)
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        null
      );
    if (quantity <= 0)
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        null
      );

    // 验证是否有足够余额
    final cost = price * quantity;
    if (cost > state.accountBalance) {
      print(
          '🔴 [BattleTradingService] buy: 余额不足，需要 $cost，可用 ${state.accountBalance}');
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        null
      );
    }

    final newTradePoint = TradePoint(
      index: state.currentDayIndex,
      price: price,
      isBuy: true,
      label:
          '${AppStrings.tradeBuyLabel}${state.tradePoints.where((t) => t.isBuy).length + 1}',
      date: state.currentKline?.dateTime ?? DateTime.now(),
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    final newPositionCost = state.positionCost + cost;
    final newPositionQuantity = state.positionQuantity + quantity;

    // FIFO: 添加新批次
    final newPositionLots = List<PositionLot>.from(state.positionLots)
      ..add(PositionLot(price: price, quantity: quantity));

    print('🔵 [BattleTradingService] buy: 价格=$price, 数量=$quantity, 成本=$cost');
    print(
        '🔵 [BattleTradingService] buy: 新持仓数量=$newPositionQuantity, 新总成本=$newPositionCost');

    return (
      true,
      state.accountBalance - cost,
      newPositionQuantity,
      newPositionCost,
      newPositionLots,
      newTradePoint
    );
  }

  /// 执行卖出操作 (FIFO算法)
  (
    bool success,
    double newBalance,
    double newPositionQuantity,
    double newPositionCost,
    List<PositionLot> newPositionLots,
    double profit,
    TradePoint? newTradePoint
  ) sell(
    BattleState state,
    double price,
    double quantity,
  ) {
    if (state.isReplayMode || !state.hasPosition) {
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        0,
        null
      );
    }
    if (quantity <= 0) {
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        0,
        null
      );
    }
    if (quantity > state.positionQuantity) {
      print(
          '🔴 [BattleTradingService] sell: 卖出数量超过持仓，想要卖出 $quantity，持仓 ${state.positionQuantity}');
      return (
        false,
        state.accountBalance,
        state.positionQuantity,
        state.positionCost,
        state.positionLots,
        0,
        null
      );
    }

    // FIFO算法：按买入顺序依次卖出
    double remainingSellQuantity = quantity;
    double sellCost = 0.0;
    final newPositionLots = <PositionLot>[];

    for (final lot in state.positionLots) {
      if (remainingSellQuantity <= 0) {
        // 卖出完成，剩余批次全部保留
        newPositionLots.add(lot);
        continue;
      }

      if (lot.quantity <= remainingSellQuantity) {
        // 该批次全部卖出
        sellCost += lot.cost;
        remainingSellQuantity -= lot.quantity;
        // 不添加到新批次列表
      } else {
        // 该批次部分卖出
        sellCost += lot.price * remainingSellQuantity;
        newPositionLots
            .add(lot.copyWith(quantity: lot.quantity - remainingSellQuantity));
        remainingSellQuantity = 0;
      }
    }

    final sellRevenue = price * quantity;
    final profit = sellRevenue - sellCost;

    // 计算新的持仓数量和总成本
    final newPositionQuantity = state.positionQuantity - quantity;
    final newPositionCost =
        newPositionLots.fold(0.0, (sum, lot) => sum + lot.cost);

    final newTradePoint = TradePoint(
      index: state.currentDayIndex,
      price: price,
      isBuy: false,
      label:
          '${AppStrings.tradeSellLabel}${state.tradePoints.where((t) => !t.isBuy).length + 1}',
      date: state.currentKline?.dateTime ?? DateTime.now(),
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    print(
        '🔵 [BattleTradingService] sell (FIFO): 价格=$price, 数量=$quantity, 收入=$sellRevenue');
    print('🔵 [BattleTradingService] sell (FIFO): 卖出成本=$sellCost, 利润=$profit');
    print(
        '🔵 [BattleTradingService] sell (FIFO): 剩余批次=${newPositionLots.length}');

    return (
      true,
      state.accountBalance + sellRevenue,
      newPositionQuantity,
      newPositionCost,
      newPositionLots,
      profit,
      newTradePoint
    );
  }

  /// 执行清算操作
  (
    double newBalance,
    double newPositionQuantity,
    double newPositionCost,
    double profit,
    TradePoint? liquidationTrade
  ) liquidateAllPositions(
    BattleState state,
    double price,
    int index,
  ) {
    final quantity = state.positionQuantity;
    if (quantity <= 0) {
      return (state.accountBalance, 0, 0, 0, null);
    }

    final sellRevenue = price * quantity;
    final profit = sellRevenue - state.positionCost;

    print(
        '🔵 [BattleTradingService] 准备清算: 数量=$quantity, 成本=${state.positionCost}, 营收=$sellRevenue, 利润=$profit');

    final liquidationTrade = TradePoint(
      index: index,
      price: price,
      isBuy: false,
      label: '${AppStrings.tradeSellLabel}清算',
      date: state.allKlineData.isNotEmpty
          ? state.allKlineData[index].dateTime
          : DateTime.now(),
      tradeId: state.tradePoints.length,
      quantity: quantity.toInt(),
    );

    return (state.accountBalance + sellRevenue, 0, 0, profit, liquidationTrade);
  }

  /// 计算盈利次数
  int calculateWinCount(List<TradePoint> tradePoints) {
    final buyPoints = tradePoints.where((p) => p.isBuy).toList();
    final sellPoints = tradePoints.where((p) => !p.isBuy).toList();

    if (sellPoints.isEmpty) return 0;

    int winCount = 0;
    int buyIndex = 0;

    for (final sell in sellPoints) {
      if (buyIndex < buyPoints.length) {
        final buy = buyPoints[buyIndex];
        if (sell.price > buy.price) {
          winCount++;
        }
        buyIndex++;
      }
    }

    return winCount;
  }

  /// 保存训练记录
  Future<int> saveTrainingRecord(
    BattleState state,
    List<TradePoint> tradePoints,
    List<KlineModel> allKlineData,
    int trainingEndIndex,
  ) async {
    final dbService = DatabaseService.instance;
    final now = DateTime.now();
    const defaultUserId = 1;

    final finalCapital = state.accountBalance + state.positionValue;
    final profitRate = state.initialBalance > 0
        ? (state.totalProfitLoss / state.initialBalance) * 100
        : 0.0;
    final winCount = calculateWinCount(tradePoints);
    final winRate =
        tradePoints.isEmpty ? 0.0 : winCount / tradePoints.length * 100;

    final endDate =
        allKlineData.isNotEmpty ? allKlineData[trainingEndIndex].dateTime : now;

    final sessionId = await dbService.trainingDao.createSession(
      TrainingSessionsCompanion.insert(
        userId: defaultUserId,
        symbol: state.currentSymbol,
        marketCode: state.currentMarketCode,
        period: 'day',
        startDate: state.trainingStartDate ??
            endDate.subtract(Duration(days: state.trainingDays)),
        endDate: endDate,
        status: 'completed',
        initialCapital: Value(state.initialBalance),
        currentCapital: Value(finalCapital),
        totalProfit: Value(state.totalProfitLoss),
        profitRate: Value(profitRate),
        tradeCount: Value(tradePoints.length),
        winCount: Value(winCount),
        winRate: Value(winRate),
        createdAt: Value(now),
      ),
    );

    for (final point in tradePoints) {
      final tradeDateStr = DateFormat('yyyy-MM-dd').format(point.date);
      await dbService.trainingDao.addTrade(
        TradesCompanion.insert(
          sessionId: sessionId,
          userId: defaultUserId,
          symbol: state.currentSymbol,
          marketCode: state.currentMarketCode,
          type: point.isBuy ? AppStrings.tradeBuy : AppStrings.tradeSell,
          price: point.price,
          quantity: point.quantity.toInt(),
          amount: point.price * point.quantity,
          tradeDate: tradeDateStr,
          createdAt: Value(now),
        ),
      );
      print(
          '🔵 [BattleTradingService] 保存交易: ${point.isBuy ? "买入" : "卖出"} $tradeDateStr price=${point.price}');
    }

    print('✅ [BattleTradingService] 训练记录已保存: sessionId=$sessionId');

    TrainingNotifier.instance.notifyTrainingSaved();

    return sessionId;
  }
}
