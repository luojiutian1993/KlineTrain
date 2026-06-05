import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_navigation.dart';

/// 创建一个测试用的 BattleState
/// 默认 trainingEndIndex = initialStartIndex + trainingDays - 1
/// CR-004: historyDays 100→300, visibleKlineCount 60→100, initialStartIndex 100→300
BattleState _makeState({
  int currentDayIndex = 150,
  int historyDays = 300,
  int trainingDays = 150,
  int visibleKlineCount = 100,
  int visibleStartIndex = 0,
  TrainingPhase phase = TrainingPhase.opening,
  bool isReplayMode = false,
  int initialStartIndex = 300,
  bool isFinalized = false,
}) {
  // 构造 500 条 K 线，确保数据长度足够（CR-004: 300→500）
  final klineData = List<KlineModel>.generate(
    500,
    (i) => KlineModel(
      symbol: 'TEST',
      timestamp:
          DateTime(2020, 1, 1).add(Duration(days: i)).millisecondsSinceEpoch,
      open: 10.0,
      high: 11.0,
      low: 9.0,
      close: 10.5,
      volume: 1000.0,
      turnover: 10000.0,
    ),
  );
  return BattleState(
    currentDayIndex: currentDayIndex,
    historyDays: historyDays,
    trainingDays: trainingDays,
    visibleKlineCount: visibleKlineCount,
    visibleStartIndex: visibleStartIndex,
    phase: phase,
    isReplayMode: isReplayMode,
    initialStartIndex: initialStartIndex,
    isFinalized: isFinalized,
    allKlineData: klineData,
  );
}

void main() {
  // 默认配置下 trainingEndIndex = 300 + 150 - 1 = 449 (CR-004)

  group('BattleNavigation - nextDay', () {
    final navigation = BattleNavigation();

    test('正常推进：下一天', () {
      final state = _makeState(currentDayIndex: 350);
      final (newIndex, newStart, canProceed) = navigation.nextDay(state);
      expect(newIndex, equals(351));
      expect(canProceed, isTrue);
      // newStart = max(0, 351 - 100 + 1) = 252
      expect(newStart, equals(252));
    });

    test('到达训练终点：不再推进', () {
      // trainingEndIndex = initialStartIndex + trainingDays - 1
      // CR-004: 100+150-1=249 → 300+150-1=449
      final state = _makeState(
        currentDayIndex: 449, // = 300 + 150 - 1
        initialStartIndex: 300,
        trainingDays: 150,
      );
      final (newIndex, _, canProceed) = navigation.nextDay(state);
      expect(newIndex, equals(449));
      expect(canProceed, isFalse);
    });

    test('到达数据末尾：不再推进', () {
      // CR-004: 数据长度 300→500，数据末尾 299→499
      final state = _makeState(currentDayIndex: 499);
      final (newIndex, _, canProceed) = navigation.nextDay(state);
      expect(newIndex, equals(499));
      expect(canProceed, isFalse);
    });

    test('可见窗口滑动：newStart 正确', () {
      final state = _makeState(
        currentDayIndex: 300,
        visibleKlineCount: 100, // CR-004: 60→100
        visibleStartIndex: 201, // CR-004: 41→201 (= 300 - 100 + 1)
      );
      final (newIndex, newStart, canProceed) = navigation.nextDay(state);
      expect(newIndex, equals(301));
      expect(canProceed, isTrue);
      // newStart = max(0, 301 - 100 + 1) = 202
      expect(newStart, equals(202));
    });
  });

  group('BattleNavigation - previousDay', () {
    final navigation = BattleNavigation();

    test('正常回退：上一天', () {
      final state = _makeState(currentDayIndex: 350);
      final (newIndex, newStart, canProceed) = navigation.previousDay(state);
      expect(newIndex, equals(349));
      expect(canProceed, isTrue);
    });

    test('已到达历史起点：不再回退', () {
      // CR-004: historyDays 100→300
      final state = _makeState(currentDayIndex: 300, historyDays: 300);
      final (newIndex, _, canProceed) = navigation.previousDay(state);
      expect(newIndex, equals(300));
      expect(canProceed, isFalse);
    });

    test('在历史起点之前：不再回退', () {
      // CR-004: historyDays 100→300
      final state = _makeState(currentDayIndex: 250, historyDays: 300);
      final (newIndex, _, canProceed) = navigation.previousDay(state);
      expect(newIndex, equals(250));
      expect(canProceed, isFalse);
    });
  });

  group('BattleNavigation - handleNextStep', () {
    final navigation = BattleNavigation();

    test('复盘模式：所有操作被禁用', () {
      final state = _makeState(isReplayMode: true);
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isFalse);
      expect(nextDay, isFalse);
      expect(setClosing, isFalse);
    });

    test('训练已结束：不再推进', () {
      final state = _makeState(isFinalized: true);
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isFalse);
      expect(nextDay, isFalse);
      expect(setClosing, isFalse);
    });

    test('开盘阶段：切到收盘阶段', () {
      final state = _makeState(phase: TrainingPhase.opening);
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isFalse);
      expect(nextDay, isFalse);
      expect(setClosing, isTrue);
    });

    test('收盘阶段 + 未到终点：推进下一天', () {
      // CR-004: trainingEndIndex = 449, currentDayIndex = 350
      final state = _makeState(
        phase: TrainingPhase.closing,
        currentDayIndex: 350,
      );
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isFalse);
      expect(nextDay, isTrue);
      expect(setClosing, isFalse);
    });

    test('收盘阶段 + 已到终点：处理训练结束', () {
      // CR-004: currentDayIndex = 449, trainingEndIndex = 449
      final state = _makeState(
        phase: TrainingPhase.closing,
        currentDayIndex: 449,
      );
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isTrue);
      expect(nextDay, isFalse);
      expect(setClosing, isFalse);
    });

    test('收盘阶段 + 到达数据末尾：不推进', () {
      // CR-004: 数据长度 500，末尾 499
      final state = _makeState(
        phase: TrainingPhase.closing,
        currentDayIndex: 499,
      );
      final (handleEnd, nextDay, setClosing) = navigation.handleNextStep(state);
      expect(handleEnd, isFalse);
      expect(nextDay, isFalse);
      expect(setClosing, isFalse);
    });
  });

  group('BattleNavigation - handleReplayNextStep', () {
    final navigation = BattleNavigation();

    test('开盘阶段：切到收盘阶段', () {
      final state = _makeState(phase: TrainingPhase.opening);
      final (setClosing, nextDayAndOpen) =
          navigation.handleReplayNextStep(state);
      expect(setClosing, isTrue);
      expect(nextDayAndOpen, isFalse);
    });

    test('收盘阶段 + 未到数据末尾：推进下一天并开盘', () {
      // CR-004: 数据长度 500，currentDayIndex=350 < 499
      final state = _makeState(
        phase: TrainingPhase.closing,
        currentDayIndex: 350,
      );
      final (setClosing, nextDayAndOpen) =
          navigation.handleReplayNextStep(state);
      expect(setClosing, isFalse);
      expect(nextDayAndOpen, isTrue);
    });

    test('收盘阶段 + 到达数据末尾：不推进', () {
      // CR-004: 数据长度 500，末尾 499
      final state = _makeState(
        phase: TrainingPhase.closing,
        currentDayIndex: 499,
      );
      final (setClosing, nextDayAndOpen) =
          navigation.handleReplayNextStep(state);
      expect(setClosing, isFalse);
      expect(nextDayAndOpen, isFalse);
    });
  });

  group('BattleNavigation - isAtTrainingEnd', () {
    final navigation = BattleNavigation();

    test('在终点处', () {
      // CR-004: trainingEndIndex = 449
      final state = _makeState(currentDayIndex: 449);
      expect(navigation.isAtTrainingEnd(state), isTrue);
    });

    test('超过终点', () {
      final state = _makeState(currentDayIndex: 450);
      expect(navigation.isAtTrainingEnd(state), isTrue);
    });

    test('未到终点', () {
      // CR-004: currentDayIndex 100→350 (in closing 阶段之前 100+150-1=249，仍 < 449)
      // 此处用 350 表示在训练中段
      final state = _makeState(currentDayIndex: 350);
      expect(navigation.isAtTrainingEnd(state), isFalse);
    });
  });

  group('BattleNavigation - canProceed', () {
    final navigation = BattleNavigation();

    test('可推进：未到终点且未到数据末尾', () {
      // CR-004: trainingEndIndex=449, dataLength-1=499
      final state = _makeState(currentDayIndex: 350);
      expect(navigation.canProceed(state), isTrue);
    });

    test('不可推进：到达终点', () {
      // CR-004: trainingEndIndex = 449
      final state = _makeState(currentDayIndex: 449);
      expect(navigation.canProceed(state), isFalse);
    });

    test('不可推进：到达数据末尾', () {
      // CR-004: 数据长度 500 - 1 = 499
      final state = _makeState(currentDayIndex: 499);
      expect(navigation.canProceed(state), isFalse);
    });
  });
}
