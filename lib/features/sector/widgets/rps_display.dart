import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';

class RpsDisplay extends StatelessWidget {
  final Map<String, double?> rpsValues;

  const RpsDisplay({
    super.key,
    required this.rpsValues,
  });

  @override
  Widget build(BuildContext context) {
    final sortedKeys = rpsValues.keys.toList()
      ..sort((a, b) => int.parse(b).compareTo(int.parse(a)));

    return Row(
      children: sortedKeys.take(3).map((key) {
        final value = rpsValues[key] ?? 0;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: _getRpsColor(value).withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'RPS${key}D: ${value.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 10,
                color: _getRpsColor(value),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Color _getRpsColor(double value) {
    if (value >= 90) return AppTheme.upRed;
    if (value >= 80) return Colors.orange;
    return AppTheme.fgMuted;
  }
}
