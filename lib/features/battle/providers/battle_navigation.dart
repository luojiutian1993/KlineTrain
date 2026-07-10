import 'dart:math';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

/// 导航服务 - 负责时间线导航、阶段管理等
class BattleNavigation {
  /// 下一天
  /// [Bug-Fix v1.5] 周月季年线下且 visibleStartIndex==0 时，保持缩放比例
  /// 避免点击下一步时 K 线忽大忽小
  (int newDayIndex, int newVisibleStartIndex, bool canProceed) nextDay(
    BattleState state,
  ) {
    if (state.currentDayIndex >= state.trainingEndIndex) {
      logService.debug('🔵 [BattleNavigation] 到达训练终点，不再推进');
      return (state.currentDayIndex, state.visibleStartIndex, false);
    }

    if (state.currentDayIndex >= state.allKlineData.length - 1) {
      return (state.currentDayIndex, state.visibleStartIndex, false);
    }

    final newIndex = state.currentDayIndex + 1;

    // [Bug-Fix v1.5] 周月季年线下且 visibleStartIndex==0 时，保持缩放比例
    // 只移动当前训练日位置，不改变 visibleStartIndex
    if (state.klineTimeframe != KlineTimeframe.day &&
        state.visibleStartIndex == 0) {
      return (newIndex, 0, true); // 保持 visibleStartIndex=0
    }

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
    // [BUG-FIX] 添加详细日志
    logService.debug('🔵 [BattleNavigation] handleNextStep: phase=${state.phase}, '
        'currentDayIndex=${state.currentDayIndex}, trainingEndIndex=${state.trainingEndIndex}, '
        'isFinalized=${state.isFinalized}, isReplayMode=${state.isReplayMode}');

    if (state.isReplayMode) {
      logService.debug('🔵 [BattleNavigation] isReplayMode=true，返回 (false, false, false)');
      return (false, false, false);
    }

    // 如果训练已完成 (isFinalized=true)，不再做任何操作
    if (state.isFinalized) {
      logService.debug('🔵 [BattleNavigation] isFinalized=true，返回 (false, false, false)');
      return (false, false, false);
    }

    // CR-004-Fix-Round5: 统一使用 >= 判断训练是否完成
    // 问题：使用 == 时，当 currentDayIndex=448, phase=closing 点击"下一步"前进到 449
    //       但前进之前没有检查，导致没有触发 _handleTrainingEnd
    // 修复：在 closing 阶段前进之前检查前进后是否会超过 trainingEndIndex
    if (state.phase == TrainingPhase.opening) {
      // opening 阶段：检查是否已经在最后一天
      if (state.currentDayIndex >= state.trainingEndIndex) {
        return (true, false, false);
      }
      // opening 阶段点击"下一步"只设置 closing，不前进
      return (false, false, true);
    } else {
      // closing 阶段：检查前进后是否会超过 trainingEndIndex
      if (state.currentDayIndex + 1 > state.trainingEndIndex) {
        // 前进后会超过训练终点，触发训练结束
        return (true, false, false);
      }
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
