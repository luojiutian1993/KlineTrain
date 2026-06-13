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

    // Task-11: 透传上证数据（displayShanghaiIndexData 已按日期匹配）
    // - 仅当 showShanghaiIndex=true 时透传（避免无谓渲染）
    // - 数据来源：notifier.displayShanghaiIndexData（已过滤周期）
    // - [Bug-Fix] 传递 displayState 参数，确保可见范围一致
    final List<IndexModel>? allShanghaiData = state.showShanghaiIndex
        ? notifier.displayShanghaiIndexData(displayState: displayState)
        : null;

    // [REQ-055] 将KlineData转换为KlineChart所需的格式（按可视范围过滤）
    final displayKlineData = displayState.displayKlineData;
    final klineStartIndex = startIndex.clamp(0, displayKlineData.length);
    final klineEndIndex = endIndex.clamp(0, displayKlineData.length);
    final rawVisibleKlineData =
        displayKlineData.sublist(klineStartIndex, klineEndIndex);

    // Task-11: 透传上证数据（displayShanghaiIndexData 已按日期匹配）
    // 注意：displayShanghaiIndexData 已经返回与股票可见K线数量相同的数据
    // 不需要再切片！否则会导致索引错位
    // AC-004: 日期匹配对齐，AC-017: 数据长度一致
    final List<IndexModel>? visibleShanghaiData = allShanghaiData;

    // 股票K线数据保持完整，不受上证数据长度影响
    final klineData = rawVisibleKlineData.map((k) {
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
    // [P1-Fix] 正确处理边界情况：当指标数据长度不足时进行安全切片
    // 逻辑：先 clamp 到有效范围，再切片
    List<T> _sliceIndicator<T>(List<T> data, int start, int end) {
      // [Debug] 添加日志检查数据长度和内容
      // ignore: avoid_print
      print(
          '[KlineChart] _sliceIndicator: data.length=${data.length}, start=$start, end=$end');
      final safeStart = start.clamp(0, data.length);
      final safeEnd = end.clamp(safeStart, data.length);
      // [Debug] 检查 VolumeData 的值
      // ignore: avoid_print
      if (data.isNotEmpty && safeEnd > safeStart) {
        final sliced = data.sublist(safeStart, safeEnd);
        if (sliced.isNotEmpty) {
          final first = sliced.first;
          final last = sliced.last;
          if (first is VolumeData && last is VolumeData) {
            print(
                '[KlineChart] Volumes: first=${first.volume}, last=${last.volume}');
          }
        }
      }
      // [Debug] 日志
      // ignore: avoid_print
      print(
          '[KlineChart] _sliceIndicator: safeStart=$safeStart, safeEnd=$safeEnd, result.length=${safeEnd - safeStart}');
      return data.sublist(safeStart, safeEnd);
    }

    // [Debug] 日志检查索引和长度
    // ignore: avoid_print
    print(
        '[KlineChart] 周月季年指标: startIndex=$startIndex, endIndex=$endIndex, displayKlineData.length=${displayState.displayKlineData.length}, displayMa5.length=${displayState.displayMa5.length}, displayVolumes.length=${displayState.displayVolumes.length}');

    final visibleMa5 =
        _sliceIndicator(displayState.displayMa5, startIndex, endIndex);
    final visibleMa10 =
        _sliceIndicator(displayState.displayMa10, startIndex, endIndex);
    final visibleMa30 =
        _sliceIndicator(displayState.displayMa30, startIndex, endIndex);
    final visibleVolumes =
        _sliceIndicator(displayState.displayVolumes, startIndex, endIndex);
    final visibleMacd =
        _sliceIndicator(displayState.displayMacd, startIndex, endIndex);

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
