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
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    logService.debug(
        '🟡 [MainTabPage] initState, initialIndex=$_currentIndex, battleParams=${widget.battleParams}');
    if (widget.battleParams != null && _currentIndex != 1) {
      logService.debug('🟡 [MainTabPage] battleParams存在但index不是1，强制切换到1');
      _currentIndex = 1;
    }
    logService.debug('🟡 [MainTabPage] 最终_currentIndex=$_currentIndex');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAuth();
    });
  }

  Future<void> _initAuth() async {
    if (_initialized) return;
    _initialized = true;

    final authState = ref.read(authNotifierProvider);
    if (!authState) {
      final success =
          await ref.read(authNotifierProvider.notifier).silentLogin();
      if (!success && mounted) {
        context.go(AppRoutes.login);
      }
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
        logService.debug('🟡 [MainTabPage] battleParams变化，强制切换到1');
        setState(() {
          _currentIndex = 1;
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
