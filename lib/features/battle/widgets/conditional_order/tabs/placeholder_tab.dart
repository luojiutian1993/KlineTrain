// 占位 Tab 组件
//
// 用于"止盈止损"/"条件买卖"两个 Tab，显示"敬请期待"。
// Tab 级别禁用，点击由父级 ConditionalOrderSheet 拦截。

import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 占位 Tab 内容（敬请期待）
///
/// 接收一个 strategy 名称用于差异化显示，例如 "止盈止损" / "条件买卖"。
class PlaceholderTab extends StatelessWidget {
  final String strategy;

  const PlaceholderTab({
    super.key,
    required this.strategy,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.hourglass_empty, size: 72, color: AppTheme.muted),
            const SizedBox(height: 16),
            Text(
              '$strategy功能即将上线',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.fg,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '该策略即将上线，敬请期待',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.muted),
            ),
          ],
        ),
      ),
    );
  }
}
