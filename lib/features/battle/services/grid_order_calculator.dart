// 网格档位计算器
//
// 根据 GridOrderConfig 计算所有网格档位（买/卖方向、价格、数量、isBoundary）。
// 关键规则：
// 1. 上涨档：从 basePrice 向上，步长 = upliftType 决定（ratio/price）
// 2. 下跌档：从 basePrice 向下，步长 = downliftType 决定
// 3. 边界停止：sellPrice > upperPrice 或 buyPrice < lowerPrice 停止
// 4. 硬上限：上涨/下跌各最多 6 档
// 5. 倍数委托：1×, 2×, 3×, 4×, 5×（上限 5×，第 6 档截断）
// 6. 边界标记：price == upperPrice 或 price == lowerPrice 时 isBoundary=true

import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';

class GridOrderCalculator {
  /// 单方向最大档数
  static const int maxLevelsPerSide = 6;

  /// 倍数委托上限倍数
  static const int maxMultiplier = 5;

  /// 价格比较容差（浮点精度）
  static const double _priceTolerance = 0.0001;

  /// 计算所有网格档位
  ///
  /// 返回值：所有档位（先卖后买，按 index 顺序）。
  static List<GridLevel> calculate(GridOrderConfig config) {
    final levels = <GridLevel>[];

    // 1. 上涨档位（卖）：从 basePrice 向上
    levels.addAll(_calculateUpLevels(config));

    // 2. 下跌档位（买）：从 basePrice 向下
    levels.addAll(_calculateDownLevels(config));

    return levels;
  }

  /// 计算上涨档位（卖）
  static List<GridLevel> _calculateUpLevels(GridOrderConfig config) {
    final levels = <GridLevel>[];
    double sellPrice = config.basePrice;
    int multiplier = 1;

    for (int i = 0; i < maxLevelsPerSide; i++) {
      // 推进到下一档
      sellPrice = _nextPriceUp(
        sellPrice,
        config.upliftType,
        config.upliftValue,
      );

      // 超过上限停止
      if (sellPrice > config.upperPrice + _priceTolerance) {
        break;
      }

      // 计算委托股数
      final qty = _calculateQuantity(
        config.baseQuantity,
        config.multiplierEnabled,
        multiplier,
      );

      // 判断是否边界
      final isBoundary =
          (sellPrice - config.upperPrice).abs() < _priceTolerance;

      levels.add(GridLevel(
        index: levels.length,
        side: GridSide.sell,
        price: _roundPrice(sellPrice),
        quantity: qty,
        state: GridLevelState.pending,
        isBoundary: isBoundary,
      ));

      multiplier++;
    }

    return levels;
  }

  /// 计算下跌档位（买）
  static List<GridLevel> _calculateDownLevels(GridOrderConfig config) {
    final levels = <GridLevel>[];
    double buyPrice = config.basePrice;
    int multiplier = 1;

    for (int i = 0; i < maxLevelsPerSide; i++) {
      // 推进到下一档
      buyPrice = _nextPriceDown(
        buyPrice,
        config.downliftType,
        config.downliftValue,
      );

      // 低于下限停止
      if (buyPrice < config.lowerPrice - _priceTolerance) {
        break;
      }

      // 计算委托股数
      final qty = _calculateQuantity(
        config.baseQuantity,
        config.multiplierEnabled,
        multiplier,
      );

      // 判断是否边界
      final isBoundary =
          (buyPrice - config.lowerPrice).abs() < _priceTolerance;

      levels.add(GridLevel(
        index: levels.length,
        side: GridSide.buy,
        price: _roundPrice(buyPrice),
        quantity: qty,
        state: GridLevelState.pending,
        isBoundary: isBoundary,
      ));

      multiplier++;
    }

    return levels;
  }

  /// 下一档上涨价格
  static double _nextPriceUp(
    double current,
    GridStepType type,
    double value,
  ) {
    return type == GridStepType.ratio
        ? current * (1 + value)
        : current + value;
  }

  /// 下一档下跌价格
  static double _nextPriceDown(
    double current,
    GridStepType type,
    double value,
  ) {
    return type == GridStepType.ratio
        ? current * (1 - value)
        : current - value;
  }

  /// 计算委托股数（倍数递增 or 等量）
  static int _calculateQuantity(
    int baseQuantity,
    bool multiplierEnabled,
    int multiplier,
  ) {
    if (!multiplierEnabled) {
      return baseQuantity;
    }
    final m = multiplier.clamp(1, maxMultiplier);
    return baseQuantity * m;
  }

  /// 价格四舍五入到 4 位小数（避免浮点精度累积）
  static double _roundPrice(double price) {
    return (price * 10000).round() / 10000;
  }
}
