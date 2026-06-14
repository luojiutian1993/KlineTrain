// 条件单弹框
//
// [REQ-054] AC-CO-001/002/023
// - 高度 70% 屏高，下拉可关闭
// - 默认进入"网格交易" Tab
// - 三个 Tab：网格交易（可点击）/ 止盈止损（禁用）/ 条件买卖（禁用）
// - 顶部有"我的条件单"入口

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/database/daos/trade_dao.dart';
import 'package:kline_trainer/data/database/database_service.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/providers/conditional_order_provider.dart';
import 'package:kline_trainer/features/battle/widgets/conditional_order/tabs/grid_order_tab.dart';
import 'package:kline_trainer/features/battle/widgets/conditional_order/tabs/my_orders_tab.dart';
import 'package:kline_trainer/features/battle/widgets/conditional_order/tabs/placeholder_tab.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 条件单弹框
class ConditionalOrderSheet extends ConsumerStatefulWidget {
  const ConditionalOrderSheet({super.key});

  @override
  ConsumerState<ConditionalOrderSheet> createState() =>
      _ConditionalOrderSheetState();

  /// 显示条件单弹框（静态方法）
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ConditionalOrderSheet(),
    );
  }
}

class _ConditionalOrderSheetState extends ConsumerState<ConditionalOrderSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  ConditionalOrderNotifier? _notifier;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this, initialIndex: 0);

    // 拦截 disabled Tab（索引 1=止盈止损, 2=条件买卖, 3=我的条件单）
    _tabController.addListener(_handleTabChange);
    // 初始化时确保 session 存在
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureSessionAndInit();
    });
  }

  Future<void> _ensureSessionAndInit() async {
    try {
      final battleNotifier = ref.read(battleProvider.notifier);
      final sessionId = await battleNotifier.ensureActiveSession();
      if (sessionId == 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('训练尚未准备就绪，请稍后重试')),
        );
        return;
      }
      // 创建 Notifier
      final tradeDao = DatabaseService.instance.db.tradeDao;
      setState(() {
        _notifier = ConditionalOrderNotifier(
          tradeDao: tradeDao as TradeDao,
          userId: ref.read(battleProvider).currentUserId,
          sessionId: sessionId,
        );
      });
    } catch (e) {
      logService.debug('🔴 [ConditionalOrderSheet] 初始化失败: $e');
    }
  }

  void _handleTabChange() {
    if (!_tabController.indexIsChanging) return;
    final newIndex = _tabController.index;
    if (newIndex == 1 || newIndex == 2) {
      // 止盈止损 / 条件买卖：拦截，弹 Toast，保持原 Tab
      _tabController.animateTo(_tabController.previousIndex);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('该策略即将上线，敬请期待'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    return Container(
      height: screenHeight * 0.7,
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        children: [
          _buildHeader(),
          _buildTabBar(),
          Expanded(
            child: _notifier == null
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      GridOrderTab(notifier: _notifier!),
                      const PlaceholderTab(strategy: '止盈止损'),
                      const PlaceholderTab(strategy: '条件买卖'),
                      MyOrdersTab(notifier: _notifier!),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: Row(
        children: [
          const Text(
            '条件单',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.close, size: 22),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppTheme.accent,
        unselectedLabelColor: AppTheme.muted,
        indicatorColor: AppTheme.accent,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle:
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontSize: 14),
        tabs: const [
          Tab(text: '网格交易'),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('止盈止损'),
                SizedBox(width: 2),
                Icon(Icons.lock, size: 12, color: AppTheme.muted),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('条件买卖'),
                SizedBox(width: 2),
                Icon(Icons.lock, size: 12, color: AppTheme.muted),
              ],
            ),
          ),
          Tab(text: '我的条件单'),
        ],
      ),
    );
  }
}
