// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:kline_trainer/data/database/daos/holiday_dao.dart';

/// 中国农历节假日计算辅助类
/// 使用已知的农历节日数据库进行简化计算
class LunarHolidayCalculator {
  /// 春节日期数据库（2000-2030年）
  /// 格式：year -> (month, day)
  static final Map<int, (int, int)> _springFestivalDates = {
    2000: (2, 5),
    2001: (1, 24),
    2002: (2, 12),
    2003: (2, 1),
    2004: (1, 22),
    2005: (2, 9),
    2006: (1, 29),
    2007: (2, 18),
    2008: (2, 7),
    2009: (1, 26),
    2010: (2, 14),
    2011: (2, 3),
    2012: (1, 23),
    2013: (2, 10),
    2014: (1, 31),
    2015: (2, 19),
    2016: (2, 8),
    2017: (1, 28),
    2018: (2, 16),
    2019: (2, 5),
    2020: (1, 25),
    2021: (2, 12),
    2022: (2, 1),
    2023: (1, 22),
    2024: (2, 10),
    2025: (1, 29),
    2026: (2, 17),
    2027: (2, 6),
    2028: (1, 26),
    2029: (2, 13),
    2030: (2, 3),
  };

  /// 端午节日期数据库（2000-2030年）
  static final Map<int, (int, int)> _dragonBoatDates = {
    2000: (6, 6),
    2001: (6, 25),
    2002: (6, 15),
    2003: (6, 4),
    2004: (6, 22),
    2005: (6, 11),
    2006: (5, 31),
    2007: (6, 19),
    2008: (6, 8),
    2009: (5, 28),
    2010: (6, 16),
    2011: (6, 6),
    2012: (6, 23),
    2013: (6, 12),
    2014: (6, 2),
    2015: (6, 20),
    2016: (6, 9),
    2017: (5, 30),
    2018: (6, 18),
    2019: (6, 7),
    2020: (6, 25),
    2021: (6, 14),
    2022: (6, 3),
    2023: (6, 22),
    2024: (6, 10),
    2025: (5, 31),
    2026: (6, 19),
    2027: (6, 8),
    2028: (5, 28),
    2029: (6, 15),
    2030: (6, 4),
  };

  /// 中秋节日期数据库（2000-2030年）
  static final Map<int, (int, int)> _midAutumnDates = {
    2000: (10, 12),
    2001: (9, 30),
    2002: (9, 21),
    2003: (10, 11),
    2004: (9, 28),
    2005: (9, 18),
    2006: (10, 7),
    2007: (9, 25),
    2008: (10, 14),
    2009: (10, 3),
    2010: (9, 22),
    2011: (9, 12),
    2012: (9, 30),
    2013: (9, 19),
    2014: (9, 8),
    2015: (9, 27),
    2016: (9, 15),
    2017: (10, 4),
    2018: (9, 24),
    2019: (9, 13),
    2020: (10, 1),
    2021: (9, 21),
    2022: (9, 10),
    2023: (9, 29),
    2024: (9, 17),
    2025: (10, 6),
    2026: (9, 25),
    2027: (9, 15),
    2028: (10, 3),
    2029: (9, 22),
    2030: (9, 12),
  };

  /// 获取春节日期
  static DateTime? getSpringFestivalDate(int year) {
    final date = _springFestivalDates[year];
    if (date != null) {
      return DateTime(year, date.$1, date.$2);
    }
    return null;
  }

  /// 获取端午节日期
  static DateTime? getDragonBoatDate(int year) {
    final date = _dragonBoatDates[year];
    if (date != null) {
      return DateTime(year, date.$1, date.$2);
    }
    return null;
  }

  /// 获取中秋节日期
  static DateTime? getMidAutumnDate(int year) {
    final date = _midAutumnDates[year];
    if (date != null) {
      return DateTime(year, date.$1, date.$2);
    }
    return null;
  }
}

class HolidayInitializer {
  final HolidayDao _holidayDao;

  /// K线数据库起始年份
  static const int klineDataStartYear = 2000;

  HolidayInitializer(this._holidayDao);

  /// 初始化节假日数据（2000年至今）
  Future<void> initializeHolidays() async {
    final currentYear = DateTime.now().year;

    // 从2000年到明年，覆盖K线数据范围
    for (int year = klineDataStartYear; year <= currentYear + 1; year++) {
      await _initializeYearHolidays(year);
    }

    print('✅ [HolidayInitializer] 节假日数据初始化完成 (2000-$currentYear)');
  }

  Future<void> _initializeYearHolidays(int year) async {
    // 阳历节假日
    await _generateNewYearHoliday(year); // 元旦
    await _generateLaborDayHoliday(year); // 劳动节
    await _generateQingmingHoliday(year); // 清明节
    await _generateNationalDayHoliday(year); // 国庆节

    // 农历节假日
    await _generateSpringFestivalHoliday(year); // 春节
    await _generateDragonBoatFestivalHoliday(year); // 端午节
    await _generateMidAutumnFestivalHoliday(year); // 中秋节
  }

  /// 元旦 - 1月1日
  Future<void> _generateNewYearHoliday(int year) async {
    await _holidayDao.insertHoliday(
      DateTime(year, 1, 1),
      true,
      '元旦',
    );
  }

  /// 劳动节 - 5月1日-3日
  Future<void> _generateLaborDayHoliday(int year) async {
    for (int day = 1; day <= 3; day++) {
      await _holidayDao.insertHoliday(
        DateTime(year, 5, day),
        true,
        '劳动节',
      );
    }
  }

  /// 清明节 - 4月4日-6日
  Future<void> _generateQingmingHoliday(int year) async {
    for (int day = 4; day <= 6; day++) {
      await _holidayDao.insertHoliday(
        DateTime(year, 4, day),
        true,
        '清明节',
      );
    }
  }

  /// 国庆节 - 10月1日-7日
  Future<void> _generateNationalDayHoliday(int year) async {
    for (int day = 1; day <= 7; day++) {
      await _holidayDao.insertHoliday(
        DateTime(year, 10, day),
        true,
        '国庆节',
      );
    }
  }

  /// 春节 - 农历正月初一，放假7天
  Future<void> _generateSpringFestivalHoliday(int year) async {
    final springFestivalDate = LunarHolidayCalculator.getSpringFestivalDate(year);
    if (springFestivalDate != null) {
      // 春节放假7天（正月初一至正月初七）
      for (int i = 0; i < 7; i++) {
        final holidayDate = springFestivalDate.add(Duration(days: i));
        await _holidayDao.insertHoliday(
          holidayDate,
          true,
          '春节',
        );
      }
    }
  }

  /// 端午节 - 农历五月初五，放假3天
  Future<void> _generateDragonBoatFestivalHoliday(int year) async {
    final dragonBoatDate = LunarHolidayCalculator.getDragonBoatDate(year);
    if (dragonBoatDate != null) {
      for (int i = 0; i < 3; i++) {
        final holidayDate = dragonBoatDate.add(Duration(days: i));
        await _holidayDao.insertHoliday(
          holidayDate,
          true,
          '端午节',
        );
      }
    }
  }

  /// 中秋节 - 农历八月十五，放假3天
  Future<void> _generateMidAutumnFestivalHoliday(int year) async {
    final midAutumnDate = LunarHolidayCalculator.getMidAutumnDate(year);
    if (midAutumnDate != null) {
      for (int i = 0; i < 3; i++) {
        final holidayDate = midAutumnDate.add(Duration(days: i));
        await _holidayDao.insertHoliday(
          holidayDate,
          true,
          '中秋节',
        );
      }
    }
  }
}
