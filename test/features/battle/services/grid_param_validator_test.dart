// 网格参数校验器测试
//
// TDD-RED → GREEN: 验证参数校验逻辑
// 校验规则：
// 1. 最低价 < 最高价
// 2. 基准价在价格区间内
// 3. 委托股数为 100 的正整数倍
// 4. 比例/价格范围（ratio 0.0001~0.5，price 0.01~100）
// 5. 回落/反弹阈值范围（0~0.05）

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/services/grid_param_validator.dart';

GridOrderConfig _validConfig({
  double lowerPrice = 18.0,
  double upperPrice = 22.0,
  double basePrice = 19.91,
  GridStepType upliftType = GridStepType.ratio,
  double upliftValue = 0.05,
  GridStepType downliftType = GridStepType.ratio,
  double downliftValue = 0.05,
  int baseQuantity = 100,
  bool pullbackEnabled = false,
  double pullbackValue = 0.01,
  bool bounceEnabled = false,
  double bounceValue = 0.01,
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
    pullbackEnabled: pullbackEnabled,
    pullbackValue: pullbackValue,
    bounceEnabled: bounceEnabled,
    bounceValue: bounceValue,
    baseQuantity: baseQuantity,
    multiplierEnabled: false,
  );
}

void main() {
  group('GridParamValidator - 价格区间', () {
    test('lowerPrice=10, upperPrice=20 → valid', () {
      final result = GridParamValidator.validate(
        _validConfig(lowerPrice: 10, upperPrice: 20, basePrice: 15),
      );
      expect(result.isValid, isTrue);
    });

    test('lowerPrice=20, upperPrice=10 → range 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(lowerPrice: 20, upperPrice: 10, basePrice: 15),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['range'], isNotNull);
    });

    test('basePrice=15, range=[10,20] → valid', () {
      final result = GridParamValidator.validate(
        _validConfig(lowerPrice: 10, upperPrice: 20, basePrice: 15),
      );
      expect(result.errors.containsKey('base'), isFalse);
    });

    test('basePrice=5, range=[10,20] → base 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(lowerPrice: 10, upperPrice: 20, basePrice: 5),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['base'], isNotNull);
    });

    test('basePrice=25, range=[10,20] → base 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(lowerPrice: 10, upperPrice: 20, basePrice: 25),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['base'], isNotNull);
    });
  });

  group('GridParamValidator - 委托股数', () {
    test('quantity=100 → valid', () {
      final result = GridParamValidator.validate(
        _validConfig(baseQuantity: 100),
      );
      expect(result.errors.containsKey('quantity'), isFalse);
    });

    test('quantity=200 → valid', () {
      final result = GridParamValidator.validate(
        _validConfig(baseQuantity: 200),
      );
      expect(result.errors.containsKey('quantity'), isFalse);
    });

    test('quantity=50 → quantity 错误（不是 100 的倍数）', () {
      final result = GridParamValidator.validate(
        _validConfig(baseQuantity: 50),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['quantity'], isNotNull);
    });

    test('quantity=0 → quantity 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(baseQuantity: 0),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['quantity'], isNotNull);
    });

    test('quantity=-100 → quantity 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(baseQuantity: -100),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['quantity'], isNotNull);
    });
  });

  group('GridParamValidator - 比例范围 (ratio)', () {
    test('upliftValue=0.0001 (ratio) → valid（边界）', () {
      final result = GridParamValidator.validate(
        _validConfig(upliftValue: 0.0001),
      );
      expect(result.errors.containsKey('uplift'), isFalse);
    });

    test('upliftValue=0.5 (ratio) → valid（边界）', () {
      final result = GridParamValidator.validate(
        _validConfig(upliftValue: 0.5),
      );
      expect(result.errors.containsKey('uplift'), isFalse);
    });

    test('upliftValue=0.5001 (ratio) → uplift 错误（超出上限）', () {
      final result = GridParamValidator.validate(
        _validConfig(upliftValue: 0.5001),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['uplift'], isNotNull);
    });

    test('upliftValue=0.0 (ratio) → uplift 错误（小于下限）', () {
      final result = GridParamValidator.validate(
        _validConfig(upliftValue: 0.0),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['uplift'], isNotNull);
    });
  });

  group('GridParamValidator - 价格范围 (price)', () {
    test('upliftValue=0.01 (price) → valid（边界）', () {
      final result = GridParamValidator.validate(
        _validConfig(
          upliftType: GridStepType.price,
          upliftValue: 0.01,
        ),
      );
      expect(result.errors.containsKey('uplift'), isFalse);
    });

    test('upliftValue=100 (price) → valid（边界）', () {
      final result = GridParamValidator.validate(
        _validConfig(
          upliftType: GridStepType.price,
          upliftValue: 100,
        ),
      );
      expect(result.errors.containsKey('uplift'), isFalse);
    });

    test('upliftValue=100.01 (price) → uplift 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(
          upliftType: GridStepType.price,
          upliftValue: 100.01,
        ),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['uplift'], isNotNull);
    });
  });

  group('GridParamValidator - 回落/反弹阈值', () {
    test('pullbackValue=0.05, enabled=true → valid（边界）', () {
      final result = GridParamValidator.validate(
        _validConfig(pullbackEnabled: true, pullbackValue: 0.05),
      );
      expect(result.errors.containsKey('pullback'), isFalse);
    });

    test('pullbackValue=0.06, enabled=true → pullback 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(pullbackEnabled: true, pullbackValue: 0.06),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['pullback'], isNotNull);
    });

    test('pullbackValue=0, enabled=false → 不校验', () {
      // 当未启用时，pullbackValue 不会被校验
      final result = GridParamValidator.validate(
        _validConfig(pullbackEnabled: false, pullbackValue: 0),
      );
      expect(result.errors.containsKey('pullback'), isFalse);
    });

    test('bounceValue=0.06, enabled=true → bounce 错误', () {
      final result = GridParamValidator.validate(
        _validConfig(bounceEnabled: true, bounceValue: 0.06),
      );
      expect(result.isValid, isFalse);
      expect(result.errors['bounce'], isNotNull);
    });
  });

  group('GridParamValidator - 综合', () {
    test('所有参数有效 → isValid=true', () {
      final result = GridParamValidator.validate(_validConfig());
      expect(result.isValid, isTrue);
      expect(result.errors, isEmpty);
    });

    test('多个错误同时存在 → 全部记录', () {
      final result = GridParamValidator.validate(
        _validConfig(
          lowerPrice: 20,
          upperPrice: 10,
          baseQuantity: 50,
        ),
      );
      expect(result.errors.keys, containsAll(['range', 'quantity']));
    });
  });
}
