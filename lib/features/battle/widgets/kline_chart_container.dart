import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart';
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

    // 获取可视窗口范围
    final startIndex = displayState.effectiveVisibleStartIndex;
    final visibleCount = displayState.effectiveVisibleKlineCount;
    final endIndex = (startIndex + visibleCount)
        .clamp(0, displayState.displayKlineData.length);

    // 计算平均成本用于 K 线图显示
    final avgPositionCost = state.hasPosition
        ? TradingCalculator.calculateAvgCost(
            totalPositionCost: state.positionCost,
            positionQuantity: state.positionQuantity)
        : null;

    // Task-11: 透传上证数据（先获取全量数据，再按可视窗口切片）
    // - 仅当 showShanghaiIndex=true 时透传（避免无谓渲染）
    // - 数据来源：notifier.displayShanghaiIndexData（已过滤周期）
    final List<IndexModel>? allShanghaiData =
        state.showShanghaiIndex ? notifier.displayShanghaiIndexData : null;

    // [REQ-055] 将KlineData转换为KlineChart所需的格式（按可视范围过滤）
    final displayKlineData = displayState.displayKlineData;
    final klineStartIndex = startIndex.clamp(0, displayKlineData.length);
    final klineEndIndex = endIndex.clamp(0, displayKlineData.length);
    final rawVisibleKlineData =
        displayKlineData.sublist(klineStartIndex, klineEndIndex);

    // Task-11: 按可视窗口切片上证数据，确保与股票数据对齐
    // AC-004: 相同索引范围切片，AC-017: 数据长度不一致时对齐到较短长度
    List<IndexModel>? visibleShanghaiData;
    int alignedLength = rawVisibleKlineData.length;
    if (allShanghaiData != null && allShanghaiData.isNotEmpty) {
      final shanghaiStartIndex = startIndex.clamp(0, allShanghaiData.length);
      final shanghaiEndIndex = endIndex.clamp(0, allShanghaiData.length);
      final slicedShanghai = allShanghaiData.sublist(
        shanghaiStartIndex,
        shanghaiEndIndex,
      );

      // 只有当上证数据有效时才进行对齐
      if (slicedShanghai.isNotEmpty) {
        alignedLength = rawVisibleKlineData.length < slicedShanghai.length
            ? rawVisibleKlineData.length
            : slicedShanghai.length;
        visibleShanghaiData = slicedShanghai.sublist(0, alignedLength);
      }
    }

    // Task-11: 对齐到较短长度后，再转换为 KlineData
    final klineData = rawVisibleKlineData.sublist(0, alignedLength).map((k) {
      return KlineData(
        date: k.dateTime,
        open: k.open,
        high: k.high,
        low: k.low,
        close: k.close,
        volume: k.volume,
      );
    }).toList();

    // 按可视范围过滤指标数据
    final visibleMa5 = displayState.displayMa5.length > endIndex
        ? displayState.displayMa5.sublist(startIndex, endIndex)
        : displayState.displayMa5;
    final visibleMa10 = displayState.displayMa10.length > endIndex
        ? displayState.displayMa10.sublist(startIndex, endIndex)
        : displayState.displayMa10;
    final visibleMa30 = displayState.displayMa30.length > endIndex
        ? displayState.displayMa30.sublist(startIndex, endIndex)
        : displayState.displayMa30;
    final visibleVolumes = displayState.displayVolumes.length > endIndex
        ? displayState.displayVolumes.sublist(startIndex, endIndex)
        : displayState.displayVolumes;
    final visibleMacd = displayState.displayMacd.length > endIndex
        ? displayState.displayMacd.sublist(startIndex, endIndex)
        : displayState.displayMacd;

    // 过滤tradePoints（基于displayIndex）
    final visibleTradePoints = displayState.displayTradePoints
        .where((tp) => tp.index >= startIndex && tp.index < endIndex)
        .map((tp) => TradePoint(
              index: tp.index - startIndex,
              price: tp.price,
              isBuy: tp.isBuy,
              label: tp.label,
              date: tp.date,
              tradeId: tp.tradeId,
              quantity: tp.quantity,
            ))
        .toList();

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
          ma5: visibleMa5,
          ma10: visibleMa10,
          ma30: visibleMa30,
          volumes: visibleVolumes,
          macdData: visibleMacd,
          tradePoints: visibleTradePoints,
          currentOpenPrice: displayKlineData.isNotEmpty &&
                  displayState.currentDisplayIndex < displayKlineData.length
              ? displayKlineData[displayState.currentDisplayIndex].open
              : state.currentKline?.open,
          positionCost: avgPositionCost,
          // Task-11: 透传切片后的上证数据
          shanghaiIndexData: visibleShanghaiData,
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
