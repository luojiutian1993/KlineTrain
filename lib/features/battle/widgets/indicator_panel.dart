import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/features/battle/widgets/unified_indicator_chart.dart';
import 'package:kline_trainer/features/battle/widgets/indicator_info_builder.dart';

class IndicatorPanel extends ConsumerWidget {
  const IndicatorPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);
    final notifier = ref.read(battleProvider.notifier);

    return Column(
      children: [
        Expanded(
          child: _IndicatorSection(
            selectedIndicator: state.selectedTopIndicator,
            onChanged: (v) => notifier.updateTopIndicator(v),
          ),
        ),
        Expanded(
          child: _IndicatorSection(
            selectedIndicator: state.selectedBottomIndicator,
            onChanged: (v) => notifier.updateBottomIndicator(v),
          ),
        ),
      ],
    );
  }
}

class _IndicatorSection extends ConsumerWidget {
  final String selectedIndicator;
  final Function(String) onChanged;

  const _IndicatorSection({
    required this.selectedIndicator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: Column(
        children: [
          _IndicatorHeader(
            indicator: selectedIndicator,
            onChanged: onChanged,
          ),
          Expanded(
            child: _IndicatorChart(indicatorType: selectedIndicator),
          ),
        ],
      ),
    );
  }
}

class _IndicatorHeader extends ConsumerWidget {
  final String indicator;
  final Function(String) onChanged;

  const _IndicatorHeader({
    required this.indicator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          DropdownButton<String>(
            value: indicator,
            isDense: true,
            underline: const SizedBox(),
            style: BattleTypography.indicator.copyWith(color: AppTheme.fgStrong),
            items: BattleConfig.indicators.map((i) {
              return DropdownMenuItem(
                value: i,
                child: Text(i, style: BattleTypography.indicator),
              );
            }).toList(),
            onChanged: (value) => value != null ? onChanged(value) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _IndicatorInfoRow(indicatorType: indicator),
          ),
        ],
      ),
    );
  }
}

class _IndicatorInfoRow extends ConsumerWidget {
  final String indicatorType;

  const _IndicatorInfoRow({required this.indicatorType});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(battleProvider.notifier);
    final info = IndicatorInfoBuilder.build(indicatorType, notifier);

    return Row(
      children: info.map((item) {
        return Row(
          children: [
            Text(item.label,
                style:
                    BattleTypography.indicatorInfo.copyWith(color: item.color)),
            Text(item.value,
                style:
                    BattleTypography.indicatorInfo.copyWith(color: item.color)),
          ],
        );
      }).toList(),
    );
  }
}

class _IndicatorChart extends ConsumerWidget {
  final String indicatorType;

  const _IndicatorChart({required this.indicatorType});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(battleProvider.notifier);

    return switch (indicatorType) {
      '成交量' => VolumeIndicatorChart(volumes: notifier.displayVolumes),
      'MACD' => MacdIndicatorChart(macdData: notifier.displayMacdData),
      'KDJ' => KdjIndicatorChart(kdjData: notifier.displayKdjData),
      'RSI' => RsiIndicatorChart(rsiData: notifier.displayRsiData),
      'BOLL' => BollIndicatorChart(bollData: notifier.displayBollData),
      'DMI' => LineIndicatorChart(
          lineDataList: [
            notifier.displayDmiData.map((d) => d.plusDi).toList(),
            notifier.displayDmiData.map((d) => d.minusDi).toList(),
            notifier.displayDmiData.map((d) => d.adx).toList(),
          ],
          colors: const [Colors.blue, Colors.red, Colors.green],
          minY: 0,
          maxY: 100,
        ),
      'CCI' => LineIndicatorChart(
          lineDataList: [notifier.displayCciData],
          colors: const [Colors.blue],
        ),
      'WR' => LineIndicatorChart(
          lineDataList: [notifier.displayWrData],
          colors: const [Colors.blue],
          minY: -100,
          maxY: 0,
        ),
      'OBV' => LineIndicatorChart(
          lineDataList: [notifier.displayObvData],
          colors: const [Colors.blue],
        ),
      'DMA' => LineIndicatorChart(
          lineDataList: [
            notifier.displayDmaData.map((d) => d.dma).toList(),
            notifier.displayDmaData.map((d) => d.ama).toList(),
          ],
          colors: const [Colors.blue, Colors.red],
        ),
      'BBI' => LineIndicatorChart(
          lineDataList: [notifier.displayBbiData],
          colors: const [Colors.blue],
        ),
      _ => const Center(child: Text('暂无数据', style: TextStyle(fontSize: 10))),
    };
  }
}