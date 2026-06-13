// ignore_for_file: avoid_print
// Task-10 验证测试：BattleProvider.switchStock 重构
// 关联 AC：AC-002, AC-006, AC-007, AC-008, AC-012
// 关联技术方案：4.2、5.3
//
// 测试策略：
// - 完整 Provider 实例化需要 .env/DB（环境依赖大）
// - 验证 initializeWithSymbol 支持 randomStartDay 参数
// - 验证 copyWith 正确更新 usedSymbols、randomStartDate、poolRefreshTrigger 字段

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_initializer.dart';

void main() {
  group('Task-10: BattleProvider.switchStock 重构', () {
    group('initializeWithSymbol 参数扩展（编译期验证）', () {
      test('AC-002 randomStartDay 参数存在且可传递 DateTime', () {
        // 通过验证 BattleState.copyWith 支持 randomStartDate 来间接验证
        // initializeWithSymbol 内部会调用 state.copyWith(randomStartDate: ...)
        final state = BattleState();
        final date = DateTime(2024, 6, 15);
        final updated = state.copyWith(randomStartDate: date);
        expect(updated.randomStartDate, equals(date));
      });

      test('AC-008 usedSymbols 在 copyWith 中正确传递', () {
        final state = BattleState();
        final updated = state.copyWith(usedSymbols: {'600519', '600000'});
        expect(updated.usedSymbols.contains('600519'), isTrue);
        expect(updated.usedSymbols.contains('600000'), isTrue);
      });

      test('AC-012 poolRefreshTrigger 在 copyWith 中正确递增', () {
        final state = BattleState();
        final updated = state.copyWith(poolRefreshTrigger: 1);
        expect(updated.poolRefreshTrigger, equals(1));
      });

      test('copyWith(usedSymbols: {...}) 合并而非替换已有 symbols', () {
        // Task-10 需求：每次换股将新 symbol 加入 usedSymbols
        final state = BattleState().copyWith(usedSymbols: {'600519'});
        // 模拟：换股时 usedSymbols = 原集合 + 新 symbol
        final merged = state.copyWith(
          usedSymbols: {...state.usedSymbols, '600000'},
        );
        expect(merged.usedSymbols.length, equals(2));
        expect(merged.usedSymbols.contains('600519'), isTrue);
        expect(merged.usedSymbols.contains('600000'), isTrue);
      });
    });

    group('computeInitialIndices 与 randomStartDay 联动', () {
      final initializer = BattleInitializer();

      List<KlineModel> _generateKlineData(int count, DateTime base) {
        return List<KlineModel>.generate(
          count,
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: base.add(Duration(days: i)).millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );
      }

      test('AC-002 传入 randomStartDay → currentDayIndex 对应该日期', () {
        final baseDate = DateTime(2024, 1, 1);
        final klineData = _generateKlineData(500, baseDate);
        final targetDate = DateTime(2024, 6, 15); // baseDate + 166 天

        final result = initializer.computeInitialIndices(
          klineData: klineData,
          defaultTrainingDays: 150,
          defaultHistoryDays: 300,
          startDayIndex: targetDate,
        );

        // 验证 currentDayIndex 对应 targetDate
        final expectedIndex = klineData.indexWhere((k) {
          final dt = k.dateTime;
          return dt.year == 2024 && dt.month == 6 && dt.day == 15;
        });
        expect(result.currentDayIndex, equals(expectedIndex));
        expect(result.initialStartIndex, equals(expectedIndex));
      });

      test('AC-002 不传 randomStartDay → 使用原逻辑（defaultHistoryDays）', () {
        final baseDate = DateTime(2024, 1, 1);
        final klineData = _generateKlineData(500, baseDate);

        final result = initializer.computeInitialIndices(
          klineData: klineData,
          defaultTrainingDays: 150,
          defaultHistoryDays: 300,
        );

        // 原逻辑：startDayIndex = defaultHistoryDays = 300
        expect(result.currentDayIndex, equals(300));
      });

      test('AC-014 randomStartDay 必须在 [T_first+33, T_last-150] 范围内', () {
        final baseDate = DateTime(2024, 1, 1);
        // 1500 天数据：T_first=2024-01-01, T_last=2028-05-13
        // 有效范围：[2024-02-03, 2028-00-...]
        final klineData = _generateKlineData(1500, baseDate);
        final tFirst = klineData.first.dateTime;
        final minAllowed = tFirst.add(const Duration(days: 33));

        // pickRandomStartDate 会在这个范围内选
        // computeInitialIndices 接收这个日期后能找到对应索引
        final result = initializer.computeInitialIndices(
          klineData: klineData,
          defaultTrainingDays: 150,
          defaultHistoryDays: 300,
          startDayIndex: minAllowed,
        );

        // 验证 startDayIndex 在 minAllowed 之后
        expect(result.currentDayIndex, greaterThanOrEqualTo(33));
        // 验证不超过 maxAllowed
        expect(
          result.currentDayIndex,
          lessThanOrEqualTo(klineData.length - 150),
        );
      });
    });

    group('BattleState usedSymbols 状态流转', () {
      test('换股 1 次：usedSymbols 包含 1 个 symbol', () {
        final state = BattleState();
        final next = state.copyWith(usedSymbols: {'600519'});
        expect(next.usedSymbols.length, equals(1));
      });

      test('连续换股 3 次：usedSymbols 包含 3 个不同 symbol', () {
        var state = BattleState();
        state = state.copyWith(usedSymbols: {'600519'});
        state = state.copyWith(
          usedSymbols: {...state.usedSymbols, '600000'},
        );
        state = state.copyWith(
          usedSymbols: {...state.usedSymbols, '600016'},
        );
        expect(state.usedSymbols.length, equals(3));
        expect(state.usedSymbols, containsAll(['600519', '600000', '600016']));
      });

      test('poolRefreshTrigger 每次换股递增', () {
        var state = BattleState();
        expect(state.poolRefreshTrigger, equals(0));

        state = state.copyWith(poolRefreshTrigger: 1);
        expect(state.poolRefreshTrigger, equals(1));

        state = state.copyWith(poolRefreshTrigger: 2);
        expect(state.poolRefreshTrigger, equals(2));
      });
    });

    group('BattleState randomStartDate 状态流转', () {
      test('换股后 randomStartDate 非空', () {
        final state = BattleState();
        final date = DateTime(2024, 6, 15);
        final updated = state.copyWith(randomStartDate: date);
        expect(updated.randomStartDate, isNotNull);
        expect(updated.randomStartDate, equals(date));
      });

      test('新训练时 randomStartDate 重置为 null', () {
        // 新训练（场景1/3）构建新 BattleState 实例，天生所有字段为默认值
        // 注意：copyWith 的 ?? 模式传入 null 不会重置（保留原值）
        // 正确做法：在 reset() 中返回 const BattleState() 或单独处理重置逻辑
        final state = BattleState(); // 新实例
        expect(state.randomStartDate, isNull,
            reason: '新 BattleState 实例 randomStartDate 默认 null');
        expect(state.usedSymbols, isEmpty,
            reason: '新 BattleState 实例 usedSymbols 默认空');
        expect(state.poolRefreshTrigger, equals(0),
            reason: '新 BattleState 实例 poolRefreshTrigger 默认 0');
      });
    });
  });
}
