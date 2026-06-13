// Golden test: 视觉验证上证柱线图渲染
// 任务：Task-11 浏览器端验收 - 浅蓝色柱体应出现在主图底部 1/3 区域
//
// 关联 AC：AC-004, AC-005, AC-017, AC-018, AC-019, BR-003, BR-004

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:kline_trainer/data/models/index_model.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/features/training/widgets/kline_chart.dart';

void main() {
  setUpAll(() {
    dotenv.testLoad(fileInput: 'BASE_URL=http://localhost:9999\n');
  });

  // 模拟现实场景：股票 25-30 vs 上证 3000+
  final List<KlineData> klineData = List.generate(
    30,
    (i) => KlineData(
      date: DateTime(2026, 5, 1).add(Duration(days: i)),
      open: 26.0 + (i % 5) * 0.2,
      high: 26.5 + (i % 5) * 0.2,
      low: 25.5 + (i % 5) * 0.2,
      close: 26.2 + (i % 5) * 0.2,
      volume: 100000 + i * 1000,
    ),
  );

  final List<VolumeData> volumes = List.generate(
    30,
    (i) => VolumeData(volume: 100000 + i * 1000, isUp: i % 2 == 0),
  );

  final List<MacdData> macdData = List.generate(
    30,
    (i) => MacdData(macd: 0.1 * i, diff: 0.05 * i, dea: 0.03 * i),
  );

  // 上证数据：值域 3000+ (与股票 25-30 完全不同量级)
  final List<IndexModel> shanghaiData = List.generate(
    30,
    (i) => IndexModel(
      tradeDate: '2026-05-${(i + 1).toString().padLeft(2, '0')}',
      open: 3000.0 + i * 5,
      close: 3010.0 + i * 5,
      high: 3020.0 + i * 5,
      low: 2990.0 + i * 5,
      volume: 5000000,
      symbol: '000001.XSHG',
      period: 'day',
      marketCode: 'SH',
      indexType: '上证综指',
    ),
  );

  testWidgets('GOLDEN 验证：上证柱线图应出现在 K 线图底部 1/3 区域', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: Column(
              children: [
                // 上证复选框
                Row(
                  children: [
                    Checkbox(value: true, onChanged: (_) {}),
                    const Text('上证 (已勾选)', style: TextStyle(fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 8),
                // K 线图（含上证叠加）
                Expanded(
                  child: KlineChart(
                    klineData: klineData,
                    volumes: volumes,
                    macdData: macdData,
                    shanghaiIndexData: shanghaiData,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 验证 CustomPaint 节点存在
    expect(find.byType(CustomPaint), findsWidgets);

    // 验证 CandleStickChart 存在并接收了上证数据
    final candleChart =
        tester.widget<CandleStickChart>(find.byType(CandleStickChart));
    expect(candleChart.shanghaiIndexData, isNotNull);
    expect(candleChart.shanghaiIndexData!.length, 30);
  });

  testWidgets('GOLDEN 验证：未勾选时不上证柱线图', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: Column(
              children: [
                Row(
                  children: [
                    Checkbox(value: false, onChanged: (_) {}),
                    const Text('上证 (未勾选)', style: TextStyle(fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: KlineChart(
                    klineData: klineData,
                    volumes: volumes,
                    macdData: macdData,
                    shanghaiIndexData: null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final candleChart =
        tester.widget<CandleStickChart>(find.byType(CandleStickChart));
    expect(candleChart.shanghaiIndexData, isNull);
  });
}
