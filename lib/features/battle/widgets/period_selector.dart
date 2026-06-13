import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';

/// 多周期K线选择器组件
///
/// 使用下拉选择器样式，显示当前选中的周期（日/周/月/季/年）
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

  void _onSelect(KlineTimeframe? tf) {
    if (tf == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      ref.read(battleProvider.notifier).setKlineTimeframe(tf);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tf = ref.watch(battleProvider.select((s) => s.klineTimeframe));
    return DropdownButton<KlineTimeframe>(
      value: tf,
      items: KlineTimeframe.values.map((option) {
        return DropdownMenuItem<KlineTimeframe>(
          value: option,
          child: Text(
            _getPeriodLabel(option),
            style: BattleTypography.period,
          ),
        );
      }).toList(),
      onChanged: _onSelect,
      underline: const SizedBox(),
      style: BattleTypography.period,
      icon: const Icon(Icons.arrow_drop_down, size: 20),
      isDense: true,
      padding: EdgeInsets.zero,
    );
  }

  String _getPeriodLabel(KlineTimeframe tf) {
    switch (tf) {
      case KlineTimeframe.day:
        return '日K';
      case KlineTimeframe.week:
        return '周K';
      case KlineTimeframe.month:
        return '月K';
      case KlineTimeframe.quarter:
        return '季K';
      case KlineTimeframe.year:
        return '年K';
    }
  }
}
