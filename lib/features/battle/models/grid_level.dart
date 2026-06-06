// 网格档位模型
//
// 描述网格交易中的单个档位：价格、方向、数量、状态。
// 由 GridOrderCalculator 计算生成，由 ConditionOrderChecker 更新状态。

/// 档位方向
enum GridSide {
  /// 买入档（价格触达时买入）
  buy,

  /// 卖出档（价格触达时卖出）
  sell,
}

/// 档位状态
enum GridLevelState {
  /// 待触发（监控中）
  pending,

  /// 已触发成功（已成交）
  triggered,

  /// 失败（资源不足 / 已成交后不再检查）
  failed,
}

/// 失败原因常量
class GridFailureReason {
  /// 卖出时持仓不足
  static const String emptyPosition = 'empty_position';

  /// 买入时资金不足
  static const String insufficientFunds = 'insufficient_funds';

  /// 取消的条件单中的档位
  static const String cancelled = 'cancelled';
}

/// 单个网格档位（不可变）
class GridLevel {
  /// 档位索引（在同方向档位中的序号）
  final int index;

  /// 方向（buy/sell）
  final GridSide side;

  /// 档位价格
  final double price;

  /// 委托股数
  final int quantity;

  /// 档位状态
  final GridLevelState state;

  /// 是否为边界档（price 等于 upperPrice 或 lowerPrice）
  final bool isBoundary;

  /// 失败原因（仅 failed 状态有值）
  final String? failureReason;

  /// 失败发生时的 dayIndex
  final int? failedAtDayIndex;

  const GridLevel({
    required this.index,
    required this.side,
    required this.price,
    required this.quantity,
    required this.state,
    required this.isBoundary,
    this.failureReason,
    this.failedAtDayIndex,
  });

  /// 创建新对象（不可变模式）
  GridLevel copyWith({
    int? index,
    GridSide? side,
    double? price,
    int? quantity,
    GridLevelState? state,
    bool? isBoundary,
    String? failureReason,
    int? failedAtDayIndex,
  }) {
    return GridLevel(
      index: index ?? this.index,
      side: side ?? this.side,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      state: state ?? this.state,
      isBoundary: isBoundary ?? this.isBoundary,
      failureReason: failureReason ?? this.failureReason,
      failedAtDayIndex: failedAtDayIndex ?? this.failedAtDayIndex,
    );
  }

  /// 标记为已触发（不修改原对象）
  GridLevel markTriggered() {
    return copyWith(
      state: GridLevelState.triggered,
      failureReason: null,
      failedAtDayIndex: null,
    );
  }

  /// 标记为失败（不修改原对象）
  GridLevel markFailed({
    required String reason,
    required int atDayIndex,
  }) {
    return copyWith(
      state: GridLevelState.failed,
      failureReason: reason,
      failedAtDayIndex: atDayIndex,
    );
  }

  @override
  String toString() {
    return 'GridLevel{index: $index, side: $side, price: $price, '
        'qty: $quantity, state: $state, boundary: $isBoundary}';
  }
}
