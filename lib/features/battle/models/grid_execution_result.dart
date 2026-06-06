// 网格监控执行结果
//
// [REQ-054] ConditionOrderChecker.checkAll() 的返回值
// 用于：
// 1. 上层 UI 显示 Toast 汇总
// 2. 资产区域状态联动（余额/持仓/成本价）
// 3. 训练报告统计
// 4. 单元测试断言

import 'package:kline_trainer/data/models/trade_point_model.dart';
import 'package:kline_trainer/features/battle/models/position_lot.dart';

/// 网格成交方向（与 GridSide 一致但简化命名，避免导入循环）
enum GridTradeSide {
  buy,
  sell,
}

/// 单笔成交记录（与 TradePoint 配合使用）
class TradeExecution {
  /// 关联的条件单 ID
  final int orderId;

  /// 档位索引（在 levels 列表中的位置）
  final int levelIndex;

  /// 买卖方向
  final GridTradeSide side;

  /// 成交价格
  final double price;

  /// 成交数量
  final int quantity;

  /// 触发时的 K线 dayIndex
  final int atDayIndex;

  /// 产生的 TradePoint
  final TradePoint? tradePoint;

  /// ────── 资产变更（来自 BattleTradingService.buy/sell 返回值）──────
  /// 新账户余额
  final double newBalance;

  /// 新持仓数量
  final double newPositionQuantity;

  /// 新持仓成本
  final double newPositionCost;

  /// 新持仓批次列表
  final List<PositionLot> newPositionLots;

  /// 卖出利润（仅卖出时有值）
  final double profit;

  const TradeExecution({
    required this.orderId,
    required this.levelIndex,
    required this.side,
    required this.price,
    required this.quantity,
    required this.atDayIndex,
    this.tradePoint,
    required this.newBalance,
    required this.newPositionQuantity,
    required this.newPositionCost,
    required this.newPositionLots,
    this.profit = 0.0,
  });
}

/// 监控引擎执行汇总
class GridExecutionSummary {
  /// 成功触发数（买卖成交）
  final int successCount;

  /// 失败档位数（资源不足）
  final int failedCount;

  /// 触发的成交记录列表（按触发顺序排列）
  final List<TradeExecution> executions;

  const GridExecutionSummary({
    this.successCount = 0,
    this.failedCount = 0,
    this.executions = const [],
  });

  static const empty = GridExecutionSummary();

  bool get hasAny => successCount > 0 || failedCount > 0;

  /// 买入总股数
  int get totalBuyQuantity => executions
      .where((e) => e.side == GridTradeSide.buy)
      .fold(0, (sum, e) => sum + e.quantity);

  /// 卖出总股数
  int get totalSellQuantity => executions
      .where((e) => e.side == GridTradeSide.sell)
      .fold(0, (sum, e) => sum + e.quantity);

  /// 卖出总利润
  double get totalProfit =>
      executions.fold(0.0, (sum, e) => sum + e.profit);

  /// 最终 TradePoint 列表（供 K线图渲染）
  List<TradePoint> get triggeredTradePoints =>
      executions.where((e) => e.tradePoint != null).map((e) => e.tradePoint!).toList();

  /// 合并两个执行结果
  GridExecutionSummary merge(GridExecutionSummary other) {
    return GridExecutionSummary(
      successCount: successCount + other.successCount,
      failedCount: failedCount + other.failedCount,
      executions: [...executions, ...other.executions],
    );
  }
}
