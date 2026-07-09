// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

import 'package:kline_trainer/features/main/main_tab_page.dart';
import 'package:kline_trainer/features/home/home_screen.dart';
import 'package:kline_trainer/features/home/trade_detail_screen.dart';
import 'package:kline_trainer/features/battle/battle_screen.dart';
import 'package:kline_trainer/features/mine/mine_screen.dart';
import 'package:kline_trainer/features/training/training_screen.dart';
import 'package:kline_trainer/features/user/login_screen.dart';
import 'package:kline_trainer/features/user/register_screen.dart';
import 'package:kline_trainer/features/mine/settings/settings_screen.dart';
import 'package:kline_trainer/features/mine/favorites/favorites_screen.dart';
import 'package:kline_trainer/features/mine/training_history/training_history_screen.dart';
import 'package:kline_trainer/features/mine/training_history/training_detail_screen.dart';
import 'package:kline_trainer/features/mine/notifications/notifications_screen.dart';
import 'package:kline_trainer/features/mine/feedback/feedback_screen.dart';
import 'package:kline_trainer/features/mine/help_center/help_center_screen.dart';
import 'package:kline_trainer/features/mine/learning_progress/learning_progress_screen.dart';
import 'package:kline_trainer/features/records/records_screen.dart';
import 'package:kline_trainer/features/records/record_detail_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// 实战页面入口模式
enum BattleEntryMode {
  /// 场景1:应用启动直接进入
  directEntry,

  /// 场景2:首页带选股条件进入
  filteredEntry,

  /// 场景3:复盘页"换股"开启新训练
  newTrainingFromReplay;

  /// 从字符串解析,非法值降级为 directEntry
  static BattleEntryMode fromString(String? value) {
    if (value == null) return BattleEntryMode.directEntry;
    for (final mode in BattleEntryMode.values) {
      if (mode.name == value) return mode;
    }
    return BattleEntryMode.directEntry;
  }
}

class BattleScreenParams {
  final String symbol;
  final String name;
  final String market;
  final DateTime? trainingStartDate;
  final bool isReplayMode;
  final int? sessionId;

  // 换股功能新增字段
  final BattleEntryMode entryMode;
  final String? condition;
  final DateTime? timeRangeStart;
  final DateTime? timeRangeEnd;
  final List<String>? subMarkets;

  const BattleScreenParams({
    required this.symbol,
    required this.name,
    required this.market,
    this.trainingStartDate,
    this.isReplayMode = false,
    this.sessionId,
    this.entryMode = BattleEntryMode.directEntry,
    this.condition,
    this.timeRangeStart,
    this.timeRangeEnd,
    this.subMarkets,
  });
}

class AppRoutes {
  static const home = '/';
  static const main = '/main';
  static const battle = '/battle';
  static const mine = '/mine';
  static const training = '/training';
  static const login = '/login';
  static const register = '/register';
  static const settings = '/mine/settings';
  static const favorites = '/mine/favorites';
  static const trainingHistory = '/mine/training-history';
  static const learningProgress = '/mine/learning-progress';
  static const notifications = '/mine/notifications';
  static const feedback = '/mine/feedback';
  static const helpCenter = '/mine/help-center';
  static const tradeDetail = '/trade-detail';
  static const records = '/records';

  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      // 使用全局 Provider 来检查登录状态
      // 注意：这里需要访问 ProviderScope 的 context
      // 在 GoRouter 的 redirect 中，我们通过 BuildContext 获取 Provider
      return null; // 暂不实现，让页面组件处理
    },
    routes: [
      GoRoute(
        path: home,
        name: 'home',
        builder: (context, state) => const MainTabPage(),
      ),
      GoRoute(
        path: main,
        name: 'main',
        builder: (context, state) {
          final tabIndex =
              int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0;
          final symbol = state.uri.queryParameters['symbol'] ?? '';
          final name = state.uri.queryParameters['name'] ?? '';
          final market = state.uri.queryParameters['market'] ?? '';
          final dateStr = state.uri.queryParameters['date'] ?? '';
          final DateTime? trainingStartDate =
              dateStr.isNotEmpty ? DateTime.tryParse(dateStr) : null;
          final mode = state.uri.queryParameters['mode'] ?? '';
          final sessionIdStr = state.uri.queryParameters['sessionId'] ?? '';
          final int? sessionId =
              sessionIdStr.isNotEmpty ? int.tryParse(sessionIdStr) : null;
          final bool isReplayMode = mode == 'replay';

          // 换股功能:解析入口模式与选股条件
          final entryMode = BattleEntryMode.fromString(
              state.uri.queryParameters['entryMode']);
          final condition = state.uri.queryParameters['condition'];
          final timeRangeStartStr =
              state.uri.queryParameters['timeRangeStart'] ?? '';
          final timeRangeEndStr =
              state.uri.queryParameters['timeRangeEnd'] ?? '';
          final DateTime? timeRangeStart = timeRangeStartStr.isNotEmpty
              ? DateTime.tryParse(timeRangeStartStr)
              : null;
          final DateTime? timeRangeEnd = timeRangeEndStr.isNotEmpty
              ? DateTime.tryParse(timeRangeEndStr)
              : null;
          final subMarketsStr = state.uri.queryParameters['subMarkets'];
          final List<String>? subMarkets =
              (subMarketsStr != null && subMarketsStr.isNotEmpty)
                  ? subMarketsStr.split(',').toList()
                  : null;

          logService.debug(
              '🟢 [路由 /main] tab=$tabIndex, mode=$mode, sessionId=$sessionId, symbol=$symbol, entryMode=${entryMode.name}');

          if (tabIndex == 1 && (symbol.isNotEmpty || isReplayMode)) {
            logService.debug('🟢 [路由 /main] 创建MainTabPage with battleParams');
            final battleParams = BattleScreenParams(
              symbol: symbol,
              name: name,
              market: market,
              trainingStartDate: trainingStartDate,
              isReplayMode: isReplayMode,
              sessionId: sessionId,
              // 换股功能
              entryMode: entryMode,
              condition: condition,
              timeRangeStart: timeRangeStart,
              timeRangeEnd: timeRangeEnd,
              subMarkets: subMarkets,
            );
            final timestamp = state.uri.queryParameters['_t'] ?? '';
            final stableKey =
                'main_${symbol}_${sessionId ?? 0}_${isReplayMode ? 'replay' : 'normal'}_$timestamp';
            return MainTabPage(
              key: ValueKey(stableKey),
              initialIndex: tabIndex,
              battleParams: battleParams,
            );
          }
          return const MainTabPage(initialIndex: 0);
        },
      ),
      GoRoute(
        path: '/trade-detail',
        name: 'trade-detail',
        builder: (context, state) {
          final symbol = state.uri.queryParameters['symbol'] ?? '';
          final symbolName = state.uri.queryParameters['name'] ?? '';
          final marketCode = state.uri.queryParameters['market'] ?? 'SZ';
          return TradeDetailScreen(
            symbol: symbol,
            symbolName: symbolName,
            marketCode: marketCode,
          );
        },
      ),
      GoRoute(
        path: battle,
        name: 'battle',
        builder: (context, state) {
          logService.debug('🟢🟢🟢 [2.路由解析] 开始解析battle路由');
          logService.debug('🟢🟢🟢 [2.路由解析] state.uri: ${state.uri}');
          logService.debug(
              '🟢🟢🟢 [2.路由解析] state.uri.queryParameters: ${state.uri.queryParameters}');

          final symbol = state.uri.queryParameters['symbol'] ?? '';
          final name = state.uri.queryParameters['name'] ?? '';
          final market = state.uri.queryParameters['market'] ?? '';
          final dateStr = state.uri.queryParameters['date'] ?? '';
          final DateTime? trainingStartDate =
              dateStr.isNotEmpty ? DateTime.tryParse(dateStr) : null;

          logService.debug('🟢🟢🟢 [2.路由解析] 解析结果:');
          logService.debug('🟢🟢🟢   - symbol: $symbol');
          logService.debug('🟢🟢🟢   - name: $name');
          logService.debug('🟢🟢🟢   - market: $market');
          logService.debug('🟢🟢🟢   - dateStr: $dateStr');
          logService.debug('🟢🟢🟢   - trainingStartDate: $trainingStartDate');

          return BattleScreen(
            initialSymbol: symbol,
            initialName: name,
            initialMarketCode: market,
            initialTrainingStartDate: trainingStartDate,
          );
        },
      ),
      GoRoute(
        path: records,
        name: 'records',
        builder: (context, state) => const RecordsScreen(),
        routes: [
          GoRoute(
            path: ':id/detail',
            name: 'record-detail',
            builder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return RecordDetailScreen(sessionId: id);
            },
          ),
        ],
      ),
      GoRoute(
        path: mine,
        name: 'mine',
        builder: (context, state) => const MineScreen(),
        routes: [
          GoRoute(
            path: 'settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: 'favorites',
            name: 'favorites',
            builder: (context, state) => const FavoritesScreen(),
          ),
          GoRoute(
            path: 'training-history',
            name: 'training-history',
            builder: (context, state) {
              final refreshKey = state.uri.queryParameters['refresh'];
              return TrainingHistoryScreen(
                key: refreshKey != null
                    ? ValueKey('training-history-$refreshKey')
                    : null,
                refreshKey: refreshKey,
              );
            },
            routes: [
              GoRoute(
                path: ':id',
                name: 'training-detail',
                builder: (context, state) {
                  final id = int.parse(state.pathParameters['id']!);
                  return TrainingDetailScreen(sessionId: id);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'learning-progress',
            name: 'learning-progress',
            builder: (context, state) => const LearningProgressScreen(),
          ),
          GoRoute(
            path: 'notifications',
            name: 'notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: 'feedback',
            name: 'feedback',
            builder: (context, state) => const FeedbackScreen(),
          ),
          GoRoute(
            path: 'help-center',
            name: 'help-center',
            builder: (context, state) => const HelpCenterScreen(),
          ),
        ],
      ),
      GoRoute(
        path: training,
        name: 'training',
        builder: (context, state) => const TrainingScreen(),
      ),
      GoRoute(
        path: login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: register,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
    ],
  );
}
