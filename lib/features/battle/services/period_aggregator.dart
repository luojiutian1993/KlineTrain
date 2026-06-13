import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';

class PeriodAggregator {
  static List<KlineModel> aggregate(List<KlineModel> dailyData, KlineTimeframe timeframe) {
    if (dailyData.isEmpty) return [];
    
    switch (timeframe) {
      case KlineTimeframe.day:
        return dailyData;
      case KlineTimeframe.week:
        return _aggregateByWeek(dailyData);
      case KlineTimeframe.month:
        return _aggregateByMonth(dailyData);
      case KlineTimeframe.quarter:
        return _aggregateByQuarter(dailyData);
      case KlineTimeframe.year:
        return _aggregateByYear(dailyData);
    }
  }

  static List<KlineModel> _aggregateByWeek(List<KlineModel> dailyData) {
    final List<KlineModel> result = [];
    
    if (dailyData.isEmpty) return result;

    int currentWeekStart = _getWeekNumber(dailyData.first.dateTime);
    double weekOpen = dailyData.first.open;
    double weekHigh = dailyData.first.high;
    double weekLow = dailyData.first.low;
    double weekClose = dailyData.first.close;
    double weekVolume = dailyData.first.volume;
    double weekTurnover = dailyData.first.turnover;

    for (int i = 1; i < dailyData.length; i++) {
      final day = dailyData[i];
      final weekNum = _getWeekNumber(day.dateTime);
      
      if (weekNum != currentWeekStart) {
        result.add(_createAggregatedKline(
          dailyData.first.symbol,
          dailyData[i - 1].dateTime,
          weekOpen,
          weekHigh,
          weekLow,
          weekClose,
          weekVolume,
          weekTurnover,
        ));
        
        currentWeekStart = weekNum;
        weekOpen = day.open;
        weekHigh = day.high;
        weekLow = day.low;
        weekClose = day.close;
        weekVolume = day.volume;
        weekTurnover = day.turnover;
      } else {
        weekHigh = weekHigh > day.high ? weekHigh : day.high;
        weekLow = weekLow < day.low ? weekLow : day.low;
        weekClose = day.close;
        weekVolume += day.volume;
        weekTurnover += day.turnover;
      }
    }

    result.add(_createAggregatedKline(
      dailyData.first.symbol,
      dailyData.last.dateTime,
      weekOpen,
      weekHigh,
      weekLow,
      weekClose,
      weekVolume,
      weekTurnover,
    ));

    return result;
  }

  static List<KlineModel> _aggregateByMonth(List<KlineModel> dailyData) {
    final List<KlineModel> result = [];
    
    if (dailyData.isEmpty) return result;

    int currentMonth = dailyData.first.dateTime.month;
    int currentYear = dailyData.first.dateTime.year;
    double monthOpen = dailyData.first.open;
    double monthHigh = dailyData.first.high;
    double monthLow = dailyData.first.low;
    double monthClose = dailyData.first.close;
    double monthVolume = dailyData.first.volume;
    double monthTurnover = dailyData.first.turnover;

    for (int i = 1; i < dailyData.length; i++) {
      final day = dailyData[i];
      if (day.dateTime.month != currentMonth || day.dateTime.year != currentYear) {
        result.add(_createAggregatedKline(
          dailyData.first.symbol,
          dailyData[i - 1].dateTime,
          monthOpen,
          monthHigh,
          monthLow,
          monthClose,
          monthVolume,
          monthTurnover,
        ));
        
        currentMonth = day.dateTime.month;
        currentYear = day.dateTime.year;
        monthOpen = day.open;
        monthHigh = day.high;
        monthLow = day.low;
        monthClose = day.close;
        monthVolume = day.volume;
        monthTurnover = day.turnover;
      } else {
        monthHigh = monthHigh > day.high ? monthHigh : day.high;
        monthLow = monthLow < day.low ? monthLow : day.low;
        monthClose = day.close;
        monthVolume += day.volume;
        monthTurnover += day.turnover;
      }
    }

    result.add(_createAggregatedKline(
      dailyData.first.symbol,
      dailyData.last.dateTime,
      monthOpen,
      monthHigh,
      monthLow,
      monthClose,
      monthVolume,
      monthTurnover,
    ));

    return result;
  }

  static List<KlineModel> _aggregateByQuarter(List<KlineModel> dailyData) {
    final List<KlineModel> result = [];
    
    if (dailyData.isEmpty) return result;

    int currentQuarter = _getQuarter(dailyData.first.dateTime);
    int currentYear = dailyData.first.dateTime.year;
    double quarterOpen = dailyData.first.open;
    double quarterHigh = dailyData.first.high;
    double quarterLow = dailyData.first.low;
    double quarterClose = dailyData.first.close;
    double quarterVolume = dailyData.first.volume;
    double quarterTurnover = dailyData.first.turnover;

    for (int i = 1; i < dailyData.length; i++) {
      final day = dailyData[i];
      final quarter = _getQuarter(day.dateTime);
      if (quarter != currentQuarter || day.dateTime.year != currentYear) {
        result.add(_createAggregatedKline(
          dailyData.first.symbol,
          dailyData[i - 1].dateTime,
          quarterOpen,
          quarterHigh,
          quarterLow,
          quarterClose,
          quarterVolume,
          quarterTurnover,
        ));
        
        currentQuarter = quarter;
        currentYear = day.dateTime.year;
        quarterOpen = day.open;
        quarterHigh = day.high;
        quarterLow = day.low;
        quarterClose = day.close;
        quarterVolume = day.volume;
        quarterTurnover = day.turnover;
      } else {
        quarterHigh = quarterHigh > day.high ? quarterHigh : day.high;
        quarterLow = quarterLow < day.low ? quarterLow : day.low;
        quarterClose = day.close;
        quarterVolume += day.volume;
        quarterTurnover += day.turnover;
      }
    }

    result.add(_createAggregatedKline(
      dailyData.first.symbol,
      dailyData.last.dateTime,
      quarterOpen,
      quarterHigh,
      quarterLow,
      quarterClose,
      quarterVolume,
      quarterTurnover,
    ));

    return result;
  }

  static List<KlineModel> _aggregateByYear(List<KlineModel> dailyData) {
    final List<KlineModel> result = [];
    
    if (dailyData.isEmpty) return result;

    int currentYear = dailyData.first.dateTime.year;
    double yearOpen = dailyData.first.open;
    double yearHigh = dailyData.first.high;
    double yearLow = dailyData.first.low;
    double yearClose = dailyData.first.close;
    double yearVolume = dailyData.first.volume;
    double yearTurnover = dailyData.first.turnover;

    for (int i = 1; i < dailyData.length; i++) {
      final day = dailyData[i];
      if (day.dateTime.year != currentYear) {
        result.add(_createAggregatedKline(
          dailyData.first.symbol,
          dailyData[i - 1].dateTime,
          yearOpen,
          yearHigh,
          yearLow,
          yearClose,
          yearVolume,
          yearTurnover,
        ));
        
        currentYear = day.dateTime.year;
        yearOpen = day.open;
        yearHigh = day.high;
        yearLow = day.low;
        yearClose = day.close;
        yearVolume = day.volume;
        yearTurnover = day.turnover;
      } else {
        yearHigh = yearHigh > day.high ? yearHigh : day.high;
        yearLow = yearLow < day.low ? yearLow : day.low;
        yearClose = day.close;
        yearVolume += day.volume;
        yearTurnover += day.turnover;
      }
    }

    result.add(_createAggregatedKline(
      dailyData.first.symbol,
      dailyData.last.dateTime,
      yearOpen,
      yearHigh,
      yearLow,
      yearClose,
      yearVolume,
      yearTurnover,
    ));

    return result;
  }

  static int _getWeekNumber(DateTime date) {
    final jan1 = DateTime(date.year, 1, 1);
    final dayOfWeek = jan1.weekday;
    final firstMonday = dayOfWeek <= DateTime.monday
        ? jan1
        : jan1.add(Duration(days: DateTime.monday - dayOfWeek + 7));
    
    if (date.isBefore(firstMonday)) {
      return _getWeekNumber(DateTime(date.year - 1, 12, 31));
    }
    
    return ((date.difference(firstMonday).inDays) ~/ 7) + 1;
  }

  static int _getQuarter(DateTime date) {
    return ((date.month - 1) ~/ 3) + 1;
  }

  static KlineModel _createAggregatedKline(
    String symbol,
    DateTime dateTime,
    double open,
    double high,
    double low,
    double close,
    double volume,
    double turnover,
  ) {
    return KlineModel(
      symbol: symbol,
      timestamp: dateTime.millisecondsSinceEpoch,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
      turnover: turnover,
    );
  }
}