import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_replay_service.dart';

void main() {
  group('BattleScreen - 指标初始化测试', () {
    test('历史缓冲天数应为 300 天 (CR-004)', () {
      // CR-004: historyDays 从 100 调整为 300
      expect(BattleConfig.defaultHistoryDays, equals(300));
    });

    test('历史缓冲天数类型应为 int', () {
      expect(BattleConfig.defaultHistoryDays, isA<int>());
    });
  });

  // CR-004-Fix: 复盘页面端到端集成测试
  group('BattleScreen - 复盘页面集成测试 (CR-004-Fix)', () {
    test('集成: 复盘 K 线数据 450+ 条 + trainingDays=150 步长显示', () {
      // 场景：DB 中保存的 session.startDate=训练开始日，endDate=训练结束日
      // 复盘页面应该：扩展 K 线数据 300 天 + 150 天训练 = 450+ 条
      // 步长显示：currentTrainingDay / trainingDays = N / 150

      final service = BattleReplayService();
      // 模拟 DB 中 450+ 条 K 线（300 历史 + 150 训练）
      final klineData = List<KlineModel>.generate(
        450,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: DateTime(2020, 1, 1)
              .add(Duration(days: i))
              .millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.0 + (i * 0.01),
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );

      // session.startDate = 训练周期开始日（第 300 根 K 线）
      final sessionStartDate =
          DateTime.fromMillisecondsSinceEpoch(klineData[300].timestamp);

      final result = service.computeReplayIndices(
        klineData: klineData,
        startDate: sessionStartDate,
        visibleKlineCount: 100,
      );

      // 验证 1：步长显示 = 150/150（关键）
      expect(result.trainingDays, equals(150),
          reason: '步长应显示 150/150，而非 klineData.length/len');
      expect(result.trainingDays, equals(BattleConfig.defaultTrainingDays));

      // 验证 2：startDayIndex 命中训练周期开始日附近
      // session.startDate 正好是 klineData[300]，computeReplayIndices 用 foundIdx (= 300)
      // CR-004-Fix: 不再使用 max(defaultHistoryDays, foundIdx), 直接用 foundIdx
      expect(result.startDayIndex, equals(300),
          reason: 'CR-004-Fix: 复盘应定位到训练周期开始日 (foundIdx)');

      // 验证 3：initialStartIndex = startDayIndex
      expect(result.initialStartIndex, equals(300));

      // 验证 4：visibleStartIndex 正确（300 - 100 + 1 - 50 = 151, 含 50 天指标预热）
      // CR-004-Fix: visibleStartIndex 包含 50 天指标预热 (修复 Bug#2: MACD 等指标横线)
      expect(result.visibleStartIndex, equals(151),
          reason: 'CR-004-Fix: visibleStartIndex 应包含 50 天指标预热');
    });

    test('集成: 复盘 K 线数据不足时 startDayIndex 保持 foundIdx', () {
      // 场景：DB 中 K 线数据 < defaultHistoryDays (300)
      // CR-004-Fix 后：startDayIndex = foundIdx, 不再使用 max(defaultHistoryDays, foundIdx)
      // 这对应老训练记录尚未迁移的场景

      final service = BattleReplayService();
      final klineData = List<KlineModel>.generate(
        150,
        (i) => KlineModel(
          symbol: 'TEST',
          timestamp: DateTime(2020, 1, 1)
              .add(Duration(days: i))
              .millisecondsSinceEpoch,
          open: 10.0,
          high: 11.0,
          low: 9.0,
          close: 10.0,
          volume: 1000.0,
          turnover: 10000.0,
        ),
      );

      final result = service.computeReplayIndices(
        klineData: klineData,
        startDate: DateTime(2020, 1, 1),
        visibleKlineCount: 100,
      );

      // CR-004-Fix: startDayIndex = foundIdx (2020-01-01 = index 0)
      // 修复前：max(defaultHistoryDays=300, foundIdx=0) → 截断到 klineData.length-1=149
      // 修复后：startDayIndex = 0 (foundIdx)
      expect(result.startDayIndex, equals(0),
          reason:
              'CR-004-Fix: startDayIndex = foundIdx, 不再使用 max(defaultHistoryDays, foundIdx)');
      // trainingDays 仍为 150（配置值）
      expect(result.trainingDays, equals(150),
          reason: '即使 K线数据不足，trainingDays 仍应为配置值 150');
    });
  });
}
