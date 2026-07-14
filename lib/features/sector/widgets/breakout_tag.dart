import 'package:flutter/material.dart';

class BreakoutTag extends StatelessWidget {
  final bool isBreakout;
  final int daysAgo;

  const BreakoutTag({
    super.key,
    required this.isBreakout,
    required this.daysAgo,
  });

  @override
  Widget build(BuildContext context) {
    if (!isBreakout) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        daysAgo <= 0 ? '突破信号' : '突破${daysAgo}天前',
        style: const TextStyle(
          fontSize: 10,
          color: Colors.orange,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
