import 'package:kline_trainer/core/enums/stock_filter_condition.dart';

/// 实战页面进入场景枚举
/// 标识当前实战页面是从哪个入口进入的,决定"换股"按钮的逻辑分支
enum BattleEntryScenario {
  /// 场景1:应用启动直接进入实战页面
  directEntry,

  /// 场景2:从首页带选股条件筛选后进入实战页面
  filteredEntry,

  /// 场景3:从复盘页面点击"换股"进入实战页面,开启新训练
  newTrainingFromReplay,
}

/// 场景2使用的选股条件封装
/// 包含选股条件类型、时间范围、市场代码,用于"换股"时严格按原条件重新筛选
class BattleStockFilterCriteria {
  /// 选股条件类型(如上升趋势、涨停、随机等)
  final StockFilterCondition condition;

  /// 时间范围(可选,筛选时取数范围)
  final StockTimeRange? timeRange;

  /// 市场代码列表(可选,如 ['XSHG', 'XSHE'])
  final List<String>? subMarkets;

  const BattleStockFilterCriteria({
    required this.condition,
    this.timeRange,
    this.subMarkets,
  });

  BattleStockFilterCriteria copyWith({
    StockFilterCondition? condition,
    StockTimeRange? timeRange,
    List<String>? subMarkets,
  }) {
    return BattleStockFilterCriteria(
      condition: condition ?? this.condition,
      timeRange: timeRange ?? this.timeRange,
      subMarkets: subMarkets ?? this.subMarkets,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BattleStockFilterCriteria) return false;
    if (condition != other.condition) return false;
    if (timeRange != other.timeRange) return false;
    if (subMarkets == null && other.subMarkets == null) return true;
    if (subMarkets == null || other.subMarkets == null) return false;
    if (subMarkets!.length != other.subMarkets!.length) return false;
    for (var i = 0; i < subMarkets!.length; i++) {
      if (subMarkets![i] != other.subMarkets![i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(condition, timeRange,
      subMarkets == null ? null : Object.hashAll(subMarkets!));
}
