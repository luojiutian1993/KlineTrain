// 网格参数校验器
//
// 在用户提交条件单前自动检查参数合法性。
// 失败时返回 errors Map（field → message）而非抛异常，保证 UI 友好。

import 'package:kline_trainer/features/battle/models/grid_order_config.dart';

/// 校验结果
class GridValidationResult {
  /// 是否通过
  final bool isValid;

  /// 错误信息（field → message），仅当 isValid=false 时有值
  final Map<String, String> errors;

  const GridValidationResult({
    required this.isValid,
    this.errors = const {},
  });

  /// 工厂：成功
  const GridValidationResult.success()
      : isValid = true,
        errors = const {};

  /// 工厂：失败
  factory GridValidationResult.failure(Map<String, String> errors) {
    return GridValidationResult(
      isValid: false,
      errors: Map.unmodifiable(errors),
    );
  }
}

class GridParamValidator {
  /// 委托股数最小单位（A 股 100 股一手）
  static const int quantityUnit = 100;

  /// 比例步长最小值
  static const double minRatioStep = 0.0001;

  /// 比例步长最大值
  static const double maxRatioStep = 0.5;

  /// 价格步长最小值
  static const double minPriceStep = 0.01;

  /// 价格步长最大值
  static const double maxPriceStep = 100.0;

  /// 回落/反弹阈值最小值
  static const double minPullback = 0.0;

  /// 回落/反弹阈值最大值
  static const double maxPullback = 0.05;

  /// 校验入口
  static GridValidationResult validate(GridOrderConfig config) {
    final errors = <String, String>{};

    _validateRange(config, errors);
    _validateBasePrice(config, errors);
    _validateQuantity(config, errors);
    _validateUplift(config, errors);
    _validateDownlift(config, errors);
    _validatePullback(config, errors);
    _validateBounce(config, errors);

    if (errors.isEmpty) {
      return const GridValidationResult.success();
    }
    return GridValidationResult.failure(errors);
  }

  /// 价格区间：lowerPrice < upperPrice
  static void _validateRange(GridOrderConfig c, Map<String, String> e) {
    if (c.lowerPrice >= c.upperPrice) {
      e['range'] = '最低价必须小于最高价';
    }
  }

  /// 基准价必须在价格区间内
  static void _validateBasePrice(GridOrderConfig c, Map<String, String> e) {
    if (c.basePrice < c.lowerPrice || c.basePrice > c.upperPrice) {
      e['base'] = '基准价必须在价格区间内';
    }
  }

  /// 委托股数：100 的正整数倍
  static void _validateQuantity(GridOrderConfig c, Map<String, String> e) {
    if (c.baseQuantity <= 0 || c.baseQuantity % quantityUnit != 0) {
      e['quantity'] = '委托股数必须为 100 的正整数倍';
    }
  }

  /// 上涨步长
  static void _validateUplift(GridOrderConfig c, Map<String, String> e) {
    if (c.upliftType == GridStepType.ratio) {
      if (c.upliftValue < minRatioStep || c.upliftValue > maxRatioStep) {
        e['uplift'] = '上涨比例需在 0.01%~50%';
      }
    } else {
      if (c.upliftValue < minPriceStep || c.upliftValue > maxPriceStep) {
        e['uplift'] = '上涨价格需在 0.01~100 元';
      }
    }
  }

  /// 下跌步长
  static void _validateDownlift(GridOrderConfig c, Map<String, String> e) {
    if (c.downliftType == GridStepType.ratio) {
      if (c.downliftValue < minRatioStep || c.downliftValue > maxRatioStep) {
        e['downlift'] = '下跌比例需在 0.01%~50%';
      }
    } else {
      if (c.downliftValue < minPriceStep || c.downliftValue > maxPriceStep) {
        e['downlift'] = '下跌价格需在 0.01~100 元';
      }
    }
  }

  /// 回落卖出阈值
  static void _validatePullback(GridOrderConfig c, Map<String, String> e) {
    if (c.pullbackEnabled) {
      if (c.pullbackValue < minPullback || c.pullbackValue > maxPullback) {
        e['pullback'] = '回落阈值需在 0%~5%';
      }
    }
  }

  /// 反弹买入阈值
  static void _validateBounce(GridOrderConfig c, Map<String, String> e) {
    if (c.bounceEnabled) {
      if (c.bounceValue < minPullback || c.bounceValue > maxPullback) {
        e['bounce'] = '反弹阈值需在 0%~5%';
      }
    }
  }
}
