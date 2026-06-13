import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_view_controller.dart';

void main() {
  group('BattleViewController - zoomIn', () {
    final controller = BattleViewController();

    test('正常放大：减少可见 K 线数量', () {
      final (shouldAlert, newCount, newStart) = controller.zoomIn(
        60, // currentVisibleCount
        100, // currentDayIndex
        40, // visibleStartIndex
        null, // lastZoomBoundaryTime
      );
      // 60 / 1.2 = 50
      expect(shouldAlert, isFalse);
      expect(newCount, lessThan(60));
      expect(newStart, equals(100 - 50 + 1)); // 51
    });

    test('放大到最小边界：返回 minVisibleKlineCount', () {
      final (shouldAlert, newCount, newStart) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount + 1,
        100,
        50,
        null,
      );
      // 最小+1 / 1.2 = 最小 (向下取整)
      expect(shouldAlert, isTrue); // 首次弹提示
      expect(newCount, equals(BattleConfig.minVisibleKlineCount));
      expect(newStart, equals(50)); // 起始位置不变
    });

    test('已是最小时再次放大：仍提示边界', () {
      final (shouldAlert, newCount, newStart) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newCount, equals(BattleConfig.minVisibleKlineCount));
      expect(newStart, equals(50));
    });

    test('边界防抖：上次提示后 1 秒内不重复提示', () {
      final now = DateTime.now();
      final (shouldAlert, _, _) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        now, // 1 秒内刚提示过
      );
      expect(shouldAlert, isFalse);
    });

    test('边界防抖：超过防抖时间可再次提示', () {
      final longAgo = DateTime.now().subtract(
        const Duration(seconds: BattleConfig.boundaryDebounceSeconds + 1),
      );
      final (shouldAlert, _, _) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        longAgo,
      );
      expect(shouldAlert, isTrue);
    });

    test('新起始位置不会小于 0', () {
      final (_, _, newStart) = controller.zoomIn(
        60,
        10, // currentDayIndex 较小
        0,
        null,
      );
      expect(newStart, greaterThanOrEqualTo(0));
    });
  });

  group('BattleViewController - zoomOut', () {
    final controller = BattleViewController();

    test('正常缩小：增加可见 K 线数量', () {
      final (shouldAlert, newCount, newStart) = controller.zoomOut(
        50,
        200,
        150,
        null,
      );
      // 50 * 1.2 = 60
      expect(shouldAlert, isFalse);
      expect(newCount, greaterThan(50));
      expect(newStart, equals(200 - 60 + 1)); // 141
    });

    test('缩小到最大边界：返回 maxVisibleKlineCount', () {
      final (shouldAlert, newCount, newStart) = controller.zoomOut(
        BattleConfig.maxVisibleKlineCount ~/ BattleConfig.zoomFactor + 1,
        500,
        400,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newCount, equals(BattleConfig.maxVisibleKlineCount));
      expect(newStart, equals(400));
    });

    test('已是最大时再次缩小：仍提示边界', () {
      final (shouldAlert, newCount, newStart) = controller.zoomOut(
        BattleConfig.maxVisibleKlineCount,
        500,
        400,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newCount, equals(BattleConfig.maxVisibleKlineCount));
      expect(newStart, equals(400));
    });
  });

  group('BattleViewController - slideLeft', () {
    final controller = BattleViewController();

    test('正常左滑：起始位置减少 stepCount', () {
      final (shouldAlert, newStart) = controller.slideLeft(
        50, // visibleStartIndex
        100, // initialStartIndex
        60, // visibleKlineCount
        null, // lastLeftBoundaryTime
      );
      // leftBoundary = max(0, 100-60+1) = 41
      // newStart = 50 - 5 = 45
      expect(shouldAlert, isFalse);
      expect(newStart, equals(45));
    });

    test('左滑到达左边界：返回 leftBoundary', () {
      // 从边界附近 (41) 开始左滑
      // newStart = 41-5=36 < 41 → 到达边界
      final (shouldAlert, newStart) = controller.slideLeft(
        41, // visibleStartIndex
        100, // initialStartIndex
        60, // visibleKlineCount
        null, // lastLeftBoundaryTime
      );
      expect(shouldAlert, isTrue);
      expect(newStart, equals(41));
    });

    test('已是最左边界再次左滑：仍提示', () {
      final (shouldAlert, newStart) = controller.slideLeft(
        41,
        100,
        60,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newStart, equals(41));
    });

    test('边界防抖：上次提示后 1 秒内不重复提示', () {
      final now = DateTime.now();
      final (shouldAlert, _) = controller.slideLeft(41, 100, 60, now);
      expect(shouldAlert, isFalse);
    });

    test('initialStartIndex 较小时不会左滑出负数', () {
      final (_, newStart) = controller.slideLeft(
        20,
        10, // initialStartIndex < visibleKlineCount
        60,
        null,
      );
      // leftBoundary = max(0, 10-60+1) = 0
      // newStart = 20-5 = 15 > 0 → 正常左滑
      expect(newStart, equals(15));
    });
  });

  group('BattleViewController - slideRight', () {
    final controller = BattleViewController();

    test('正常右滑：起始位置增加 stepCount', () {
      final (shouldAlert, newStart) = controller.slideRight(
        100, // visibleStartIndex
        200, // currentDayIndex
        60, // visibleKlineCount
        null, // lastRightBoundaryTime
      );
      // maxStart = clamp(200+1-60, 0, 200) = 141
      // newStart = 100+5 = 105
      expect(shouldAlert, isFalse);
      expect(newStart, equals(105));
    });

    test('右滑到达右边界：返回 maxStart', () {
      final (shouldAlert, newStart) = controller.slideRight(
        138,
        200,
        60,
        null,
      );
      // maxStart = 141
      // newStart = 138+5 = 143 > 141 → 到达边界
      expect(shouldAlert, isTrue);
      expect(newStart, equals(141));
    });

    test('已是最右边界再次右滑：仍提示', () {
      final (shouldAlert, newStart) = controller.slideRight(
        141,
        200,
        60,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newStart, equals(141));
    });

    test('边界防抖：上次提示后 1 秒内不重复提示', () {
      final now = DateTime.now();
      final (shouldAlert, _) = controller.slideRight(141, 200, 60, now);
      expect(shouldAlert, isFalse);
    });

    test('currentDayIndex 较小时 maxStart 为 0', () {
      // currentDayIndex=10, visibleKlineCount=60
      // maxStart = clamp(11-60, 0, 10) = 0
      // newStart = 0+5 = 5 → 但应被边界截断
      final (shouldAlert, newStart) = controller.slideRight(
        0,
        10,
        60,
        null,
      );
      expect(shouldAlert, isTrue);
      expect(newStart, equals(0));
    });
  });

  group('BattleViewController - 边界防抖逻辑', () {
    test('首次操作应提示边界（lastTime 为 null）', () {
      final controller = BattleViewController();
      // zoomIn 到最小时 lastTime=null → 应提示
      final (shouldAlert1, _, _) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        null,
      );
      expect(shouldAlert1, isTrue);

      final (shouldAlert2, _, _) = controller.zoomOut(
        BattleConfig.maxVisibleKlineCount,
        100,
        50,
        null,
      );
      expect(shouldAlert2, isTrue);
    });

    test('相同操作连续触发：只第一次提示', () {
      final controller = BattleViewController();
      // 第一次
      final (shouldAlert1, _, _) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        null,
      );
      expect(shouldAlert1, isTrue);

      // 紧接第二次（边界内），应不提示（因为使用相同的 lastTime）
      final now = DateTime.now();
      final (shouldAlert2, _, _) = controller.zoomIn(
        BattleConfig.minVisibleKlineCount,
        100,
        50,
        now,
      );
      expect(shouldAlert2, isFalse);
    });
  });
}
