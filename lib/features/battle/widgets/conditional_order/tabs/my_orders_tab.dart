// 我的条件单 Tab
//
// [REQ-054] AC-CO-018/019/020
// Phase 4 完善：状态筛选 Chips + 卡片展示 + 取消交互

import 'package:flutter/material.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/features/battle/providers/conditional_order_provider.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 状态筛选枚举
enum _OrderFilter {
  all,
  active,
  triggered,
  failed,
  expired,
}

/// 我的条件单 Tab 内容
class MyOrdersTab extends StatefulWidget {
  final ConditionalOrderNotifier notifier;

  const MyOrdersTab({
    super.key,
    required this.notifier,
  });

  @override
  State<MyOrdersTab> createState() => _MyOrdersTabState();
}

class _MyOrdersTabState extends State<MyOrdersTab> {
  _OrderFilter _currentFilter = _OrderFilter.all;

  @override
  Widget build(BuildContext context) {
    final state = widget.notifier.state;

    // 根据筛选状态过滤
    final filteredOrders = _filterOrders(state);

    return Column(
      children: [
        _buildFilterChips(state),
        Expanded(
          child: filteredOrders.isEmpty
              ? const _EmptyView()
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: filteredOrders.length,
                  itemBuilder: (context, index) {
                    final order = filteredOrders[index];
                    return _OrderCard(
                      order: order,
                      onCancel: order.status == 'active'
                          ? () => _handleCancel(order)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  List<ConditionalOrder> _filterOrders(ConditionalOrderState state) {
    switch (_currentFilter) {
      case _OrderFilter.all:
        return state.all;
      case _OrderFilter.active:
        return state.activeOrders;
      case _OrderFilter.triggered:
        return state.triggeredOrders;
      case _OrderFilter.failed:
        return state.failedOrders;
      case _OrderFilter.expired:
        return state.expiredOrders;
    }
  }

  Widget _buildFilterChips(ConditionalOrderState state) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          _FilterChip(
            label: '全部',
            count: state.all.length,
            isSelected: _currentFilter == _OrderFilter.all,
            onTap: () => setState(() => _currentFilter = _OrderFilter.all),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: '活跃',
            count: state.activeOrders.length,
            isSelected: _currentFilter == _OrderFilter.active,
            onTap: () => setState(() => _currentFilter = _OrderFilter.active),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: '已触发',
            count: state.triggeredOrders.length,
            isSelected: _currentFilter == _OrderFilter.triggered,
            onTap: () =>
                setState(() => _currentFilter = _OrderFilter.triggered),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: '失败',
            count: state.failedOrders.length,
            isSelected: _currentFilter == _OrderFilter.failed,
            onTap: () => setState(() => _currentFilter = _OrderFilter.failed),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: '已过期',
            count: state.expiredOrders.length,
            isSelected: _currentFilter == _OrderFilter.expired,
            onTap: () => setState(() => _currentFilter = _OrderFilter.expired),
          ),
        ],
      ),
    );
  }

  Future<void> _handleCancel(ConditionalOrder order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('取消条件单'),
        content: const Text('确定取消该网格条件单？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.notifier.cancelOrder(order.id);
      setState(() {}); // 刷新列表
    }
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accent : AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppTheme.accent : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppTheme.fg,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Text(
                '($count)',
                style: TextStyle(
                  color: isSelected ? Colors.white70 : AppTheme.muted,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final ConditionalOrder order;
  final VoidCallback? onCancel;

  const _OrderCard({
    required this.order,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('📊 网格', style: TextStyle(fontSize: 14)),
              const SizedBox(width: 8),
              _StatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: 8),
          _InfoRow(
            label: '价格区间',
            value:
                '${order.lowerPrice?.toStringAsFixed(2) ?? '--'} ~ ${order.upperPrice?.toStringAsFixed(2) ?? '--'}',
          ),
          _InfoRow(
            label: '委托股数',
            value: '${order.quantity} / 档',
          ),
          _InfoRow(
            label: '档位数',
            value: '${order.gridCount ?? 0}',
          ),
          const SizedBox(height: 8),
          _ProgressBar(
            filled: order.gridFilled,
            total: order.gridCount ?? 0,
          ),
          if (onCancel != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(foregroundColor: AppTheme.red),
                child: const Text('取消'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'active' => AppTheme.primary,
      'triggered' => AppTheme.green,
      'failed' => Colors.orange,
      'cancelled' || 'expired' => AppTheme.muted,
      _ => AppTheme.muted,
    };
    final label = switch (status) {
      'active' => '活跃',
      'triggered' => '已触发',
      'failed' => '失败',
      'cancelled' => '已取消',
      'expired' => '已过期',
      _ => status,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 12),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label,
              style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final int filled;
  final int total;

  const _ProgressBar({required this.filled, required this.total});

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? (filled / total).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('已触发 $filled / 共 $total 档',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AppTheme.border,
            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accent),
          ),
        ),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 64, color: AppTheme.muted),
          const SizedBox(height: 12),
          Text('暂无条件单',
              style: TextStyle(color: AppTheme.muted, fontSize: 14)),
        ],
      ),
    );
  }
}
