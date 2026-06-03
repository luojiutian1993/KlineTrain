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
  (bool shouldHandleTrainingEnd, bool shouldNextDay, bool shouldSetPhaseClosing) handleNextStep(
    BattleState state,
  ) {
    if (state.isReplayMode) {
      return (false, false, false);
    }

    if (state.currentDayIndex == state.trainingEndIndex && state.phase == TrainingPhase.closing) {
      return (true, false, false);
    }

    if (state.isTrainingComplete) {
      print('🔵 [BattleNavigation] 训练已完成，不再推进');
      return (false, false, false);
    }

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
  (bool shouldSetPhaseClosing, bool shouldNextDayAndSetPhaseOpening) handleReplayNextStep(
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