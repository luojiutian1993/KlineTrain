import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';

void main() {
  group('BattleScreen - 指标初始化测试', () {
    test('历史缓冲天数应为 300 天 (CR-004)', () {
      // CR-004: historyDays 从 100 调整为 300
      expect(BattleConfig.defaultHistoryDays, equals(300));
    });

    test('历史缓冲天数类型应为 int', () {
      expect(BattleConfig.defaultHistoryDays, isA<int>());
    });
  });
}
