import 'dart:math';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';

/// 视图控制服务 - 负责缩放、滑动、指标切换等
class BattleViewController {
  /// 缩放放大
  (bool shouldAlert, int newCount, int newStart) zoomIn(
    int currentVisibleCount,
    int currentDayIndex,
    int visibleStartIndex,
    DateTime? lastZoomBoundaryTime,
  ) {
    // 如果已经达到最小可见数量，无法继续放大
    if (currentVisibleCount <= BattleConfig.minVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      return (
        shouldAlert,
        BattleConfig.minVisibleKlineCount,
        visibleStartIndex
      );
    }

    final newCount = (currentVisibleCount / BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    final newStart = max(0, currentDayIndex - newCount + 1);
    return (false, newCount.clamp(1, currentDayIndex + 1), newStart);
  }

  /// 缩放缩小
  (bool shouldAlert, int newCount, int newStart) zoomOut(
    int currentVisibleCount,
    int currentDayIndex,
    int visibleStartIndex,
    DateTime? lastZoomBoundaryTime,
  ) {
    // 如果已经达到最大可见数量，无法继续缩小
    if (currentVisibleCount >= BattleConfig.maxVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      return (
        shouldAlert,
        BattleConfig.maxVisibleKlineCount,
        visibleStartIndex
      );
    }

    final newCount = (currentVisibleCount * BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    final newStart = max(0, currentDayIndex - newCount + 1);
    return (false, newCount.clamp(1, currentDayIndex + 1), newStart);
  }

  /// 左滑
  (bool shouldAlert, int newStart) slideLeft(
    int visibleStartIndex,
    int initialStartIndex,
    int visibleKlineCount,
    DateTime? lastLeftBoundaryTime,
  ) {
    // [Bug-Fix] 左滑边界改为 0，允许滑动到预加载最左侧才提示到头
    // 原逻辑：leftBoundary = max(0, initialStartIndex - visibleKlineCount + 1)
    // 会导致只能左滑到 initialStartIndex - visibleKlineCount，而不是索引 0
    const leftBoundary = 0;
    final newStart = visibleStartIndex - BattleConfig.slideStepCount;

    if (newStart <= leftBoundary) {
      final shouldAlert = _shouldShowBoundaryAlert(lastLeftBoundaryTime);
      return (shouldAlert, leftBoundary);
    }

    return (false, newStart);
  }

  /// 右滑
  (bool shouldAlert, int newStart) slideRight(
    int visibleStartIndex,
    int currentDayIndex,
    int visibleKlineCount,
    DateTime? lastRightBoundaryTime,
  ) {
    final maxStart =
        (currentDayIndex + 1 - visibleKlineCount).clamp(0, currentDayIndex);
    final newStart = visibleStartIndex + BattleConfig.slideStepCount;

    if (newStart >= maxStart) {
      final shouldAlert = _shouldShowBoundaryAlert(lastRightBoundaryTime);
      return (shouldAlert, maxStart);
    }

    return (false, newStart);
  }

  /// 检查是否应该显示边界提示
  bool _shouldShowBoundaryAlert(DateTime? lastTime) {
    if (lastTime == null) return true;
    final diff = DateTime.now().difference(lastTime).inSeconds;
    return diff >= BattleConfig.boundaryDebounceSeconds;
  }
}
