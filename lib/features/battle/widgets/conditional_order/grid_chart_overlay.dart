// K线图网格叠加层
//
// [REQ-054] AC-CO-006/007/008/009/025
// 关键设计：
// 1. **零侵入**：不修改 kline_chart.dart 的 _drawTradePoints 函数
// 2. **独立 Painter**：网格叠加层用单独的 CustomPainter 绘制
// 3. **状态驱动**：监听 conditionalOrderProvider.levelsByOrderId
// 4. **IgnorePointer**：叠加层不阻挡 K线图手势
//
// 视觉规范：
// - 上/下边界线：AppColors.chartBlue 实线，宽度 1px（与 _drawHorizontalDashedLine 同色）
// - 中间档位虚线：浅灰（pending）/ 绿（triggered）/ 红（failed）
// - 档位末端标记：triggered=✓ 绿色，failed=⊘ 红色
//
// 用法：
// ```dart
// GridChartOverlay(
//   levelsByOrderId: ref.watch(conditionalOrderProvider).levelsByOrderId,
//   minY: ...,
//   maxY: ...,
// )
// ```

import 'package:flutter/material.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/shared/constants/app_colors.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 网格叠加层 Widget
///
/// 包裹在 K线图 Stack 中，监听档位变化自动重绘。
class GridChartOverlay extends StatelessWidget {
  /// 按 orderId 分组的档位列表
  final Map<int, List<GridLevel>> levelsByOrderId;

  /// K线图最小 Y 坐标（价格坐标）
  final double minY;

  /// K线图最大 Y 坐标（价格坐标）
  final double maxY;

  const GridChartOverlay({
    super.key,
    required this.levelsByOrderId,
    required this.minY,
    required this.maxY,
  });

  @override
  Widget build(BuildContext context) {
    if (levelsByOrderId.isEmpty) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: GridOverlayPainter(
          levelsByOrderId: levelsByOrderId,
          minY: minY,
          maxY: maxY,
        ),
      ),
    );
  }
}

/// 网格叠加层绘制器
///
/// 绘制流程：
/// 1. 边界横线（isBoundary=true 的档位）
/// 2. 中间档位虚线（按状态着色）
/// 3. 已触发/失败档位末端标记（✓/⊘）
class GridOverlayPainter extends CustomPainter {
  final Map<int, List<GridLevel>> levelsByOrderId;
  final double minY;
  final double maxY;

  /// 价格比较容差（与 K线图边界保持一致）
  static const double _priceTolerance = 0.0001;

  /// 虚线 dash 宽度
  static const double _dashWidth = 5.0;

  /// 虚线 dash 间隔
  static const double _dashSpace = 3.0;

  /// 状态标记距图表右边缘的偏移
  static const double _markerRightOffset = 5.0;

  /// 状态标记字号
  static const double _markerFontSize = 9.0;

  GridOverlayPainter({
    required this.levelsByOrderId,
    required this.minY,
    required this.maxY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (levelsByOrderId.isEmpty || minY >= maxY) return;

    for (final levels in levelsByOrderId.values) {
      if (levels.isEmpty) continue;
      _drawBoundaryLines(canvas, size, levels);
      _drawStepLines(canvas, size, levels);
      _drawLevelMarkers(canvas, size, levels);
    }
  }

  /// 绘制上下边界实线（isBoundary=true）
  void _drawBoundaryLines(
      Canvas canvas, Size size, List<GridLevel> levels) {
    final paint = Paint()
      ..color = AppColors.chartBlue
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;

    for (final level in levels) {
      if (!level.isBoundary) continue;
      final y = _priceToY(level.price, size);
      // 价格超出图表范围时跳过
      if (y < 0 || y > size.height) continue;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  /// 绘制中间档位虚线（按状态着色）
  void _drawStepLines(Canvas canvas, Size size, List<GridLevel> levels) {
    for (final level in levels) {
      if (level.isBoundary) continue; // 边界由实线处理
      final y = _priceToY(level.price, size);
      if (y < 0 || y > size.height) continue;

      final paint = _getStepLinePaint(level.state);
      _drawHorizontalDashed(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  /// 获取档位虚线 paint
  Paint _getStepLinePaint(GridLevelState state) {
    switch (state) {
      case GridLevelState.triggered:
        return Paint()
          ..color = AppColors.chartGreen
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true;
      case GridLevelState.failed:
        return Paint()
          ..color = AppColors.chartRed
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true;
      case GridLevelState.pending:
        return Paint()
          ..color = AppTheme.muted.withOpacity(0.5)
          ..strokeWidth = 0.5
          ..style = PaintingStyle.stroke
          ..isAntiAlias = true;
    }
  }

  /// 绘制档位末端状态标记（✓/⊘）
  void _drawLevelMarkers(
      Canvas canvas, Size size, List<GridLevel> levels) {
    for (final level in levels) {
      if (level.state == GridLevelState.pending) continue;
      if (level.isBoundary) continue; // 边界档不画标记（避免与 B/S 标签冲突）

      final y = _priceToY(level.price, size);
      if (y < -10 || y > size.height + 10) continue;

      if (level.state == GridLevelState.triggered) {
        _drawCheckmark(canvas, size, y);
      } else if (level.state == GridLevelState.failed) {
        _drawCrossMark(canvas, size, y);
      }
    }
  }

  /// 绘制对勾（触发成功，绿色）
  void _drawCheckmark(Canvas canvas, Size size, double y) {
    const text = '✓';
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: AppColors.chartGreen,
          fontSize: _markerFontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    // 放在图表右侧内
    final x = size.width - textPainter.width - _markerRightOffset;
    textPainter.paint(canvas, Offset(x, y - textPainter.height / 2));
  }

  /// 绘制禁止符（失败，红色）
  void _drawCrossMark(Canvas canvas, Size size, double y) {
    const text = '⊘';
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: AppColors.chartRed,
          fontSize: _markerFontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    final x = size.width - textPainter.width - _markerRightOffset;
    textPainter.paint(canvas, Offset(x, y - textPainter.height / 2));
  }

  /// 价格 → Y 坐标
  double _priceToY(double price, Size size) {
    final priceRange = maxY - minY;
    if (priceRange <= 0) return size.height / 2;
    return size.height - ((price - minY) / priceRange) * size.height;
  }

  /// 绘制水平虚线
  void _drawHorizontalDashed(
      Canvas canvas, Offset start, Offset end, Paint paint) {
    double startX = start.dx;
    while (startX < end.dx) {
      final segEndX = (startX + _dashWidth) < end.dx
          ? startX + _dashWidth
          : end.dx;
      canvas.drawLine(
        Offset(startX, start.dy),
        Offset(segEndX, end.dy),
        paint,
      );
      startX += _dashWidth + _dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant GridOverlayPainter oldDelegate) {
    if (oldDelegate.minY != minY || oldDelegate.maxY != maxY) return true;
    if (oldDelegate.levelsByOrderId.length != levelsByOrderId.length) {
      return true;
    }
    // 深度比较：档位状态或价格变化时重绘
    for (final entry in levelsByOrderId.entries) {
      final oldLevels = oldDelegate.levelsByOrderId[entry.key];
      if (oldLevels == null || oldLevels.length != entry.value.length) {
        return true;
      }
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i].state != oldLevels[i].state ||
            (entry.value[i].price - oldLevels[i].price).abs() > _priceTolerance) {
          return true;
        }
      }
    }
    return false;
  }
}
