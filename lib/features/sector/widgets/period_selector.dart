import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/providers/sector_providers.dart';

/// 周期选择器
class PeriodSelector extends ConsumerWidget {
  const PeriodSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(sectorPeriodProvider);
    final customRange = ref.watch(customPeriodRangeProvider);

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.shade200,
            width: 0.5,
          ),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: PeriodType.values.map((period) {
          final isSelected = selectedPeriod == period;
          final label = period == PeriodType.custom && customRange != null
              ? customRange.label
              : period.label;

          return GestureDetector(
            onTap: () => _onPeriodTap(context, ref, period),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? Colors.white : AppTheme.fgStrong,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _onPeriodTap(BuildContext context, WidgetRef ref, PeriodType period) async {
    if (period == PeriodType.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: now.subtract(const Duration(days: 365)),
        lastDate: now,
        initialDateRange: DateTimeRange(
          start: now.subtract(const Duration(days: 30)),
          end: now,
        ),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: AppTheme.accent,
                onPrimary: Colors.white,
                surface: Colors.white,
              ),
            ),
            child: child!,
          );
        },
      );

      if (range != null) {
        ref.read(customPeriodRangeProvider.notifier).state = SectorDateRange(
          start: range.start,
          end: range.end,
        );
        ref.read(sectorPeriodProvider.notifier).setPeriod(PeriodType.custom);
      }
    } else {
      ref.read(sectorPeriodProvider.notifier).setPeriod(period);
    }
  }
}
