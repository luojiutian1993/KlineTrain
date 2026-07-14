// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/providers/auth_provider.dart';
import 'package:kline_trainer/routes/app_routes.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

import 'package:kline_trainer/features/home/home_screen.dart';
import 'package:kline_trainer/features/battle/battle_screen.dart';
import 'package:kline_trainer/features/records/records_screen.dart';
import 'package:kline_trainer/features/mine/mine_screen.dart';
import 'package:kline_trainer/features/sector/hot_sector_screen_page.dart';

class MainTabPage extends ConsumerStatefulWidget {
  final int initialIndex;
  final BattleScreenParams? battleParams;

  const MainTabPage({
    super.key,
    this.initialIndex = 0,
    this.battleParams,
  });

  @override
  ConsumerState<MainTabPage> createState() => _MainTabPageState();
}

class _MainTabPageState extends ConsumerState<MainTabPage> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    // REQ-059: 板块导航新增，旧索引迁移映射
    // 旧: 首页=0, 实战=1, 记录=2, 我的=3
    // 新: 首页=0, 板块=1, 实战=2, 记录=3, 我的=4
    _currentIndex = _mapOldIndexToNew(widget.initialIndex);
    logService.debug(
        '🟡 [MainTabPage] initState, initialIndex=$_currentIndex (mapped from ${widget.initialIndex}), battleParams=${widget.battleParams}');
    // REQ-059: 实战页索引从 1 → 2
    if (widget.battleParams != null && _currentIndex != 2) {
      logService.debug('🟡 [MainTabPage] battleParams存在但index不是2，强制切换到2');
      _currentIndex = 2;
    }
    logService.debug('🟡 [MainTabPage] 最终_currentIndex=$_currentIndex');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAuth();
    });
  }

  /// REQ-059: 旧索引映射到新索引
  int _mapOldIndexToNew(int oldIndex) {
    if (oldIndex == 0) return 0; // 首页不变
    if (oldIndex >= 1) return oldIndex + 1; // 其他 +1（实战1→2, 记录2→3, 我的3→4）
    return 0; // 兜底
  }

  Future<void> _initAuth() async {
    logService.debug('[MainTabPage] _initAuth: 开始检查登录状态');

    // 等待一小段时间确保 provider 状态已传播
    await Future.delayed(const Duration(milliseconds: 50));

    // 读取当前状态
    final authState = ref.read(authNotifierProvider);
    logService.debug('[MainTabPage] _initAuth: authState=$authState');

    if (!authState && mounted) {
      logService.debug('[MainTabPage] _initAuth: 未登录，跳转登录页');
      context.go(AppRoutes.login);
    } else {
      logService.debug('[MainTabPage] _initAuth: 已登录，留在首页');
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  void didUpdateWidget(MainTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    logService.debug('🟡 [MainTabPage] didUpdateWidget');
    logService.debug(
        '🟡   - oldWidget.battleParams: ${oldWidget.battleParams?.symbol}');
    logService
        .debug('🟡   - widget.battleParams: ${widget.battleParams?.symbol}');
    if (widget.battleParams != null) {
      final shouldSwitchToBattle = widget.battleParams?.symbol !=
              oldWidget.battleParams?.symbol ||
          widget.battleParams?.trainingStartDate !=
              oldWidget.battleParams?.trainingStartDate ||
          widget.battleParams?.sessionId != oldWidget.battleParams?.sessionId ||
          widget.battleParams?.isReplayMode !=
              oldWidget.battleParams?.isReplayMode;
      if (shouldSwitchToBattle) {
        logService.debug(
            '🟡 [MainTabPage] battleParams变化，强制切换到2'); // REQ-059: 实战页索引 1→2
        setState(() {
          _currentIndex = 2; // REQ-059: 实战页索引 1→2
        });
      }
    }
  }

  Widget _buildBattlePage() {
    if (widget.battleParams != null) {
      final params = widget.battleParams!;
      return BattleScreen(
        key: ValueKey(
            'battle_${params.symbol}_${params.trainingStartDate?.millisecondsSinceEpoch ?? 0}_${params.sessionId ?? 0}_${params.isReplayMode ? 'replay' : 'normal'}_${params.entryMode.name}'),
        initialSymbol: params.symbol.isNotEmpty ? params.symbol : null,
        initialName: params.name,
        initialMarketCode: params.market,
        initialTrainingStartDate: params.trainingStartDate,
        isReplayMode: params.isReplayMode,
        replaySessionId: params.sessionId,
        // 换股功能新增字段
        entryMode: params.entryMode,
        filterCondition: params.condition,
        filterTimeRangeStart: params.timeRangeStart,
        filterTimeRangeEnd: params.timeRangeEnd,
        filterSubMarkets: params.subMarkets,
      );
    }
    return const BattleScreen();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const HomeScreen(),
          const HotSectorScreenPage(), // REQ-059: 新增热门板块筛选页面
          _buildBattlePage(),
          const RecordsScreen(),
          const MineScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: '首页',
          ),
          // REQ-059: 新增板块 Tab（索引=1，在首页和实战之间）
          BottomNavigationBarItem(
            icon: Icon(Icons.pie_chart_outline),
            label: '板块',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: '实战',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: '记录',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: '我的',
          ),
        ],
        currentIndex: _currentIndex,
        selectedItemColor: AppTheme.accent,
        unselectedItemColor: AppTheme.muted,
        onTap: _onItemTapped,
      ),
    );
  }
}
