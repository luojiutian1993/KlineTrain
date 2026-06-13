// ignore_for_file: avoid_print
// Task-10 验证测试：KlineChartContainer 透传 shanghaiIndexData
// 关联 AC：AC-027
// 关联技术方案：4.4.3
//
// 测试策略：
// - 构造 stub Battle 桩（不依赖 DB/env）
// - ProviderScope override battleProvider
// - 验证 Container → KlineChart → CandleStickChart 的参数传递链路

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/trade_point_model.dart'
    show TradePoint;
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/widgets/kline_chart_container.dart';
import 'package:kline_trainer/features/training/widgets/kline_chart.dart';

void main() {
  setUpAll(() {
    dotenv.testLoad(fileInput: 'BASE_URL=http://localhost:9999\n');
  });

  group('Task-10: KlineChartContainer 透传 shanghaiIndexData', () {
    testWidgets('AC-027 不勾选时 shanghaiIndexData 透传为 null', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider
                .overrideWith(() => _StubBattle(showShanghaiIndex: false)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: KlineChartContainer(),
            ),
          ),
        ),
      );

      // 找到 CandleStickChart widget，检查其 shanghaiIndexData 参数
      final candleChart =
          tester.widget<CandleStickChart>(find.byType(CandleStickChart));
      expect(candleChart.shanghaiIndexData, isNull, reason: '不勾选时不应透传上证数据');
    });

    testWidgets('AC-027 勾选时 shanghaiIndexData 透传为 List<IndexModel>',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            battleProvider
                .overrideWith(() => _StubBattle(showShanghaiIndex: true)),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: KlineChartContainer(),
            ),
          ),
        ),
      );

      final candleChart =
          tester.widget<CandleStickChart>(find.byType(CandleStickChart));
      expect(candleChart.shanghaiIndexData, isA<List<IndexModel>>(),
          reason: '勾选时应透传 List<IndexModel>');
    });

    testWidgets('状态切换：不勾选→勾选，shanghaiIndexData 由 null 变为非空', (tester) async {
      final container = ProviderContainer(
        overrides: [
          battleProvider
              .overrideWith(() => _StubBattle(showShanghaiIndex: false)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: KlineChartContainer(),
            ),
          ),
        ),
      );

      // 初始不勾选
      CandleStickChart candleChart =
          tester.widget<CandleStickChart>(find.byType(CandleStickChart));
      expect(candleChart.shanghaiIndexData, isNull);

      // 切换为勾选
      container.read(battleProvider.notifier).toggleShanghaiIndex(true);
      await tester.pumpAndSettle();

      candleChart =
          tester.widget<CandleStickChart>(find.byType(CandleStickChart));
      expect(candleChart.shanghaiIndexData, isA<List<IndexModel>>(),
          reason: '状态切换后应同步透传');
    });
  });
}

/// 测试用 Battle 桩：
/// - 持有固定的 shanghaiIndexData 列表
/// - displayShanghaiIndexData 返回该列表
class _StubBattle extends Battle {
  _StubBattle({required this.showShanghaiIndex});

  final bool showShanghaiIndex;

  @override
  BattleState build() {
    return BattleState(showShanghaiIndex: showShanghaiIndex);
  }

  @override
  void toggleShanghaiIndex(bool show) {
    state = state.copyWith(showShanghaiIndex: show);
  }

  @override
  List<IndexModel> get displayShanghaiIndexData {
    if (!state.showShanghaiIndex) return const [];
    // 返回固定测试数据（绕过 IndexDataCacheManager）
    return [
      IndexModel(
        tradeDate: '2026-06-12',
        open: 3000,
        close: 3010,
        high: 3020,
        low: 2990,
        volume: 1000,
        symbol: '000001.XSHG',
        period: 'day',
        marketCode: 'SH',
        indexType: '上证综指',
      ),
    ];
  }

  // 提供必要的 K线数据 getter（避免 KlineChart 渲染"暂无数据"导致找不到 CandleStickChart）
  @override
  List<KlineData> get displayKlineData => [
        KlineData(
          date: DateTime(2026, 6, 12),
          open: 10.0,
          high: 11.0,
          low: 9.5,
          close: 10.5,
          volume: 1000,
        ),
      ];
  @override
  List<TradePoint> get visibleTradePoints => const [];
  @override
  List<double> get ma5Data => const [];
  @override
  List<double> get ma10Data => const [];
  @override
  List<double> get ma30Data => const [];
  @override
  List<VolumeData> get displayVolumes => [
        VolumeData(volume: 1000, isUp: true),
      ];
  @override
  List<MacdData> get displayMacdData => [
        MacdData(macd: 1.0, diff: 0.5, dea: 0.3),
      ];
}
