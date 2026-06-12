// Task-06 验证测试：BattleState 新增 showShanghaiIndex / shanghaiIndexPeriod 字段
// 关联 AC：AC-001, AC-015, AC-027
// 关联技术方案：4.3

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';

void main() {
  group('Task-06: BattleState 新增上证对比字段', () {
    group('默认值', () {
      test('AC-015 showShanghaiIndex 默认值为 false（未选中）', () {
        final state = BattleState();
        expect(state.showShanghaiIndex, isFalse,
            reason: '默认未勾选，对应 AC-015');
      });

      test('shanghaiIndexPeriod 默认值为 "日K"（与 selectedPeriod 一致）', () {
        final state = BattleState();
        expect(state.shanghaiIndexPeriod, equals('日K'),
            reason: '默认与 K 线周期一致');
      });
    });

    group('copyWith - 单独字段更新', () {
      test('AC-001 copyWith showShanghaiIndex: true 仅更新该字段', () {
        final state = BattleState();
        final updated = state.copyWith(showShanghaiIndex: true);

        expect(updated.showShanghaiIndex, isTrue,
            reason: 'showShanghaiIndex 应更新为 true');
        expect(updated.shanghaiIndexPeriod, equals('日K'),
            reason: 'shanghaiIndexPeriod 应保持不变');
        expect(updated.selectedPeriod, equals('日K'),
            reason: 'selectedPeriod 应保持不变');
        expect(updated.currentSymbol, equals(state.currentSymbol),
            reason: '其他业务字段不变');
      });

      test('copyWith shanghaiIndexPeriod: "周K" 仅更新该字段', () {
        final state = BattleState();
        final updated = state.copyWith(shanghaiIndexPeriod: '周K');

        expect(updated.shanghaiIndexPeriod, equals('周K'));
        expect(updated.showShanghaiIndex, isFalse,
            reason: 'showShanghaiIndex 应保持不变');
        expect(updated.selectedPeriod, equals('日K'),
            reason: 'selectedPeriod 应保持不变（联动逻辑在 updatePeriod 中）');
      });
    });

    group('copyWith - 联合更新', () {
      test('AC-027 copyWith 同时更新 showShanghaiIndex 与 shanghaiIndexPeriod', () {
        final state = BattleState();
        final updated = state.copyWith(
          showShanghaiIndex: true,
          shanghaiIndexPeriod: '月K',
        );

        expect(updated.showShanghaiIndex, isTrue);
        expect(updated.shanghaiIndexPeriod, equals('月K'));
        expect(updated.selectedPeriod, equals('日K'),
            reason: 'selectedPeriod 与 shanghaiIndexPeriod 独立');
      });
    });

    group('不可变性', () {
      test('原 state 修改后新 state 不受影响', () {
        final state = BattleState();
        final updated = state.copyWith(
          showShanghaiIndex: true,
          shanghaiIndexPeriod: '年K',
        );

        expect(state.showShanghaiIndex, isFalse,
            reason: '原 state 仍为默认值');
        expect(state.shanghaiIndexPeriod, equals('日K'),
            reason: '原 state 周期不变');
        expect(updated, isNot(same(state)),
            reason: 'copyWith 应返回新对象');
      });
    });

    group('AC-001 与现有字段的交互', () {
      test('BattleState() 与现有默认构造不破坏向后兼容', () {
        // 不传任何参数，应能正常构造（保持 const 兼容）
        const state = BattleState();
        expect(state.showShanghaiIndex, isFalse);
        expect(state.shanghaiIndexPeriod, equals('日K'));
      });
    });
  });
}
