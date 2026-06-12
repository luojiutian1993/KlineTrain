// ignore_for_file: avoid_print
// Task-09 验证测试：battle_screen "上证" Checkbox 控件
// 关联 AC：AC-002, AC-003, AC-004, AC-015
// 关联技术方案：4.4.1
//
// 测试策略：
// - 抽离独立组件 ShanghaiIndexToggle，避免 BattleScreen 完整渲染（需 DB/env）
// - 组件内部用 ConsumerWidget 监听 battleProvider.showShanghaiIndex
// - 测试覆盖：默认未选中、点击切换、状态同步、样式

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/widgets/shanghai_index_toggle.dart';

void main() {
  // 关键：在 setUpAll 中 mock dotenv，避免 NotInitializedError
  // BattleProvider 内部构造 KlineRepository → DioClient → dotenv.env['BASE_URL']
  setUpAll(() {
    dotenv.testLoad(fileInput: 'BASE_URL=http://localhost:9999\n');
  });

  group('Task-09: ShanghaiIndexToggle 控件', () {
    testWidgets('AC-002 默认未选中：Checkbox 显示为未勾选', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider.overrideWith(() => _TestBattle()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ShanghaiIndexToggle(),
            ),
          ),
        ),
      );

      // 找到 Checkbox，验证其 value 为 false
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isFalse, reason: '默认未勾选（AC-002）');

      // 找到 "上证" 文字
      expect(find.text('上证'), findsOneWidget,
          reason: '控件应显示"上证"文字');
    });

    testWidgets('AC-003 点击 Checkbox → 切换为勾选状态', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider.overrideWith(() => _TestBattle()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ShanghaiIndexToggle(),
            ),
          ),
        ),
      );

      // 点击 Checkbox
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      // 验证：checkbox value 应为 true
      final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkbox.value, isTrue, reason: '点击后变为勾选');
    });

    testWidgets('AC-004 再次点击 → 取消勾选', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider.overrideWith(() => _TestBattle()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  return const ShanghaiIndexToggle();
                },
              ),
            ),
          ),
        ),
      );

      // 第一次点击：未勾选 → 已勾选
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      Checkbox cb = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(cb.value, isTrue, reason: '第一次点击后已勾选');

      // 第二次点击：已勾选 → 未勾选
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      cb = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(cb.value, isFalse, reason: '第二次点击应取消勾选（AC-004）');
    });

    testWidgets('AC-015 状态同步：state 变化触发 UI 重建', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider.overrideWith(() => _TestBattle()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ShanghaiIndexToggle(),
            ),
          ),
        ),
      );

      // 初始未勾选
      Checkbox cb = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(cb.value, isFalse);

      // 模拟外部 state 变化（通过 Read 触发）
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ShanghaiIndexToggle)),
      );
      container.read(battleProvider.notifier).toggleShanghaiIndex(true);
      await tester.pumpAndSettle();

      // 验证 UI 同步
      cb = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(cb.value, isTrue,
          reason: '外部 toggleShanghaiIndex(true) 应触发 Checkbox 变为勾选');
    });

    testWidgets('样式：Check 控件应在 Row 内、可点击区域合适', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider.overrideWith(() => _TestBattle()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: ShanghaiIndexToggle(),
            ),
          ),
        ),
      );

      // 控件在 Row 内
      expect(
        find.ancestor(of: find.byType(Checkbox), matching: find.byType(Row)),
        findsOneWidget,
        reason: 'Checkbox 应该在 Row 中',
      );

      // 整体 Row 的宽度应小于屏幕宽度（紧凑布局）
      final rowWidget = tester.widget<Row>(
        find.ancestor(of: find.byType(Checkbox), matching: find.byType(Row)),
      );
      expect(rowWidget.mainAxisSize, MainAxisSize.min,
          reason: 'Row 应紧凑布局');
    });
  });
}

/// 测试用 Battle 桩：
/// - build() 不调用 _initializeServices（避免依赖 DB / dotenv / Dio）
/// - 保留所有 Notifier 行为（toggleShanghaiIndex / state 变更）
class _TestBattle extends Battle {
  bool _showShanghaiIndex = false;

  @override
  BattleState build() {
    return const BattleState();
  }

  @override
  void toggleShanghaiIndex(bool show) {
    _showShanghaiIndex = show;
    state = state.copyWith(showShanghaiIndex: show);
  }
}
