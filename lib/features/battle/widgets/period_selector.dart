import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';

/// 多周期K线选择器组件
///
/// 在K线图正上方显示5选项tab（日/周/月/季/年），
/// 当前选中项有蓝色边框+底部高亮。
class PeriodSelector extends ConsumerStatefulWidget {
  const PeriodSelector({super.key});

  @override
  ConsumerState<PeriodSelector> createState() => _PeriodSelectorState();
}

class _PeriodSelectorState extends ConsumerState<PeriodSelector> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSelect(KlineTimeframe tf) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      ref.read(battleProvider.notifier).setKlineTimeframe(tf);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tf = ref.watch(battleProvider.select((s) => s.klineTimeframe));
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: KlineTimeframe.values.map((option) {
          final selected = option == tf;
          return _PeriodTab(
            label: option.label,
            selected: selected,
            onTap: () => _onSelect(option),
          );
        }).toList(),
      ),
    );
  }
}

class _PeriodTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PeriodTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? Colors.blue : Colors.grey[300]!,
            width: selected ? 1.5 : 1.0,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? Colors.blue : Colors.grey[600],
              ),
            ),
            if (selected)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 20,
                height: 2,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
