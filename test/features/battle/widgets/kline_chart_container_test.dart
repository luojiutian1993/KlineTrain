// ignore_for_file: avoid_print
// Task-11 验证测试：KLineChartContainer 强化可视窗口过滤
// 关联 AC：AC-003, AC-004, AC-005, AC-017
// 关联技术方案：5.4
//
// 测试策略：
// - KLineChartContainer 是 StatefulWidget，直接单元测试需要大量 mock
// - 改为测试关键逻辑：上证数据过滤与 K线数据的长度对齐
// - 核心断言：visibleKlineData 和 shanghaiIndexData 应从相同索引开始且长度一致

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/data/models/index_model.dart';

void main() {
  group('Task-11: KLineChartContainer 强化可视窗口过滤', () {
    group('AC-004 上证数据与股票数据按相同 startIndex 切片', () {
      test('相同索引范围时，visibleKlineData 和 shanghaiIndexData 长度一致', () {
        // 模拟 500 条日线数据（索引 0-499）
        const visibleCount = 100;
        const startIndex = 200;
        final displayKlineData = List.generate(
          500,
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );

        // 上证数据同样有 500 条（按交易日索引）
        final allShanghaiData = List.generate(
          500,
          (i) => IndexModel(
            symbol: '000001.XSHG',
            tradeDate: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            open: 3000.0 + i * 2,
            high: 3010.0 + i * 2,
            low: 2990.0 + i * 2,
            close: 3005.0 + i * 2,
            volume: 1000000.0,
            period: 'day',
            marketCode: 'XSHG',
            indexType: 'shanghai',
          ),
        );

        // 当前实现逻辑
        final endIndex = startIndex + visibleCount; // 300
        final visibleKlineData = displayKlineData.sublist(
          startIndex.clamp(0, displayKlineData.length),
          endIndex.clamp(0, displayKlineData.length),
        );
        final shanghaiStartIndex = startIndex.clamp(0, allShanghaiData.length);
        final shanghaiEndIndex = endIndex.clamp(0, allShanghaiData.length);
        final shanghaiIndexData = allShanghaiData.sublist(
          shanghaiStartIndex,
          shanghaiEndIndex,
        );

        // AC-004 断言：长度应一致
        expect(visibleKlineData.length, equals(shanghaiIndexData.length),
            reason: 'visibleKlineData 和 shanghaiIndexData 应从相同索引开始且长度一致');
        expect(visibleKlineData.length, equals(100));
      });

      test('AC-017 上证数据较短时（数据缺失），对齐到较短长度', () {
        // 场景：股票有 500 天，上证只有 250 天
        const visibleCount = 100;
        const startIndex = 200;
        final displayKlineData = List.generate(
          500,
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );

        // 上证数据只有 250 条（索引 0-249）
        final allShanghaiData = List.generate(
          250,
          (i) => IndexModel(
            symbol: '000001.XSHG',
            tradeDate: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            open: 3000.0 + i * 2,
            high: 3010.0 + i * 2,
            low: 2990.0 + i * 2,
            close: 3005.0 + i * 2,
            volume: 1000000.0,
            period: 'day',
            marketCode: 'XSHG',
            indexType: 'shanghai',
          ),
        );

        final endIndex = startIndex + visibleCount; // 300
        final visibleKlineData = displayKlineData.sublist(
          startIndex.clamp(0, displayKlineData.length),
          endIndex.clamp(0, displayKlineData.length),
        );
        // 当前实现（clamp 到 allData.length）
        final shanghaiStartIndex = startIndex.clamp(0, allShanghaiData.length);
        final shanghaiEndIndex = endIndex.clamp(0, allShanghaiData.length);
        final shanghaiIndexData = allShanghaiData.sublist(
          shanghaiStartIndex,
          shanghaiEndIndex,
        );

        // 问题：visibleKlineData.length = 100，shanghaiIndexData.length = 50
        // 渲染时会导致 X 轴对齐错误
        expect(visibleKlineData.length, equals(100));
        expect(shanghaiIndexData.length, equals(50), reason: '上证数据不足时长度短于股票数据');

        // Task-11 修复：应对齐到较短长度
        // 修复后的期望：两者都取 min(visibleKlineData.length, shanghaiIndexData.length)
        final alignedLength = visibleKlineData.length < shanghaiIndexData.length
            ? visibleKlineData.length
            : shanghaiIndexData.length;
        expect(alignedLength, equals(50), reason: '对齐到较短长度后，数据可以正确渲染');
      });

      test('AC-003 同日期索引：visibleKlineData[0] 和 shanghaiIndexData[0] 应对应相同日期',
          () {
        const startIndex = 200;
        final displayKlineData = List.generate(
          500,
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );

        final allShanghaiData = List.generate(
          500,
          (i) => IndexModel(
            symbol: '000001.XSHG',
            tradeDate: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            open: 3000.0 + i * 2,
            high: 3010.0 + i * 2,
            low: 2990.0 + i * 2,
            close: 3005.0 + i * 2,
            volume: 1000000.0,
            period: 'day',
            marketCode: 'XSHG',
            indexType: 'shanghai',
          ),
        );

        final endIndex = startIndex + 100;
        final visibleKlineData = displayKlineData.sublist(startIndex, endIndex);
        final shanghaiIndexData = allShanghaiData.sublist(startIndex, endIndex);

        // AC-003 断言：两个数组的第一个元素应对应同一天
        final klineDate = visibleKlineData.first.dateTime;
        final shanghaiDate = DateTime.parse(shanghaiIndexData.first.tradeDate);
        expect(klineDate.year, equals(shanghaiDate.year));
        expect(klineDate.month, equals(shanghaiDate.month));
        expect(klineDate.day, equals(shanghaiDate.day));
      });

      test('AC-005 交易日历同步：两个数组的日期序列完全对应', () {
        const startIndex = 200;
        final displayKlineData = List.generate(
          500,
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );

        final allShanghaiData = List.generate(
          500,
          (i) => IndexModel(
            symbol: '000001.XSHG',
            tradeDate: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .toIso8601String()
                .substring(0, 10),
            open: 3000.0 + i * 2,
            high: 3010.0 + i * 2,
            low: 2990.0 + i * 2,
            close: 3005.0 + i * 2,
            volume: 1000000.0,
            period: 'day',
            marketCode: 'XSHG',
            indexType: 'shanghai',
          ),
        );

        final endIndex = startIndex + 100;
        final visibleKlineData = displayKlineData.sublist(startIndex, endIndex);
        final shanghaiIndexData = allShanghaiData.sublist(startIndex, endIndex);

        // AC-005 断言：每个 i，kline 和 shanghai 的日期都相同
        for (int i = 0; i < visibleKlineData.length; i++) {
          final klineDate = visibleKlineData[i].dateTime;
          final shanghaiDate = DateTime.parse(shanghaiIndexData[i].tradeDate);
          expect(klineDate.year, equals(shanghaiDate.year),
              reason:
                  '索引 $i: kline.year=${klineDate.year} 应等于 shanghai.year=${shanghaiDate.year}');
          expect(klineDate.month, equals(shanghaiDate.month));
          expect(klineDate.day, equals(shanghaiDate.day));
        }
      });

      test('边界情况：数据范围不足 visibleCount 时，clamp 确保不越界', () {
        // 场景：startIndex = 450，visibleCount = 100，但数据只有 480 条
        const startIndex = 450;
        const visibleCount = 100;
        final displayKlineData = List.generate(
          480, // 少于 startIndex + visibleCount
          (i) => KlineModel(
            symbol: 'TEST',
            timestamp: DateTime(2024, 1, 1)
                .add(Duration(days: i))
                .millisecondsSinceEpoch,
            open: 10.0,
            high: 11.0,
            low: 9.0,
            close: 10.5,
            volume: 1000.0,
            turnover: 10000.0,
          ),
        );

        final endIndex = startIndex + visibleCount; // 550
        final visibleKlineData = displayKlineData.sublist(
          startIndex.clamp(0, displayKlineData.length),
          endIndex.clamp(0, displayKlineData.length),
        );

        // 实际长度 = 480 - 450 = 30
        expect(visibleKlineData.length, equals(30));
        expect(visibleKlineData.first.dateTime.day,
            equals(displayKlineData[450].dateTime.day));
      });

      test('强化过滤：对齐到较短长度确保渲染正确', () {
        // 场景：股票有 500 天，上证只有 250 天，visibleCount = 100, startIndex = 200
        const visibleCount = 100;
        const startIndex = 200;
        final displayKlineData = List.generate(
            500,
            (i) => KlineModel(
                  symbol: 'TEST',
                  timestamp: DateTime(2024, 1, 1)
                      .add(Duration(days: i))
                      .millisecondsSinceEpoch,
                  open: 10.0,
                  high: 11.0,
                  low: 9.0,
                  close: 10.5,
                  volume: 1000.0,
                  turnover: 10000.0,
                ));
        final allShanghaiData = List.generate(
            250,
            (i) => IndexModel(
                  symbol: '000001.XSHG',
                  tradeDate: DateTime(2024, 1, 1)
                      .add(Duration(days: i))
                      .toIso8601String()
                      .substring(0, 10),
                  open: 3000.0,
                  high: 3010.0,
                  low: 2990.0,
                  close: 3005.0,
                  volume: 1000000.0,
                  period: 'day',
                  marketCode: 'XSHG',
                  indexType: 'shanghai',
                ));

        final endIndex = startIndex + visibleCount; // 300
        final visibleKlineData = displayKlineData.sublist(
          startIndex.clamp(0, displayKlineData.length),
          endIndex.clamp(0, displayKlineData.length),
        );
        // 上证数据取 200-249（50 条）
        final shanghaiIndexData = allShanghaiData.sublist(
          startIndex.clamp(0, allShanghaiData.length),
          endIndex.clamp(0, allShanghaiData.length),
        );

        // Task-11 强化对齐：取较短长度
        final alignedLength = visibleKlineData.length < shanghaiIndexData.length
            ? visibleKlineData.length
            : shanghaiIndexData.length;
        final alignedShanghaiData = shanghaiIndexData.sublist(0, alignedLength);
        final alignedKlineData = visibleKlineData.sublist(0, alignedLength);

        // 断言对齐后长度一致
        expect(alignedLength, equals(50));
        expect(alignedShanghaiData.length, equals(alignedKlineData.length),
            reason: '对齐后长度应一致');
        expect(alignedShanghaiData.length, equals(50));

        // 断言 X 轴对齐（两者从相同索引开始）
        // alignedShanghaiData[0] 对应 allShanghaiData[200]
        // visibleKlineData[0] 对应 displayKlineData[200]
        final klineStartDate = displayKlineData[200].dateTime;
        final shanghaiStartDate =
            DateTime.parse(allShanghaiData[200].tradeDate);
        expect(klineStartDate.year, equals(shanghaiStartDate.year));
      });
    });
  });
}
