import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/routes/app_routes.dart';

void main() {
  group('BattleEntryMode', () {
    test('values 包含 3 个模式', () {
      expect(BattleEntryMode.values.length, equals(3));
    });

    test('包含 directEntry / filteredEntry / newTrainingFromReplay', () {
      final names = BattleEntryMode.values.map((e) => e.name).toSet();
      expect(names.contains('directEntry'), isTrue);
      expect(names.contains('filteredEntry'), isTrue);
      expect(names.contains('newTrainingFromReplay'), isTrue);
    });

    test('从字符串解析合法值', () {
      expect(BattleEntryMode.fromString('filteredEntry'),
          equals(BattleEntryMode.filteredEntry));
      expect(BattleEntryMode.fromString('directEntry'),
          equals(BattleEntryMode.directEntry));
    });

    test('从非法字符串解析降级为 directEntry', () {
      expect(BattleEntryMode.fromString('invalid'),
          equals(BattleEntryMode.directEntry));
      expect(BattleEntryMode.fromString(null),
          equals(BattleEntryMode.directEntry));
    });
  });

  group('BattleScreenParams - 新增字段', () {
    test('默认 entryMode 为 directEntry', () {
      const params =
          BattleScreenParams(symbol: 'SH600519', name: '贵州茅台', market: 'XSHG');
      expect(params.entryMode, equals(BattleEntryMode.directEntry));
    });

    test('默认 subMarkets 为 null', () {
      const params =
          BattleScreenParams(symbol: 'SH600519', name: '贵州茅台', market: 'XSHG');
      expect(params.subMarkets, isNull);
    });

    test('默认 condition 为 null', () {
      const params =
          BattleScreenParams(symbol: 'SH600519', name: '贵州茅台', market: 'XSHG');
      expect(params.condition, isNull);
    });

    test('构造器支持新字段', () {
      final params = BattleScreenParams(
        symbol: 'SH600519',
        name: '贵州茅台',
        market: 'XSHG',
        entryMode: BattleEntryMode.filteredEntry,
        condition: 'upTrend',
        timeRangeStart: DateTime(2024, 1, 1),
        timeRangeEnd: DateTime(2024, 12, 31),
        subMarkets: ['XSHG', 'XSHE'],
      );
      expect(params.entryMode, equals(BattleEntryMode.filteredEntry));
      expect(params.condition, equals('upTrend'));
      expect(params.timeRangeStart, equals(DateTime(2024, 1, 1)));
      expect(params.timeRangeEnd, equals(DateTime(2024, 12, 31)));
      expect(params.subMarkets, equals(['XSHG', 'XSHE']));
    });
  });
}
