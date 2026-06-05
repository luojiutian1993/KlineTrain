import 'dart:math';
import 'package:kline_trainer/features/battle/models/battle_state.dart';

/// 导航服务 - 负责时间线导航、阶段管理等
class BattleNavigation {
  /// 下一天
  (int newDayIndex, int newVisibleStartIndex, bool canProceed) nextDay(
    BattleState state,
  ) {
    if (state.currentDayIndex >= state.trainingEndIndex) {
      print('🔵 [BattleNavigation] 到达训练终点，不再推进');
      return (state.currentDayIndex, state.visibleStartIndex, false);
    }

    if (state.currentDayIndex >= state.allKlineData.length - 1) {
      return (state.currentDayIndex, state.visibleStartIndex, false);
    }

    final newIndex = state.currentDayIndex + 1;
    final newVisibleStartIndex = max(0, newIndex - state.visibleKlineCount + 1);
    return (newIndex, newVisibleStartIndex, true);
  }

  /// 上一天
  (int newDayIndex, int newVisibleStartIndex, bool canProceed) previousDay(
    BattleState state,
  ) {
    if (state.currentDayIndex <= state.historyDays) {
      return (state.currentDayIndex, state.visibleStartIndex, false);
    }

    final newIndex = state.currentDayIndex - 1;
    final newVisibleStartIndex = max(0, newIndex - state.visibleKlineCount + 1);
    return (newIndex, newVisibleStartIndex, true);
  }

  /// 处理下一步
  ///
  /// 修复 Bug#3/4 根因：
  /// - 原逻辑: currentDayIndex == trainingEndIndex && phase == closing → 需 closing 阶段
  /// - 但 phase == closing 时才会触发，导致 opening 阶段点击"下一步"无法触发清算
  ///
  /// 修复后逻辑：
  /// - 当 currentDayIndex == trainingEndIndex 且未完成时，无论 phase，直接触发训练结束
  /// - 如果已完成 (isFinalized=true)，不再重复触发
  (bool shouldHandleTrainingEnd, bool shouldNextDay, bool shouldSetPhaseClosing)
      handleNextStep(
    BattleState state,
  ) {
    if (state.isReplayMode) {
      return (false, false, false);
    }

    // 如果训练已完成 (isFinalized=true)，不再做任何操作
    if (state.isFinalized) {
      return (false, false, false);
    }

    // CR-004-Fix-Round4-Bug3/4: 当用户位于最后一天且未完成时，直接触发训练结束
    // 不再依赖 phase == closing 条件，避免 opening 阶段点击"下一步"时无法触发清算
    if (state.currentDayIndex == state.trainingEndIndex) {
      return (true, false, false);
    }

    // 以下逻辑仅在非最后一天时执行
    if (state.phase == TrainingPhase.opening) {
      return (false, false, true);
    } else {
      if (state.currentDayIndex < state.allKlineData.length - 1) {
        return (false, true, false);
      }
    }

    return (false, false, false);
  }

  /// 处理复盘模式下的下一步
  (bool shouldSetPhaseClosing, bool shouldNextDayAndSetPhaseOpening)
      handleReplayNextStep(
    BattleState state,
  ) {
    if (state.phase == TrainingPhase.opening) {
      return (true, false);
    } else {
      if (state.currentDayIndex < state.allKlineData.length - 1) {
        return (false, true);
      }
    }
    return (false, false);
  }

  /// 检查是否到达训练终点
  bool isAtTrainingEnd(BattleState state) {
    return state.currentDayIndex >= state.trainingEndIndex;
  }

  /// 检查是否可以继续推进
  bool canProceed(BattleState state) {
    return state.currentDayIndex < state.allKlineData.length - 1 &&
        state.currentDayIndex < state.trainingEndIndex;
  }
}
