// Task-09：上证指数对比 Checkbox 控件
// 关联 AC：AC-002, AC-003, AC-004, AC-015
// 关联技术方案：4.4.1
//
// 职责：
// - 渲染"上证"复选框
// - 监听 battleProvider.showShanghaiIndex 状态
// - 点击时调用 notifier.toggleShanghaiIndex 切换状态
// - 紧凑布局，可嵌入到 _buildPeriodSelector 的 Row 右侧

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';

class ShanghaiIndexToggle extends ConsumerWidget {
  const ShanghaiIndexToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showShanghaiIndex = ref.watch(
      battleProvider.select((s) => s.showShanghaiIndex),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Checkbox(
          value: showShanghaiIndex,
          onChanged: (v) {
            if (v != null) {
              ref.read(battleProvider.notifier).toggleShanghaiIndex(v);
            }
          },
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        const Padding(
          padding: EdgeInsets.only(left: 0),
          child: Text('上证', style: TextStyle(fontSize: 12)),
        ),
      ],
    );
  }
}
