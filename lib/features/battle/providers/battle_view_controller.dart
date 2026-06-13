import 'package:kline_trainer/features/battle/models/battle_config.dart';

/// 视图控制服务 - 负责缩放、滑动、指标切换等
class BattleViewController {
  /// 缩放放大（+按钮：减少可视K线数量，保持当前训练日为最右侧）
  (bool shouldAlert, int newCount, int newStart) zoomIn(
    int currentVisibleCount,
    int currentDayIndex,
    int visibleStartIndex,
    DateTime? lastZoomBoundaryTime,
  ) {
    // 使用固定步长线性缩放，每次减少固定数量的K线
    final newCount = (currentVisibleCount - BattleConfig.zoomStep).clamp(
        BattleConfig.minVisibleKlineCount, BattleConfig.maxVisibleKlineCount);

    if (newCount <= BattleConfig.minVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      // 保持最右侧是 currentDayIndex
      final newStart = currentDayIndex - BattleConfig.minVisibleKlineCount + 1;
      return (
        shouldAlert,
        BattleConfig.minVisibleKlineCount,
        newStart.clamp(0, currentDayIndex)
      );
    }

    // 保持最右侧是 currentDayIndex：newStart = currentDayIndex - newCount + 1
    final newStart = currentDayIndex - newCount + 1;
    return (false, newCount, newStart.clamp(0, currentDayIndex));
  }

  /// 缩放缩小（-按钮：增加可视K线数量，最右侧不超过当前训练日）
  (bool shouldAlert, int newCount, int newStart) zoomOut(
    int currentVisibleCount,
    int currentDayIndex,
    int visibleStartIndex,
    DateTime? lastZoomBoundaryTime,
  ) {
    // 使用固定步长线性缩放，每次增加固定数量的K线
    final newCount = (currentVisibleCount + BattleConfig.zoomStep).clamp(
        BattleConfig.minVisibleKlineCount, BattleConfig.maxVisibleKlineCount);

    // 计算最大允许的可视K线数量：从索引0到currentDayIndex
    final maxAllowedCount = currentDayIndex + 1;

    // 如果当前数量已经达到或超过最大允许数量，无法继续缩小
    if (currentVisibleCount >= maxAllowedCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      // 保持在当前位置，不变
      return (shouldAlert, currentVisibleCount, visibleStartIndex);
    }

    // 如果新数量超过最大允许数量，限制到最大
    if (newCount >= maxAllowedCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      // 保持最右侧是 currentDayIndex，最左侧从0开始
      return (shouldAlert, maxAllowedCount, 0);
    }

    if (newCount >= BattleConfig.maxVisibleKlineCount) {
      final shouldAlert = _shouldShowBoundaryAlert(lastZoomBoundaryTime);
      // 保持最右侧是 currentDayIndex
      final newStart = currentDayIndex - BattleConfig.maxVisibleKlineCount + 1;
      return (
        shouldAlert,
        BattleConfig.maxVisibleKlineCount,
        newStart.clamp(0, currentDayIndex)
      );
    }

    // 保持最右侧是 currentDayIndex：newStart = currentDayIndex - newCount + 1
    final newStart = currentDayIndex - newCount + 1;
    return (false, newCount, newStart.clamp(0, currentDayIndex));
  }

  /// 左滑
  (bool shouldAlert, int newStart) slideLeft(
    int visibleStartIndex,
    int visibleKlineCount,
    DateTime? lastLeftBoundaryTime,
  ) {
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
