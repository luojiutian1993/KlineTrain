import 'package:flutter_test/flutter_test.dart';
import '../../../lib/shared/constants/app_constants.dart';

void main() {
  group('KlineTimeframe', () {
    test('should have exactly 5 values', () {
      expect(KlineTimeframe.values.length, 5);
    });

    test('day should have correct label and value', () {
      expect(KlineTimeframe.day.label, '日');
      expect(KlineTimeframe.day.value, 'day');
      expect(KlineTimeframe.day.xAxisFormat, 'yyyy-MM-dd');
    });

    test('week should have correct label and value', () {
      expect(KlineTimeframe.week.label, '周');
      expect(KlineTimeframe.week.value, 'week');
      expect(KlineTimeframe.week.xAxisFormat, "yyyy-'W'ww");
    });

    test('month should have correct label and value', () {
      expect(KlineTimeframe.month.label, '月');
      expect(KlineTimeframe.month.value, 'month');
      expect(KlineTimeframe.month.xAxisFormat, 'yyyy-MM');
    });

    test('quarter should have correct label and value', () {
      expect(KlineTimeframe.quarter.label, '季');
      expect(KlineTimeframe.quarter.value, 'quarter');
      expect(KlineTimeframe.quarter.xAxisFormat, 'yyyy-Qn');
    });

    test('year should have correct label and value', () {
      expect(KlineTimeframe.year.label, '年');
      expect(KlineTimeframe.year.value, 'year');
      expect(KlineTimeframe.year.xAxisFormat, 'yyyy');
    });

    group('getXAxisLabel', () {
      test('should return correct format for day', () {
        final date = DateTime(2024, 12, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.day, date),
            '2024-12-15');
      });

      test('should return correct format for week', () {
        final date = DateTime(2024, 12, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.week, date),
            '2024-W50');
      });

      test('should return correct format for month', () {
        final date = DateTime(2024, 12, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.month, date),
            '2024-12');
      });

      test('should return correct format for quarter', () {
        final date = DateTime(2024, 12, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.quarter, date),
            '2024-Q4');

        final dateQ1 = DateTime(2024, 2, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.quarter, dateQ1),
            '2024-Q1');
      });

      test('should return correct format for year', () {
        final date = DateTime(2024, 12, 15);
        expect(KlineTimeframe.getXAxisLabel(KlineTimeframe.year, date), '2024');
      });
    });
  });
}
