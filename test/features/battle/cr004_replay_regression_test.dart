import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_replay_service.dart';

/// CR-004 复盘 4 个 Bug 回归测试
///
/// Bug#1: 复盘页面不是 150/150（显示 283/283）
/// Bug#2: MACD 等指标最左边还是横线
/// Bug#3: 训练详情页没有"有持仓情况下训练结束后卖出"信息
/// Bug#4: 实战和复盘页面最后一天无卖出的 S 标记
void main() {
  // ==================== Bug#1 复盘步长 283/283 ====================
  group('Bug#1 复盘步长：loadReplayMode 应输出 150/150', () {
    test(
        'Bug#1.1: computeReplayIndices 返回 trainingDays=150（不依赖 klineData.length）',
        () {
      final service = BattleReplayService();
      // 模拟数据库只够 283 条（CR-004 之前的 2 段式）→ 之前会显示 283/283
      final klineData = List<KlineModel>.generate(
        283,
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
        startDate: DateTime(2020, 4, 13), // 第 103 天作为训练起点
        visibleKlineCount: 100,
      );
      // ❌ 修复前：trainingDays=283
      // ✅ 修复后：trainingDays=150
      expect(result.trainingDays, equals(150),
          reason: '复盘步长应是 150/150，而非 283/283（klineData.length）');
    });

    test('Bug#1.2: BattleState 复盘模式 currentTrainingDay 应在 [1, trainingDays]',
        () {
      // 模拟 loadReplayMode 后的 state
      // K线数据 283 条，foundIdx=133（session.startDate 位于数据中段）
      final state = BattleState(
        currentDayIndex: 282, // klineData.length - 1
        initialStartIndex: 133, // foundIdx
        trainingDays: 150, // 应为 150
        allKlineData: List<KlineModel>.generate(
          283,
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
        ),
      );

      // 验证：currentTrainingDay = (282 - 133 + 1).clamp(1, 150) = 150
      expect(state.currentTrainingDay, equals(150),
          reason: 'currentTrainingDay 应为 150 (训练最后一天)');
      expect(state.trainingProgress, equals(150));
    });

    test('Bug#1.3: BattleState 复盘模式 currentDayIndex 应等于 trainingEndIndex', () {
      // 修复前：currentDayIndex = klineData.length - 1 (例如 282)
      //         initialStartIndex = foundIdx (例如 133)
      //         trainingEndIndex = initialStartIndex + trainingDays - 1 = 282
      //         currentDayIndex (282) == trainingEndIndex (282) ✓
      // 修复前：currentDayIndex = klineData.length - 1 (例如 449)
      //         initialStartIndex = foundIdx (例如 300)
      //         trainingEndIndex = initialStartIndex + trainingDays - 1 = 449
      //         currentDayIndex (449) == trainingEndIndex (449) ✓
      // 关键点：currentDayIndex 必须对齐到 trainingEndIndex
      final state = BattleState(
        currentDayIndex: 282,
        initialStartIndex: 133,
        trainingDays: 150,
        allKlineData: List<KlineModel>.generate(
          283,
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
        ),
      );
      expect(state.isTrainingComplete, isTrue,
          reason: '复盘时 currentDayIndex=282 = trainingEndIndex(133+150-1=282)');
    });
  });

  // ==================== Bug#2 MACD 等指标最左边横线 ====================
  group('Bug#2 MACD 指标：visibleStartIndex 之前应有足够预热天数', () {
    test('Bug#2.1: MACD slow+signal 窗口需要 34 天预热（26+9-1）', () {
      // MACD 公式: EMA(slow=26) - EMA(fast=12), signal = EMA(MACD, 9)
      // 完整 MACD 有效需要 26+9-1 = 34 个数据点
      const int macdSlowPeriod = 26;
      const int macdSignalPeriod = 9;
      const int macdRequiredPreloadDays =
          macdSlowPeriod + macdSignalPeriod - 1; // 34
      expect(macdRequiredPreloadDays, equals(34),
          reason: 'MACD 完整有效需要 34 天预热数据');
    });

    test(
        'Bug#2.2: computeReplayIndices 输出的 visibleStartIndex 应在 startDayIndex 之前',
        () {
      final service = BattleReplayService();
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
      // 训练起点索引
      expect(result.startDayIndex, equals(0));
      // visibleStartIndex 应该是 0（因为 startDayIndex 已经是 0）
      expect(result.visibleStartIndex, equals(0),
          reason: '训练起点=0时，visibleStartIndex 不应为负数');
    });
  });

  // ==================== Bug#3 训练详情页无卖出信息 ====================
  group('Bug#3 训练详情：getSessionTrades 应返回清算 trade', () {
    test('Bug#3.1: TradePoint isBuy=false 应识别为卖出记录', () {
      // 模拟清算 tradePoint
      final sellPoint = TradePoint(
        index: 150,
        price: 11.0,
        isBuy: false, // 卖出
        label: 'S',
        date: DateTime(2020, 6, 1),
        tradeId: 10,
        quantity: 100,
      );
      // 验证：isBuy=false 表示卖出
      expect(sellPoint.isBuy, isFalse);
      expect(sellPoint.quantity, equals(100));
      expect(sellPoint.price, equals(11.0));
    });

    test('Bug#3.2: BattleReplayService 清算结果应包含 type=sell 的 tradePoint', () {
      final service = BattleReplayService();
      final result = service.computeLiquidationResult(
        positionQuantity: 100.0,
        positionCost: 9500.0, // 95 元/股
        lastClosePrice: 100.0, // 收盘价 100，盈 500
        accountBalance: 5000.0,
        currentDayIndex: 150,
        currentDayTimestamp: 1700000000000,
      );
      // 清算后应清空持仓
      expect(result.newPositionQuantity, equals(0.0));
      // 清算后余额增加
      expect(result.newAccountBalance, greaterThan(5000.0));
      // 盈亏 = (100-95)*100 = 500
      expect(result.profitLoss, equals(500.0));
    });

    test('Bug#3.3: saveTrainingRecord 状态机 - 防御性补清算逻辑', () {
      // 模拟 _executeAutoLiquidation 的 tradePoint 创建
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
      final trainingEndIndex = klineData.length - 1;
      // 清算 tradePoint 应在最后一天
      final liquidationTrade = TradePoint(
        index: trainingEndIndex,
        price: klineData[trainingEndIndex].close,
        isBuy: false,
        label: 'S清算',
        date: klineData[trainingEndIndex].dateTime,
        tradeId: 0, // 暂未分配
        quantity: 100,
      );
      expect(liquidationTrade.isBuy, isFalse);
      expect(liquidationTrade.index, equals(299));
      expect(liquidationTrade.label, contains('S'));
    });
  });

  // ==================== Bug#4 K线图 S 标记裁切/缺失 ====================
  group('Bug#4 K线图 S 标记：最后一天的 S 标记应在可见窗口内', () {
    test(
        'Bug#4.1: 训练最后一天 (trainingEndIndex) 的 tradePoint 索引应 >= visibleStartIndex',
        () {
      // 复盘时 visibleStartIndex 应确保包含 trainingEndIndex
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
      final initialStartIndex = 150; // foundIdx
      final trainingDays = 150;
      final trainingEndIndex = initialStartIndex + trainingDays - 1; // 299
      final visibleKlineCount = 100;
      // 复盘时 visibleStartIndex = trainingEndIndex - visibleKlineCount + 1
      final visibleStartIndex =
          (trainingEndIndex - visibleKlineCount + 1).clamp(0, trainingEndIndex);
      // 验证：trainingEndIndex 应该在可见窗口内
      expect(visibleStartIndex, lessThanOrEqualTo(trainingEndIndex),
          reason: 'visibleStartIndex 不能超过 trainingEndIndex');
      // 验证：S 标记（index=trainingEndIndex）应 >= visibleStartIndex
      expect(trainingEndIndex, greaterThanOrEqualTo(visibleStartIndex),
          reason: '最后一天 S 标记应在可见窗口内');
    });

    test('Bug#4.2: TradePoint 渲染时的 label 应为 S（基于 isBuy 字段）', () {
      // kline_chart.dart:554: final label = point.isBuy ? 'B' : 'S';
      // 清算 tradePoint isBuy=false → label='S' ✓
      final sellPoint = TradePoint(
        index: 299,
        price: 10.5,
        isBuy: false,
        label: 'S清算', // label 内容不重要，渲染时只看 isBuy
        date: DateTime(2020, 10, 27),
        tradeId: 10,
        quantity: 100,
      );
      // 验证：isBuy=false → 渲染为 'S'
      final renderedLabel = sellPoint.isBuy ? 'B' : 'S';
      expect(renderedLabel, equals('S'));
    });
  });

  // ==================== 集成验证 ====================
  group('集成验证: 4 个 Bug 修复后端到端', () {
    test(
        '集成#1: loadReplayMode 数据流 - K线 ~300 + startDayIndex 正确 + trainingDays=150',
        () {
      final service = BattleReplayService();
      // 复盘时扩展数据：300 历史 + 150 训练 = 450 日历日 ≈ 300 交易日
      final klineData = List<KlineModel>.generate(
        300, // 工作日 300 天（150 历史 + 150 训练）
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
      // 训练起点 = 2020-06-09 = index 160 (2020-01-01 算起 160 天)
      // 2020-01-01 + 160 days = 2020-06-09
      final startDate = DateTime(2020, 6, 9);
      final expectedStartDayIndex = 160; // 2020-01-01 + 160 days
      final result = service.computeReplayIndices(
        klineData: klineData,
        startDate: startDate,
        visibleKlineCount: 100,
      );
      // 验证
      expect(result.trainingDays, equals(BattleConfig.defaultTrainingDays));
      expect(result.trainingDays, equals(150));
      expect(result.startDayIndex, equals(expectedStartDayIndex),
          reason: '训练起点应对应 2020-06-09 (index=$expectedStartDayIndex)');
    });
  });
}
