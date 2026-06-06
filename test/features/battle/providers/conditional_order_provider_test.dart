// 条件单 Notifier 测试
//
// TDD-RED → GREEN: 验证 ConditionalOrderNotifier 的状态管理
// 关键行为：
// 1. 初始状态空列表
// 2. createGridOrder 写入 DB + 更新 state
// 3. cancelOrder 改 DB 状态 + 移动到 expired
// 4. refresh 从 DB 重新加载全部分类
// 5. levelsByOrderId 提供给 K线图叠加层使用

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/providers/conditional_order_provider.dart';
import 'package:kline_trainer/features/battle/services/grid_json_codec.dart';

Future<AppDatabase> _setupDb() async {
  // 强制使用 NativeDatabase.memory 的测试数据库
  return AppDatabase.forTesting(NativeDatabase.memory());
}

Future<int> _ensureDefaultUser(AppDatabase db) async {
  // 创建默认用户
  final userId = await db.userDao.createUser(
    UsersCompanion.insert(
      phone: '13800138000',
      status: const Value('active'),
    ),
  );
  return userId;
}

Future<int> _ensureSession(AppDatabase db, int userId) async {
  await db.trainingDao.createSession(
    TrainingSessionsCompanion.insert(
      userId: userId,
      symbol: 'TEST',
      marketCode: 'SH',
      period: 'day',
      startDate: DateTime(2020, 1, 1),
      endDate: DateTime(2020, 12, 31),
      status: 'active',
    ),
  );
  final sessions = await db.trainingDao.getUserSessions(userId);
  return sessions.last.id;
}

void main() {
  late AppDatabase db;
  late int userId;
  late int sessionId;
  late int otherSessionId;

  setUp(() async {
    db = await _setupDb();
    userId = await _ensureDefaultUser(db);
    sessionId = await _ensureSession(db, userId);
    otherSessionId = await _ensureSession(db, userId);
  });

  tearDown(() async {
    await db.close();
  });

  group('ConditionalOrderNotifier', () {
    test('初始状态：空列表', () {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      expect(notifier.state.activeOrders, isEmpty);
      expect(notifier.state.triggeredOrders, isEmpty);
      expect(notifier.state.failedOrders, isEmpty);
      expect(notifier.state.expiredOrders, isEmpty);
    });

    test('createGridOrder：写入 DB + state.activeOrders + 1', () async {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      final config = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'TEST',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );

      await notifier.createGridOrder(config);

      expect(notifier.state.activeOrders.length, 1);
      expect(notifier.state.activeOrders.first.symbol, 'TEST');
    });

    test('createGridOrder：写入 parameters JSON 包含档位', () async {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      final config = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'TEST',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );

      await notifier.createGridOrder(config);

      final order = notifier.state.activeOrders.first;
      // 解析 parameters
      expect(order.parameters, isNotNull,
          reason: 'parameters 应已被写入');
      final levels = GridJsonCodec.decodeLevels(order.parameters!);
      expect(levels.isNotEmpty, isTrue,
          reason: 'parameters 中应包含计算的档位');
      expect(levels.first.price, closeTo(20.9055, 0.0001));
    });

    test('cancelOrder：DB status=cancelled + state 列表更新', () async {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      final config = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'TEST',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );

      await notifier.createGridOrder(config);
      final orderId = notifier.state.activeOrders.first.id;

      await notifier.cancelOrder(orderId);

      expect(notifier.state.activeOrders, isEmpty);
      expect(notifier.state.expiredOrders.length, 1);
      expect(notifier.state.expiredOrders.first.id, orderId);
    });

    test('refresh：从 DB 重新加载全部分类', () async {
      // 通过 Notifier 创建 1 个 active 并取消
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      final config = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'TEST',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );
      await notifier.createGridOrder(config);
      // 取消该 active → 进入 expired
      await notifier.cancelOrder(notifier.state.activeOrders.first.id);

      // 创建另一个 active
      await notifier.createGridOrder(config);

      // 重新创建 notifier 触发 refresh
      final notifier2 = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );
      await notifier2.refresh();

      expect(notifier2.state.activeOrders.length, 1);
      expect(notifier2.state.expiredOrders.length, 1);
    });

    test('levelsByOrderId：返回 Map<int, List<GridLevel>>', () async {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      final config = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'TEST',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );

      await notifier.createGridOrder(config);

      final map = notifier.state.levelsByOrderId;
      expect(map.length, 1);
      final orderId = notifier.state.activeOrders.first.id;
      expect(map.containsKey(orderId), isTrue);
      expect(map[orderId], isA<List<GridLevel>>());
    });

    test('按 sessionId 隔离：otherSession 的条件单不出现在此 session', () async {
      final notifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: sessionId,
      );

      // 在 otherSession 创建 1 个
      final otherNotifier = ConditionalOrderNotifier(
        tradeDao: db.tradeDao,
        userId: userId,
        sessionId: otherSessionId,
      );
      final config = GridOrderConfig(
        sessionId: otherSessionId,
        userId: userId,
        symbol: 'OTHER',
        marketCode: 'SH',
        basePrice: 10.0,
        upperPrice: 12.0,
        lowerPrice: 8.0,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );
      await otherNotifier.createGridOrder(config);

      // 当前 session 创建 1 个
      final configA = GridOrderConfig(
        sessionId: sessionId,
        userId: userId,
        symbol: 'A',
        marketCode: 'SH',
        basePrice: 19.91,
        upperPrice: 22.00,
        lowerPrice: 18.00,
        upliftType: GridStepType.ratio,
        upliftValue: 0.05,
        downliftType: GridStepType.ratio,
        downliftValue: 0.05,
        pullbackEnabled: false,
        pullbackValue: 0.01,
        bounceEnabled: false,
        bounceValue: 0.01,
        baseQuantity: 100,
        multiplierEnabled: false,
      );
      await notifier.createGridOrder(configA);

      await notifier.refresh();

      expect(notifier.state.activeOrders.length, 1);
      expect(notifier.state.activeOrders.first.symbol, 'A');
    });
  });
}
