import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/trading_calculator.dart';
import 'package:kline_trainer/features/training/widgets/kline_chart.dart';

class KlineChartContainer extends ConsumerStatefulWidget {
  const KlineChartContainer({super.key});

  @override
  ConsumerState<KlineChartContainer> createState() =>
      _KlineChartContainerState();
}

class _KlineChartContainerState extends ConsumerState<KlineChartContainer> {
  double _lastScale = 1.0;
  DateTime? _lastGestureTime;
  static const _throttleDuration = Duration(milliseconds: 100);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(battleProvider);
    final notifier = ref.read(battleProvider.notifier);

    // [REQ-055] 获取当前周期的displayKlineState
    final displayState = notifier.displayKlineState;

    // 计算平均成本用于 K 线图显示
    final avgPositionCost = state.hasPosition
        ? TradingCalculator.calculateAvgCost(
            totalPositionCost: state.positionCost,
            positionQuantity: state.positionQuantity)
        : null;

    // Task-10: 透传上证数据
    // - 仅当 showShanghaiIndex=true 时透传（避免无谓渲染）
    // - 数据来源：notifier.displayShanghaiIndexData（已过滤周期）
    final List<IndexModel>? shanghaiIndexData = state.showShanghaiIndex
        ? notifier.displayShanghaiIndexData
        : null;

    // [REQ-055] 将KlineData转换为KlineChart所需的格式
    final klineData = displayState.displayKlineData.map((k) {
      return KlineData(
        date: k.dateTime,
        open: k.open,
        high: k.high,
        low: k.low,
        close: k.close,
        volume: k.volume,
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border:
            Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5)),
      ),
      child: GestureDetector(
        onScaleStart: _onScaleStart,
        onScaleUpdate: _onScaleUpdate,
        onHorizontalDragStart: _onHorizontalDragStart,
        onHorizontalDragUpdate: _onHorizontalDragUpdate,
        child: KlineChart(
          klineData: klineData,
          ma5: displayState.displayMa5,
          ma10: displayState.displayMa10,
          ma30: displayState.displayMa30,
          volumes: displayState.displayVolumes,
          macdData: displayState.displayMacd,
          tradePoints: displayState.displayTradePoints,
          currentOpenPrice: displayState.displayKlineData.isNotEmpty &&
                  displayState.currentDisplayIndex <
                      displayState.displayKlineData.length
              ? displayState
                  .displayKlineData[displayState.currentDisplayIndex].open
              : state.currentKline?.open,
          positionCost: avgPositionCost,
          // Task-10: 透传上证数据
          shanghaiIndexData: shanghaiIndexData,
        ),
      ),
    );
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastScale = 1.0;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (!_shouldProcessGesture()) return;

    final scaleDelta = details.scale / _lastScale;
    _lastScale = details.scale;

    if (scaleDelta > 1.05) {
      final shouldAlert = ref.read(battleProvider.notifier).zoomOut();
      if (shouldAlert) _showBoundaryAlert('已达到最小缩放级别');
    } else if (scaleDelta < 0.95) {
      final shouldAlert = ref.read(battleProvider.notifier).zoomIn();
      if (shouldAlert) _showBoundaryAlert('已达到最大放大级别');
    }

    _lastGestureTime = DateTime.now();
  }

  void _onHorizontalDragStart(DragStartDetails details) {}

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_shouldProcessGesture()) return;

    final delta = details.primaryDelta ?? 0;
    final threshold = 20.0;

    if (delta > threshold) {
      final shouldAlert = ref.read(battleProvider.notifier).slideRight();
      if (shouldAlert) _showBoundaryAlert('已到达最右边');
    } else if (delta < -threshold) {
      final shouldAlert = ref.read(battleProvider.notifier).slideLeft();
      if (shouldAlert) _showBoundaryAlert('已到达最左边');
    }

    _lastGestureTime = DateTime.now();
  }

  bool _shouldProcessGesture() {
    if (_lastGestureTime == null) return true;
    final diff = DateTime.now().difference(_lastGestureTime!);
    return diff >= _throttleDuration;
  }

  void _showBoundaryAlert(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
