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
    final newCount = (currentVisibleCount / BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    if (newCount <= BattleConfig.minVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      return (
        shouldAlert,
        BattleConfig.minVisibleKlineCount,
        visibleStartIndex
      );
    }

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
    final newCount = (currentVisibleCount * BattleConfig.zoomFactor)
        .round()
        .clamp(BattleConfig.minVisibleKlineCount,
            BattleConfig.maxVisibleKlineCount);

    if (newCount >= BattleConfig.maxVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      return (
        shouldAlert,
        BattleConfig.maxVisibleKlineCount,
        visibleStartIndex
      );
    }

    final newStart = max(0, currentDayIndex - newCount + 1);
    return (false, newCount.clamp(1, currentDayIndex + 1), newStart);
  }

  /// 左滑
  (bool shouldAlert, int newStart) slideLeft(
    int visibleStartIndex,
    int visibleKlineCount,
    DateTime? lastLeftBoundaryTime,
  ) {
    final leftBoundary = 0;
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
    DateTime? lastRightBoundaryTime, {
    int? maxAllowedIndex,
  }) {
    // 使用提供的最大索引或默认使用 currentDayIndex
    final effectiveMaxIndex = maxAllowedIndex ?? currentDayIndex;
    final maxStart =
        (effectiveMaxIndex + 1 - visibleKlineCount).clamp(0, effectiveMaxIndex);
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
