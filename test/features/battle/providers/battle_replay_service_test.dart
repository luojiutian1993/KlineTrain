import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_replay_service.dart';

void main() {
  group('BattleReplayService - shouldEnterReplayMode', () {
    final service = BattleReplayService();

    test('sessionId > 0 应进入复盘模式', () {
      expect(service.shouldEnterReplayMode(sessionId: 1), isTrue);
      expect(service.shouldEnterReplayMode(sessionId: 100), isTrue);
    });

    test('sessionId <= 0 不应进入复盘模式', () {
      expect(service.shouldEnterReplayMode(sessionId: 0), isFalse);
      expect(service.shouldEnterReplayMode(sessionId: -1), isFalse);
    });
  });

  group('BattleReplayService - shouldSkipReplayForEmptyTrades', () {
    final service = BattleReplayService();

    test('交易记录为空 + 最终余额未变化时跳过', () {
      expect(
        service.shouldSkipReplayForEmptyTrades(
          tradeCount: 0,
          initialBalance: 100000.0,
          finalBalance: 100000.0,
        ),
        isTrue,
      );
    });

    test('交易记录为空 + 余额有变化时不跳过', () {
      expect(
        service.shouldSkipReplayForEmptyTrades(
          tradeCount: 0,
          initialBalance: 100000.0,
          finalBalance: 90000.0,
        ),
        isFalse,
      );
    });

    test('有交易记录不跳过', () {
      expect(
        service.shouldSkipReplayForEmptyTrades(
          tradeCount: 1,
          initialBalance: 100000.0,
          finalBalance: 100000.0,
        ),
        isFalse,
      );
    });
  });

  group('BattleReplayService - shouldAutoLiquidate', () {
    final service = BattleReplayService();

    test('有持仓 + 训练结束应自动清算', () {
      expect(
        service.shouldAutoLiquidate(
          hasPosition: true,
          isFinalized: true,
        ),
        isTrue,
      );
    });

    test('无持仓时不自动清算', () {
      expect(
        service.shouldAutoLiquidate(
          hasPosition: false,
          isFinalized: true,
        ),
        isFalse,
      );
    });

    test('未到达训练终点不自动清算', () {
      expect(
        service.shouldAutoLiquidate(
          hasPosition: true,
          isFinalized: false,
        ),
        isFalse,
      );
    });
  });

  group('BattleReplayService - computeLiquidationResult', () {
    final service = BattleReplayService();

    test('正常清算：根据收盘价计算余额和盈亏', () {
      final result = service.computeLiquidationResult(
        positionQuantity: 100.0,
        positionCost: 9500.0, // 平均成本 95
        lastClosePrice: 100.0, // 收盘价 100，盈 500
        accountBalance: 5000.0,
        currentDayIndex: 150,
        currentDayTimestamp: 1700000000000,
      );
      expect(
          result.newAccountBalance, equals(5000.0 + 10000.0)); // 5000 + 100*100
      expect(result.newPositionCost, equals(0.0));
      expect(result.newPositionQuantity, equals(0.0));
      expect(result.profitLoss, equals(500.0)); // (100-95)*100
    });

    test('边界：无持仓不计算', () {
      final result = service.computeLiquidationResult(
        positionQuantity: 0.0,
        positionCost: 0.0,
        lastClosePrice: 100.0,
        accountBalance: 10000.0,
        currentDayIndex: 150,
        currentDayTimestamp: 1700000000000,
      );
      expect(result.newAccountBalance, equals(10000.0));
      expect(result.profitLoss, equals(0.0));
    });
  });

  group('BattleReplayService - computeReplayIndices', () {
    final service = BattleReplayService();

    test('正常情况：基于 startDate 查找索引', () {
      final klineData = List<KlineModel>.generate(
        500, // CR-004-Fix: 500 条数据，确保训练起点查找不会越界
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
      final result = service.computeReplayIndices(
        klineData: klineData,
        startDate: DateTime(2020, 1, 1),
        visibleKlineCount:
            100, // CR-004: 60→100，与 BattleConfig.defaultVisibleKlineCount 一致
      );
      // CR-004-Fix: 训练起点 = foundIdx（即 startDate 在数据数组中的索引）
      // startDate=2020-01-01, 数据从 2020-01-01 开始 → startDayIndex=0
      // 修复前（错误）：max(300, 0) = 300，把训练起点推到数据末尾
      // 修复后（正确）：startDayIndex = 0（即 startDate 在数据数组中的位置）
      expect(result.startDayIndex, equals(0),
          reason:
              'CR-004-Fix: 训练起点应等于 foundIdx,不再使用 max(defaultHistoryDays, foundIdx)');
      expect(result.startDayIndex, lessThan(500));
    });

    test('边界：klineData 为空', () {
      final result = service.computeReplayIndices(
        klineData: const [],
        startDate: DateTime(2020, 1, 1),
        visibleKlineCount: 60,
      );
      expect(result.startDayIndex, equals(0));
      expect(result.initialStartIndex, equals(0));
    });

    // CR-004-Fix: 复盘页面 trainingDays 显示回归测试
    // 期望：ReplayIndices 应包含 trainingDays 字段，值 = BattleConfig.defaultTrainingDays (150)
    test(
        '回归: ReplayIndices.trainingDays 应等于 BattleConfig.defaultTrainingDays (150)',
        () {
      final klineData = List<KlineModel>.generate(
        500,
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
      final result = service.computeReplayIndices(
        klineData: klineData,
        startDate: DateTime(2020, 1, 1),
        visibleKlineCount: 100,
      );
      // ❌ 当前实现 ReplayIndices 没有 trainingDays 字段，期望编译失败
      expect(result.trainingDays, equals(BattleConfig.defaultTrainingDays));
      expect(result.trainingDays, equals(150),
          reason: '训练步长应显示 150/150，而非 klineData.length');
    });
  });

  group('BattleReplayService - isTradePointWithinTrainingRange', () {
    final service = BattleReplayService();

    test('tradePoint 在训练范围内', () {
      expect(
        service.isTradePointWithinTrainingRange(
          tradeDayIndex: 150,
          trainingStartIndex: 100,
          trainingEndIndex: 250,
        ),
        isTrue,
      );
    });

    test('tradePoint 在训练范围之前', () {
      expect(
        service.isTradePointWithinTrainingRange(
          tradeDayIndex: 50,
          trainingStartIndex: 100,
          trainingEndIndex: 250,
        ),
        isFalse,
      );
    });

    test('tradePoint 在训练范围之后', () {
      expect(
        service.isTradePointWithinTrainingRange(
          tradeDayIndex: 300,
          trainingStartIndex: 100,
          trainingEndIndex: 250,
        ),
        isFalse,
      );
    });

    test('tradePoint 正好在边界上', () {
      expect(
        service.isTradePointWithinTrainingRange(
          tradeDayIndex: 100,
          trainingStartIndex: 100,
          trainingEndIndex: 250,
        ),
        isTrue,
      );
      expect(
        service.isTradePointWithinTrainingRange(
          tradeDayIndex: 250,
          trainingStartIndex: 100,
          trainingEndIndex: 250,
        ),
        isTrue,
      );
    });
  });

  group('BattleReplayService - computeFinalSummaryUpdate', () {
    final service = BattleReplayService();

    test('正常：计算最终汇总', () {
      final trades = [
        TradePoint(
          index: 100,
          price: 10.0,
          isBuy: true,
          label: 'B1',
          date: DateTime(2020, 4, 10),
          tradeId: 1,
          quantity: 100,
        ),
        TradePoint(
          index: 150,
          price: 11.0,
          isBuy: false,
          label: 'S1',
          date: DateTime(2020, 5, 30),
          tradeId: 2,
          quantity: 100,
        ),
      ];
      final result = service.computeFinalSummaryUpdate(
        initialBalance: 100000.0,
        finalBalance: 101000.0,
        trades: trades,
      );
      expect(result.totalProfitLoss, equals(1000.0));
      expect(result.winCount, equals(1));
      expect(result.totalTrades, equals(2));
      expect(result.profitRate, equals(0.01));
    });
  });
}
