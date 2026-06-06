// 网格交易 Tab
//
// 承载 GridForm 组件，监听 ConditionalOrderNotifier 上报。
// 父级 ConditionalOrderSheet 通过 GlobalKey 控制刷新。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/providers/conditional_order_provider.dart';
import 'package:kline_trainer/features/battle/widgets/conditional_order/grid/grid_form.dart';

/// 网格交易 Tab 内容
class GridOrderTab extends ConsumerWidget {
  /// 父级注入的条件单 Notifier
  final ConditionalOrderNotifier notifier;

  const GridOrderTab({
    super.key,
    required this.notifier,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);
    final currentPrice = state.currentPrice > 0 ? state.currentPrice : 19.91;

    return GridForm(
      currentPrice: currentPrice,
      existingActiveCount: notifier.state.activeOrders.length,
      onSubmit: (config) => _handleSubmit(context, config, state),
    );
  }

  Future<void> _handleSubmit(
    BuildContext context,
    GridOrderConfig config,
    BattleState state,
  ) async {
    // 注入 sessionId / userId / symbol / marketCode
    // 这些 ID 由 notifier 内部管理，sessionId / userId 从 BattleState 读取
    final fullConfig = GridOrderConfig(
      sessionId: state.currentSessionId,
      userId: state.currentUserId,
      symbol: state.currentSymbol,
      marketCode: state.currentMarketCode,
      basePrice: config.basePrice,
      upperPrice: config.upperPrice,
      lowerPrice: config.lowerPrice,
      upliftType: config.upliftType,
      upliftValue: config.upliftValue,
      downliftType: config.downliftType,
      downliftValue: config.downliftValue,
      pullbackEnabled: config.pullbackEnabled,
      pullbackValue: config.pullbackValue,
      bounceEnabled: config.bounceEnabled,
      bounceValue: config.bounceValue,
      baseQuantity: config.baseQuantity,
      multiplierEnabled: config.multiplierEnabled,
    );

    final levels = await notifier.createGridOrderWithLevels(fullConfig);
    if (!context.mounted) return;
    if (levels == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('创建失败，请重试')),
      );
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('网格条件单已创建，共 ${levels.length} 档')),
    );
  }
}
