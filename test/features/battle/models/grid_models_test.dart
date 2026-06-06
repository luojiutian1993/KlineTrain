// 网格条件单模型测试
//
// TDD-RED: 验证 GridOrderConfig / GridLevel 的基础契约。
// 设计目标：
// 1. 模型是不可变的（final 字段 + copyWith）
// 2. state 状态转换通过命名方法实现（markTriggered / markFailed）
// 3. isBoundary 显式标记，不依赖 index

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';

void main() {
  group('GridOrderConfig', () {
    test('构造成功，字段可读', () {
      final config = GridOrderConfig(
        sessionId: 1,
        userId: 1,
        symbol: '600000',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );

      expect(config.sessionId, 1);
      expect(config.symbol, '600000');
      expect(config.basePrice, 19.91);
      expect(config.upperPrice, 22.00);
      expect(config.lowerPrice, 18.00);
      expect(config.upliftType, GridStepType.ratio);
      expect(config.upliftValue, 0.05);
      expect(config.baseQuantity, 100);
      expect(config.multiplierEnabled, isFalse);
    });
  });

  group('GridLevel', () {
    test('构造成功，字段可读', () {
      final level = GridLevel(
        index: 0,
        side: GridSide.sell,
        price: 20.90,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: true,
      );

      expect(level.index, 0);
      expect(level.side, GridSide.sell);
      expect(level.price, 20.90);
      expect(level.quantity, 100);
      expect(level.state, GridLevelState.pending);
      expect(level.isBoundary, isTrue);
    });

    test('copyWith 创建新对象，状态切换为 triggered', () {
      final original = GridLevel(
        index: 1,
        side: GridSide.buy,
        price: 18.92,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: false,
      );

      final triggered = original.copyWith(state: GridLevelState.triggered);

      // 原对象不变（不可变）
      expect(original.state, GridLevelState.pending);
      // 新对象状态更新
      expect(triggered.state, GridLevelState.triggered);
      // 其他字段保留
      expect(triggered.index, 1);
      expect(triggered.price, 18.92);
      expect(triggered.quantity, 100);
      expect(triggered.isBoundary, isFalse);
    });

    test('markTriggered 返回 triggered 状态的新对象', () {
      final original = GridLevel(
        index: 2,
        side: GridSide.sell,
        price: 21.90,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: false,
      );

      final triggered = original.markTriggered();

      expect(triggered.state, GridLevelState.triggered);
      expect(original.state, GridLevelState.pending); // 原对象不变
    });

    test('markFailed 返回 failed 状态的新对象（带 reason）', () {
      final original = GridLevel(
        index: 3,
        side: GridSide.buy,
        price: 18.50,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: false,
      );

      final failed = original.markFailed(
        reason: 'empty_position',
        atDayIndex: 50,
      );

      expect(failed.state, GridLevelState.failed);
      expect(failed.failureReason, 'empty_position');
      expect(failed.failedAtDayIndex, 50);
      expect(original.state, GridLevelState.pending); // 原对象不变
      expect(original.failureReason, isNull);
    });

    test('isBoundary 显式标记：price 上下限时为 true', () {
      final upperBoundary = GridLevel(
        index: 0,
        side: GridSide.sell,
        price: 22.00,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: true,
      );

      final lowerBoundary = GridLevel(
        index: 5,
        side: GridSide.buy,
        price: 18.00,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: true,
      );

      expect(upperBoundary.isBoundary, isTrue);
      expect(lowerBoundary.isBoundary, isTrue);
    });

    test('isBoundary 显式标记：price 在区间内为 false', () {
      final innerLevel = GridLevel(
        index: 2,
        side: GridSide.sell,
        price: 20.90,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: false,
      );

      expect(innerLevel.isBoundary, isFalse);
    });
  });
}
