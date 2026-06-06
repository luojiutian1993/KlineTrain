// 网格档位计算器测试
//
// TDD-RED → GREEN: 验证档位计算的正确性
// 关键场景：
// 1. 上涨/下跌各档价格正确
// 2. 边界停止（超过 upper/lower 停止）
// 3. 硬上限（上涨/下跌各最多 6 档）
// 4. stepType 切换（ratio vs price）
// 5. multiplier 开启时股数递增 1×/2×/3×（上限 5×）

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/services/grid_order_calculator.dart';

GridOrderConfig _makeConfig({
  double basePrice = 19.91,
  double upperPrice = 22.00,
  double lowerPrice = 18.00,
  GridStepType upliftType = GridStepType.ratio,
  double upliftValue = 0.05,
  GridStepType downliftType = GridStepType.ratio,
  double downliftValue = 0.05,
  int baseQuantity = 100,
  bool multiplierEnabled = false,
}) {
  return GridOrderConfig(
    sessionId: 1,
    userId: 1,
    symbol: 'TEST',
    marketCode: 'SH',
    basePrice: basePrice,
    upperPrice: upperPrice,
    lowerPrice: lowerPrice,
    upliftType: upliftType,
    upliftValue: upliftValue,
    downliftType: downliftType,
    downliftValue: downliftValue,
    pullbackEnabled: false,
    pullbackValue: 0.01,
    bounceEnabled: false,
    bounceValue: 0.01,
    baseQuantity: baseQuantity,
    multiplierEnabled: multiplierEnabled,
  );
}

void main() {
  group('GridOrderCalculator - 上涨档位 (ratio)', () {
    test('basePrice=19.91, uplift=5% ratio, 第1档 price=20.9055', () {
      final levels = GridOrderCalculator.calculate(_makeConfig());
      // 上涨档：第1档 = 19.91 * 1.05 = 20.9055
      final firstSell = levels.firstWhere((l) => l.side == GridSide.sell);
      expect(firstSell.price, closeTo(20.9055, 0.0001));
    });

    test('第2档价格 = 第1档 * 1.05', () {
      final levels = GridOrderCalculator.calculate(_makeConfig());
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      expect(sells[1].price, closeTo(sells[0].price * 1.05, 0.0001));
    });

    test('上涨档 sellPrice > upperPrice 时停止', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(upperPrice: 21.00), // 上限 21
      );
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      // 19.91 * 1.05 = 20.9055 ≤ 21 ✓
      // 20.9055 * 1.05 = 21.9508 > 21 ✗
      expect(sells.length, 1);
    });
  });

  group('GridOrderCalculator - 上涨档位 (price)', () {
    test('basePrice=19.91, uplift=0.5元 price, 第1档 price=20.41', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(
          upliftType: GridStepType.price,
          upliftValue: 0.5,
        ),
      );
      final firstSell = levels.firstWhere((l) => l.side == GridSide.sell);
      expect(firstSell.price, closeTo(20.41, 0.0001));
    });

    test('price 类型第2档 = 第1档 + upliftValue', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(
          upliftType: GridStepType.price,
          upliftValue: 0.5,
        ),
      );
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      expect(sells[1].price, closeTo(sells[0].price + 0.5, 0.0001));
    });
  });

  group('GridOrderCalculator - 下跌档位 (ratio)', () {
    test('basePrice=19.91, downlift=5% ratio, 第1档 price=18.9145', () {
      final levels = GridOrderCalculator.calculate(_makeConfig());
      final firstBuy = levels.firstWhere((l) => l.side == GridSide.buy);
      expect(firstBuy.price, closeTo(18.9145, 0.0001));
    });

    test('下跌档 buyPrice < lowerPrice 时停止', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(lowerPrice: 19.00), // 下限 19
      );
      final buys = levels.where((l) => l.side == GridSide.buy).toList();
      // 19.91 * 0.95 = 18.9145 < 19 ✗ → 0 档
      expect(buys.length, 0);
    });
  });

  group('GridOrderCalculator - 硬上限', () {
    test('上涨档最多 6 档', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(upperPrice: 100.00), // 大区间保证 6+ 档
      );
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      expect(sells.length, lessThanOrEqualTo(6));
    });

    test('下跌档最多 6 档', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(lowerPrice: 1.00),
      );
      final buys = levels.where((l) => l.side == GridSide.buy).toList();
      expect(buys.length, lessThanOrEqualTo(6));
    });
  });

  group('GridOrderCalculator - 倍数委托', () {
    test('multiplierEnabled=false：所有档 quantity = baseQuantity', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(multiplierEnabled: false, baseQuantity: 100),
      );
      expect(levels.every((l) => l.quantity == 100), isTrue);
    });

    test('multiplierEnabled=true：股数 1×, 2×, 3×... 递增（上限 5×）', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(
          multiplierEnabled: true,
          baseQuantity: 100,
          upperPrice: 100.00,
          lowerPrice: 1.00,
        ),
      );
      // 取前 3 个同方向档验证
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      if (sells.length >= 3) {
        expect(sells[0].quantity, 100);
        expect(sells[1].quantity, 200);
        expect(sells[2].quantity, 300);
      }
    });

    test('multiplierEnabled=true：上限 5×，第 6 档应为 5×', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(
          multiplierEnabled: true,
          baseQuantity: 100,
          upperPrice: 100.00,
        ),
      );
      final sells = levels.where((l) => l.side == GridSide.sell).toList();
      // 如果 6 档都生成：100, 200, 300, 400, 500, 500（上限截断）
      if (sells.length == 6) {
        expect(sells[5].quantity, 500);
      }
    });
  });

  group('GridOrderCalculator - isBoundary 标记', () {
    test('price == upperPrice 的档 isBoundary=true', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(upperPrice: 20.9055), // 精确等于第1档
      );
      final firstSell = levels.firstWhere((l) => l.side == GridSide.sell);
      expect(firstSell.isBoundary, isTrue);
    });

    test('price == lowerPrice 的档 isBoundary=true', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(lowerPrice: 18.9145), // 精确等于第1档
      );
      final firstBuy = levels.firstWhere((l) => l.side == GridSide.buy);
      expect(firstBuy.isBoundary, isTrue);
    });

    test('内部档 isBoundary=false', () {
      final levels = GridOrderCalculator.calculate(
        _makeConfig(upperPrice: 100.00),
      );
      final inner = levels.firstWhere(
        (l) => l.price != 100.00 && l.price != 19.91 && l.side == GridSide.sell,
      );
      expect(inner.isBoundary, isFalse);
    });
  });
}
