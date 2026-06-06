import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/tables.dart';

part 'trade_dao.g.dart';

/// 交易相关数据访问对象
@DriftAccessor(tables: [Trades, Positions, ConditionalOrders])
class TradeDao extends DatabaseAccessor<AppDatabase> with _$TradeDaoMixin {
  TradeDao(super.db);

  /// 获取用户交易历史
  Future<List<Trade>> getUserTrades(int userId, {int limit = 100}) {
    return (select(trades)
          ..where((t) => t.userId.equals(userId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .get();
  }

  /// 获取用户盈利交易
  Future<List<Trade>> getWinningTrades(int userId, {int limit = 50}) {
    return (select(trades)
          ..where((t) => t.userId.equals(userId))
          ..where((t) => t.profit.isBiggerThanValue(0))
          ..orderBy([(t) => OrderingTerm.desc(t.profit)])
          ..limit(limit))
        .get();
  }

  /// 获取用户持仓历史
  Future<List<Position>> getUserPositions(int userId, {int limit = 50}) {
    return (select(positions)
          ..where((t) => t.userId.equals(userId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .get();
  }

  /// 获取未平仓持仓
  Future<List<Position>> getOpenPositions(int userId) {
    return (select(positions)
          ..where((t) => t.userId.equals(userId))
          ..where((t) => t.status.equals('open')))
        .get();
  }

  /// 获取用户条件单
  Future<List<ConditionalOrder>> getUserOrders(
    int userId, {
    String? status,
    int limit = 50,
  }) {
    final query = select(conditionalOrders)
      ..where((t) => t.userId.equals(userId))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
      ..limit(limit);

    if (status != null) {
      query.where((t) => t.status.equals(status));
    }

    return query.get();
  }

  /// 取消条件单
  Future<int> cancelOrder(int orderId) {
    return (update(conditionalOrders)..where((t) => t.id.equals(orderId)))
        .write(ConditionalOrdersCompanion(
      status: const Value('cancelled'),
      updatedAt: Value(DateTime.now()),
    ));
  }

  /// 批量取消条件单
  Future<int> cancelAllSessionOrders(int sessionId) {
    return (update(conditionalOrders)..where((t) => t.sessionId.equals(sessionId)))
        .write(ConditionalOrdersCompanion(
      status: const Value('cancelled'),
      updatedAt: Value(DateTime.now()),
    ));
  }

  /// 按 session 和类型查询条件单
  ///
  /// [REQ-054] 用于"我的条件单"列表、训练报告统计、复盘页叠加层。
  /// 按 createdAt 倒序排列。
  Future<List<ConditionalOrder>> getSessionOrdersByType(
    int sessionId,
    String type,
  ) {
    return (select(conditionalOrders)
          ..where((t) => t.sessionId.equals(sessionId))
          ..where((t) => t.type.equals(type))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  /// 更新条件单（通用）
  ///
  /// [REQ-054] 用于监控引擎持久化条件单状态（gridFilled、parameters、status 等）。
  /// 返回受影响的行数（通常为 1，0 表示 id 不存在）。
  Future<int> updateConditionalOrder(
    int orderId,
    ConditionalOrdersCompanion companion,
  ) {
    return (update(conditionalOrders)..where((t) => t.id.equals(orderId)))
        .write(companion);
  }

  /// 批量将该 session 的所有 active 条件单标记为 expired
  ///
  /// [REQ-054] 用于训练清算和换股时的条件单清理。
  /// 同事务调用方负责。
  Future<int> expireSessionActiveOrders(int sessionId) {
    return (update(conditionalOrders)
          ..where((t) => t.sessionId.equals(sessionId))
          ..where((t) => t.status.equals('active')))
        .write(ConditionalOrdersCompanion(
      status: const Value('expired'),
      updatedAt: Value(DateTime.now()),
    ));
  }

  /// 统计用户总交易次数
  Future<int> countUserTrades(int userId) async {
    final countQuery = trades.id.count();
    final query = selectOnly(trades)
      ..addColumns([countQuery])
      ..where(trades.userId.equals(userId));
    final result = await query.getSingle();
    return result.read(countQuery) ?? 0;
  }
}
