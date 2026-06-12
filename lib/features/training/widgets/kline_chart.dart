import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart'
    show TradePoint;
import 'package:kline_trainer/shared/constants/app_colors.dart';
import 'package:kline_trainer/theme/app_theme.dart';

class KlineChart extends StatelessWidget {
  final List<KlineData> klineData;
  final List<double>? ma5;
  final List<double>? ma10;
  final List<double>? ma20;
  final List<double>? ma30;
  final List<VolumeData> volumes;
  final List<MacdData> macdData;
  final List<TradePoint>? tradePoints;
  final double? currentOpenPrice;
  final double? positionCost;
  // Task-10 透传：上证指数数据
  final List<IndexModel>? shanghaiIndexData;

  const KlineChart({
    super.key,
    required this.klineData,
    this.ma5,
    this.ma10,
    this.ma20,
    this.ma30,
    required this.volumes,
    required this.macdData,
    this.tradePoints,
    this.currentOpenPrice,
    this.positionCost,
    this.shanghaiIndexData,
  });

  @override
  Widget build(BuildContext context) {
    if (klineData.isEmpty && volumes.isEmpty && macdData.isEmpty) {
      return const Center(
        child: Text('暂无数据'),
      );
    }

    return _buildPriceChart();
  }

  Widget _buildPriceChart() {
    double minPrice = double.infinity;
    double maxPrice = double.negativeInfinity;

    for (var data in klineData) {
      if (data.low < minPrice) minPrice = data.low;
      if (data.high > maxPrice) maxPrice = data.high;
    }

    if (tradePoints != null) {
      for (var point in tradePoints!) {
        if (point.price < minPrice) minPrice = point.price;
        if (point.price > maxPrice) maxPrice = point.price;
      }
    }

    return ClipRect(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CandleStickChart(
              klineData: klineData,
              ma5: ma5,
              ma10: ma10,
              ma20: ma20,
              ma30: ma30,
              minY: minPrice * 0.98,
              maxY: maxPrice * 1.02,
              tradePoints: tradePoints,
              currentOpenPrice: currentOpenPrice,
              positionCost: positionCost,
              // Task-11: 透传上证数据到 CandleStickChart
              shanghaiIndexData: shanghaiIndexData,
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: _buildPriceLegend(),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceLegend() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ma5 != null && ma5!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                'MA5: ${ma5!.last.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 10, color: AppTheme.ma5),
              ),
            ),
          if (ma10 != null && ma10!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                'MA10: ${ma10!.last.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 10, color: Colors.purple),
              ),
            ),
          if (ma20 != null && ma20!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                'MA20: ${ma20!.last.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 10, color: Colors.orange),
              ),
            ),
          if (ma30 != null && ma30!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                'MA30: ${ma30!.last.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 10, color: Colors.blue),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVolumeChart() {
    final maxVolume =
        volumes.map((v) => v.volume).reduce((a, b) => a > b ? a : b);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxVolume * 1.2,
              barTouchData: BarTouchData(enabled: false),
              titlesData: const FlTitlesData(
                show: false,
              ),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxVolume / 4,
                getDrawingHorizontalLine: (value) {
                  return FlLine(
                    color: Colors.grey.withOpacity(0.2),
                    strokeWidth: 0.5,
                  );
                },
              ),
              barGroups: volumes
                  .asMap()
                  .entries
                  .map(
                    (entry) => BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: entry.value.volume,
                          color: entry.value.isUp ? Colors.red : Colors.green,
                          width: 4,
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        Positioned(
          top: 4,
          left: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.8),
              borderRadius: BorderRadius.circular(2),
            ),
            child: const Text(
              '成交量',
              style: TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMacdChart() {
    double maxMacd = macdData
        .map((m) => m.macd)
        .reduce((a, b) => a.abs() > b.abs() ? a : b)
        .abs();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxMacd * 1.2,
              minY: -maxMacd * 1.2,
              barTouchData: BarTouchData(enabled: false),
              titlesData: const FlTitlesData(
                show: false,
              ),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxMacd / 2,
                getDrawingHorizontalLine: (value) {
                  return FlLine(
                    color: Colors.grey.withOpacity(0.2),
                    strokeWidth: 0.5,
                  );
                },
              ),
              barGroups: macdData
                  .asMap()
                  .entries
                  .map(
                    (entry) => BarChartGroupData(
                      x: entry.key,
                      barRods: [
                        BarChartRodData(
                          toY: entry.value.macd,
                          color:
                              entry.value.macd > 0 ? Colors.red : Colors.green,
                          width: 3,
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        Positioned(
          top: 4,
          left: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.8),
              borderRadius: BorderRadius.circular(2),
            ),
            child: const Text(
              'MACD',
              style: TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
        ),
      ],
    );
  }
}

class CandleStickChart extends StatelessWidget {
  final List<KlineData> klineData;
  final List<double>? ma5;
  final List<double>? ma10;
  final List<double>? ma20;
  final List<double>? ma30;
  final double minY;
  final double maxY;
  final List<TradePoint>? tradePoints;
  final double? currentOpenPrice;
  final double? positionCost;
  // Task-10 透传
  final List<IndexModel>? shanghaiIndexData;

  const CandleStickChart({
    super.key,
    required this.klineData,
    this.ma5,
    this.ma10,
    this.ma20,
    this.ma30,
    required this.minY,
    required this.maxY,
    this.tradePoints,
    this.currentOpenPrice,
    this.positionCost,
    this.shanghaiIndexData,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SizedBox(
        height: 280,
        child: Stack(
          children: [
            CandleStickChartPainter(
              klineData: klineData,
              ma5: ma5,
              ma10: ma10,
              ma20: ma20,
              ma30: ma30,
              minY: minY,
              maxY: maxY,
              tradePoints: tradePoints,
              currentOpenPrice: currentOpenPrice,
              positionCost: positionCost,
              shanghaiIndexData: shanghaiIndexData,
            ),
          ],
        ),
      ),
    );
  }
}

class CandleStickChartPainter extends StatelessWidget {
  final List<KlineData> klineData;
  final List<double>? ma5;
  final List<double>? ma10;
  final List<double>? ma20;
  final List<double>? ma30;
  final double minY;
  final double maxY;
  final List<TradePoint>? tradePoints;
  final double? currentOpenPrice;
  final double? positionCost;
  // Task-10 透传
  final List<IndexModel>? shanghaiIndexData;

  const CandleStickChartPainter({
    super.key,
    required this.klineData,
    this.ma5,
    this.ma10,
    this.ma20,
    this.ma30,
    required this.minY,
    required this.maxY,
    this.tradePoints,
    this.currentOpenPrice,
    this.positionCost,
    this.shanghaiIndexData,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _CandleStickPainter(
        klineData: klineData,
        ma5: ma5,
        ma10: ma10,
        ma20: ma20,
        ma30: ma30,
        minY: minY,
        maxY: maxY,
        tradePoints: tradePoints,
        currentOpenPrice: currentOpenPrice,
        positionCost: positionCost,
        shanghaiIndexData: shanghaiIndexData,
      ),
    );
  }
}

class _CandleStickPainter extends CustomPainter {
  final List<KlineData> klineData;
  final List<double>? ma5;
  final List<double>? ma10;
  final List<double>? ma20;
  final List<double>? ma30;
  final double minY;
  final double maxY;
  final List<TradePoint>? tradePoints;
  final double? currentOpenPrice;
  final double? positionCost;
  // Task-10 透传（Task-11 在 paint() 中调用 _drawShanghaiIndexBars）
  final List<IndexModel>? shanghaiIndexData;

  _CandleStickPainter({
    required this.klineData,
    this.ma5,
    this.ma10,
    this.ma20,
    this.ma30,
    required this.minY,
    required this.maxY,
    this.tradePoints,
    this.currentOpenPrice,
    this.positionCost,
    this.shanghaiIndexData,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (klineData.isEmpty) return;

    final double candleWidth = size.width / klineData.length;
    final double priceRange = maxY - minY;

    for (int i = 0; i < klineData.length; i++) {
      final data = klineData[i];
      final double x = i * candleWidth + candleWidth / 2;
      final double openY =
          size.height - ((data.open - minY) / priceRange) * size.height;
      final double closeY =
          size.height - ((data.close - minY) / priceRange) * size.height;
      final double highY =
          size.height - ((data.high - minY) / priceRange) * size.height;
      final double lowY =
          size.height - ((data.low - minY) / priceRange) * size.height;

      final bool isUp = data.close >= data.open;
      final paint = Paint()
        ..color = isUp ? Colors.red : Colors.green
        ..strokeWidth = 1
        ..isAntiAlias = true;

      canvas.drawLine(Offset(x, highY), Offset(x, lowY), paint);

      final rectPaint = Paint()
        ..color = isUp ? Colors.red : Colors.green
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      final rectHeight = (closeY - openY).abs();
      final rectTop = isUp ? openY : closeY;
      final rectWidth = candleWidth * 0.6;

      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x, rectTop + rectHeight / 2),
          width: rectWidth,
          height: rectHeight > 1 ? rectHeight : 1,
        ),
        rectPaint,
      );
    }

    // Task-11: 在 K 线柱之后、MA 线之前绘制上证柱线图（AC-004, AC-005, AC-019）
    if (shanghaiIndexData != null && shanghaiIndexData!.isNotEmpty) {
      _drawShanghaiIndexBars(canvas, size);
    }

    if (ma5 != null) _drawSmoothLine(canvas, size, ma5!, AppTheme.ma5);
    if (ma10 != null) _drawSmoothLine(canvas, size, ma10!, Colors.purple);
    if (ma20 != null) _drawSmoothLine(canvas, size, ma20!, Colors.orange);
    if (ma30 != null) _drawSmoothLine(canvas, size, ma30!, Colors.blue);

    if (currentOpenPrice != null) {
      _drawHorizontalDashedLine(
          canvas, size, currentOpenPrice!, AppColors.chartBlue);
    }

    if (positionCost != null && positionCost! > 0) {
      _drawHorizontalDashedLine(
          canvas, size, positionCost!, AppColors.chartRed);
    }

    if (tradePoints != null && tradePoints!.isNotEmpty) {
      _drawTradePoints(canvas, size);
    }
  }

  // ─────────────────────────────────────────────────────
  // Task-11: 上证柱线图叠加渲染（AC-004, AC-005, AC-016, AC-017, AC-018, AC-019, BR-003, BR-004）
  // ─────────────────────────────────────────────────────
  /// 上证柱线图颜色（BR-004：浅蓝色，固定不区分涨/跌）
  static const Color _shanghaiIndexColor = Color(0xFF5DADE2);

  /// 绘制上证柱线图（叠加在主图底部 1/3 区域）
  /// - 颜色：浅蓝色 0xFF5DADE2（BR-004）
  /// - X 轴：与个股 K 线同一公式 `i * candleWidth + candleWidth / 2`（AC-019）
  /// - 柱体宽度：`candleWidth * 0.5`（略窄于个股 K 线）
  /// - 高度压缩：`compressionRatio = 0.3`（主图底部 1/3，BR-003）
  /// - Y 坐标：使用上证数据自身的 min/max 归一化（股票 25-30 vs 上证 3000+ 数值范围差异大）
  void _drawShanghaiIndexBars(Canvas canvas, Size size) {
    if (shanghaiIndexData == null || shanghaiIndexData!.isEmpty) return;

    // 与个股 K 线完全相同的 X 轴算法 → AC-019 时间轴对齐
    final double candleWidth = size.width / klineData.length;

    // 计算上证数据自身的 min/max（BR-003 修正：不能用个股的 maxY/minY）
    double indexHigh = double.negativeInfinity;
    double indexLow = double.infinity;
    for (final data in shanghaiIndexData!) {
      if (data.high > indexHigh) indexHigh = data.high;
      if (data.low < indexLow) indexLow = data.low;
    }
    final double indexRange = indexHigh - indexLow;
    if (indexRange <= 0) return; // 防御：上证价格范围为 0 时跳过

    // BR-003：高度压缩 1/3（柱体位于主图底部 1/3 区域）
    const double compressionRatio = 0.3;
    final double availableHeight = size.height * compressionRatio;
    final double bottomOffset = size.height - availableHeight; // 底部 1/3 区域的顶部 Y

    // BR-004：浅蓝色（不区分涨/跌）
    final linePaint = Paint()
      ..color = _shanghaiIndexColor
      ..strokeWidth = 1
      ..isAntiAlias = true;

    final fillPaint = Paint()
      ..color = _shanghaiIndexColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // AC-016：用 OHLC 四字段绘制实体 + 影线
    final int maxBars = shanghaiIndexData!.length < klineData.length
        ? shanghaiIndexData!.length
        : klineData.length;
    for (int i = 0; i < maxBars; i++) {
      final data = shanghaiIndexData![i];

      // X 坐标：与个股 K 线同一公式
      final double x = i * candleWidth + candleWidth / 2;

      // Y 坐标：用上证数据自身 min/max 归一化到主图底部 1/3 区域
      final double openY = bottomOffset +
          availableHeight -
          ((data.open - indexLow) / indexRange) * availableHeight;
      final double closeY = bottomOffset +
          availableHeight -
          ((data.close - indexLow) / indexRange) * availableHeight;
      final double highY = bottomOffset +
          availableHeight -
          ((data.high - indexLow) / indexRange) * availableHeight;
      final double lowY = bottomOffset +
          availableHeight -
          ((data.low - indexLow) / indexRange) * availableHeight;

      // 影线：high → low
      canvas.drawLine(Offset(x, highY), Offset(x, lowY), linePaint);

      // 柱体（实心矩形）
      final double rectHeight = (closeY - openY).abs();
      final double rectTop = closeY >= openY ? closeY : openY;
      final double rectWidth = candleWidth * 0.5; // 略窄于个股 K 线

      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x, rectTop + rectHeight / 2),
          width: rectWidth,
          height: rectHeight > 1 ? rectHeight : 1,
        ),
        fillPaint,
      );
    }
  }

  void _drawSmoothLine(
      Canvas canvas, Size size, List<double> values, Color color) {
    if (klineData.isEmpty || values.isEmpty) return;

    final double candleWidth = size.width / klineData.length;
    final double priceRange = maxY - minY;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    bool started = false;
    int startIndex = 0;

    for (int i = 0; i < values.length && i < klineData.length; i++) {
      if (values[i] == 0 || values[i].isNaN) continue;

      final x = i * candleWidth + candleWidth / 2;
      final y = size.height - ((values[i] - minY) / priceRange) * size.height;

      if (!started) {
        path.moveTo(x, y);
        started = true;
        startIndex = i;
      } else {
        final prevX = (i - 1) * candleWidth + candleWidth / 2;
        final prevY =
            size.height - ((values[i - 1] - minY) / priceRange) * size.height;
        final cpX = (prevX + x) / 2;
        path.quadraticBezierTo(prevX, prevY, cpX, (prevY + y) / 2);
      }
    }

    canvas.drawPath(path, linePaint);
  }

  void _drawTradePoints(Canvas canvas, Size size) {
    if (klineData.isEmpty || tradePoints == null || tradePoints!.isEmpty)
      return;

    final double candleWidth = size.width / klineData.length;
    final double priceRange = maxY - minY;
    const double fixedDashedLength = 30.0;
    const double dashedDashWidth = 3.0;
    const double dashedDashSpace = 2.0;
    // CR-004-Fix-Round4: 标签预留空间，确保 S/B 标记不会因为虚线过长而被裁切
    // 标签背景高度 = textPainter.height + 4 ≈ 16px，预留 18px 作为安全余量
    const double labelReservedHeight = 18.0;
    // 标签距离虚线终点的间距
    const double labelGap = 2.0;

    for (var point in tradePoints!) {
      if (point.index >= klineData.length) continue;

      final x = point.index * candleWidth + candleWidth / 2;
      final kline = klineData[point.index];

      double startY;
      if (point.isBuy) {
        startY = size.height - ((kline.high - minY) / priceRange) * size.height;
      } else {
        startY = size.height - ((kline.low - minY) / priceRange) * size.height;
      }

      final dashedPaint = Paint()
        ..color = AppColors.chartBlue
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;

      // CR-004-Fix-Round4: 根据可用空间限制虚线长度，避免标签超出图表区域
      // 买入：虚线从 startY 向上,需要为标签留出 labelReservedHeight 空间
      // 卖出：虚线从 startY 向下,需要为标签留出 labelReservedHeight 空间
      double maxAvailableLength;
      if (point.isBuy) {
        // 向上方向：从 startY 到 (labelReservedHeight + labelGap) 的距离
        maxAvailableLength = (startY - labelReservedHeight - labelGap)
            .clamp(0.0, double.infinity);
      } else {
        // 向下方向：从 startY 到 (size.height - labelReservedHeight - labelGap) 的距离
        maxAvailableLength =
            (size.height - startY - labelReservedHeight - labelGap)
                .clamp(0.0, double.infinity);
      }
      final actualDashedLength = maxAvailableLength < fixedDashedLength
          ? maxAvailableLength
          : fixedDashedLength;

      // 虚线终点 Y 坐标
      double dashedEndY = startY;
      if (point.isBuy) {
        double drawnLength = 0;
        double currentY = startY;
        final double minYBound = labelReservedHeight + labelGap;
        while (drawnLength < actualDashedLength && currentY > minYBound) {
          final endY = (currentY - dashedDashWidth) > minYBound
              ? currentY - dashedDashWidth
              : minYBound;
          canvas.drawLine(
            Offset(x, currentY),
            Offset(x, endY),
            dashedPaint,
          );
          currentY = endY - dashedDashSpace;
          drawnLength += dashedDashWidth + dashedDashSpace;
        }
        dashedEndY = currentY;
      } else {
        double drawnLength = 0;
        double currentY = startY;
        final double maxYBound = size.height - labelReservedHeight - labelGap;
        while (drawnLength < actualDashedLength && currentY < maxYBound) {
          final endY = (currentY + dashedDashWidth) < maxYBound
              ? currentY + dashedDashWidth
              : maxYBound;
          canvas.drawLine(
            Offset(x, currentY),
            Offset(x, endY),
            dashedPaint,
          );
          currentY = endY + dashedDashSpace;
          drawnLength += dashedDashWidth + dashedDashSpace;
        }
        dashedEndY = currentY;
      }

      final label = point.isBuy ? 'B' : 'S';
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: point.isBuy ? AppColors.chartRed : AppColors.chartGreen,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final labelBgWidth = textPainter.width + 6;
      final labelBgHeight = textPainter.height + 4;

      // CR-004-Fix-Round4: 严格限制标签在图表可见区域内
      // 买入：标签背景顶部 = 虚线终点 Y - 标签高度 - 间距
      //   如果超出顶部(< 0)，改为放在虚线起点下方
      // 卖出：标签背景顶部 = 虚线终点 Y + 间距
      //   如果超出底部(> size.height - 标签高度)，改为放在虚线起点上方
      double labelBgY;
      if (point.isBuy) {
        labelBgY = dashedEndY - labelBgHeight - labelGap;
        if (labelBgY < 0) {
          // 翻转：放在 startY 下方
          labelBgY = startY + labelGap;
        }
      } else {
        labelBgY = dashedEndY + labelGap;
        if (labelBgY + labelBgHeight > size.height) {
          // 翻转：放在 startY 上方
          labelBgY = startY - labelBgHeight - labelGap;
        }
      }

      // 最终防御：垂直方向 clamp 到 [0, size.height - labelBgHeight]
      if (labelBgY < 0) {
        labelBgY = 0;
      } else if (labelBgY + labelBgHeight > size.height) {
        labelBgY = size.height - labelBgHeight;
      }

      // 水平方向 clamp
      double labelBgX = x - labelBgWidth / 2;
      if (labelBgX < 0) {
        labelBgX = 0;
      } else if (labelBgX + labelBgWidth > size.width) {
        labelBgX = size.width - labelBgWidth;
      }

      final bgPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final bgBorderPaint = Paint()
        ..color = point.isBuy ? AppColors.chartRed : AppColors.chartGreen
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;

      canvas.drawRect(
        Rect.fromLTWH(labelBgX, labelBgY, labelBgWidth, labelBgHeight),
        bgPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(labelBgX, labelBgY, labelBgWidth, labelBgHeight),
        bgBorderPaint,
      );

      textPainter.paint(
        canvas,
        Offset(labelBgX + 3, labelBgY + 2),
      );
    }
  }

  void _drawHorizontalDashedLine(
      Canvas canvas, Size size, double price, Color color) {
    final priceRange = maxY - minY;
    final y = size.height - ((price - minY) / priceRange) * size.height;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const dashWidth = 5.0;
    const dashSpace = 3.0;
    double startX = 0;

    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, y),
        Offset(startX + dashWidth, y),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _CandleStickPainter oldDelegate) => true;
}
