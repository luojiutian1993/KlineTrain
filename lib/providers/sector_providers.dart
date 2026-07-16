import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/services/sector_service.dart';
import '../data/models/hot_sector_model.dart';
import '../features/sector/tushare_api_service.dart';

// ==================== 常量定义 ====================

enum PeriodType {
  near1m('near_1m', '近1月'),
  near3m('near_3m', '近3月'),
  near6m('near_6m', '近6月'),
  near1y('near_1y', '近1年'),
  custom('custom', '自定义');

  final String value;
  final String label;

  const PeriodType(this.value, this.label);

  static PeriodType fromValue(String value) {
    return PeriodType.values.firstWhere(
      (p) => p.value == value,
      orElse: () => PeriodType.near1m,
    );
  }
}

const _periodKey = 'sector_period_type';

// ==================== Providers ====================

final sectorPeriodProvider =
    StateNotifierProvider<SectorPeriodNotifier, PeriodType>((ref) {
  return SectorPeriodNotifier();
});

class SectorPeriodNotifier extends StateNotifier<PeriodType> {
  SectorPeriodNotifier() : super(PeriodType.near1m) {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_periodKey);
      if (value != null) {
        state = PeriodType.fromValue(value);
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> setPeriod(PeriodType period) async {
    state = period;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_periodKey, period.value);
    } catch (e) {
      // ignore
    }
  }
}

final customPeriodRangeProvider =
    StateProvider<SectorDateRange?>((ref) => null);

class SectorDateRange {
  final DateTime start;
  final DateTime end;

  SectorDateRange({required this.start, required this.end});

  String get label {
    final startStr =
        '${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final endStr =
        '${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
    return '$startStr ~ $endStr';
  }
}

/// ==================== 新 API 相关 Providers ====================

final tushareApiServiceProvider = Provider<TushareApiService>((ref) {
  return TushareApiService();
});

final selectedDateProvider = StateProvider<String>((ref) {
  return '2026-07-10';
});

final enableMa200FilterProvider = StateProvider<bool>((ref) => true);
final includeConceptProvider = StateProvider<bool>((ref) => false);
final turnGapProvider = StateProvider<int>((ref) => 5);
final selectedPeriodProvider = StateProvider<int>((ref) => 1);

final hotSectorsApiProvider =
    FutureProvider.family<HotSectorsResponse, String>((ref, targetDate) async {
  final service = ref.watch(tushareApiServiceProvider);
  final ma200Filter = ref.watch(enableMa200FilterProvider);
  final includeConcept = ref.watch(includeConceptProvider);
  final turnGap = ref.watch(turnGapProvider);

  return service.fetchHotSectors(
    targetDate: targetDate,
    turnGap: turnGap,
    enableMa200Filter: ma200Filter,
    includeConcept: includeConcept,
  );
});

final hotSectorsBatchProvider =
    FutureProvider.family<HotSectorsResponse, (String, int)>(
        (ref, params) async {
  final (targetDate, days) = params;
  final service = ref.watch(tushareApiServiceProvider);
  final ma200Filter = ref.watch(enableMa200FilterProvider);
  final includeConcept = ref.watch(includeConceptProvider);
  final turnGap = ref.watch(turnGapProvider);

  return service.fetchHotSectorsBatch(
    targetDate: targetDate,
    days: days,
    turnGap: turnGap,
    enableMa200Filter: ma200Filter,
    includeConcept: includeConcept,
  );
});

final tradingDaysProvider =
    FutureProvider.family<TradingDaysResponse, String>((ref, endDate) async {
  final service = ref.watch(tushareApiServiceProvider);
  return service.fetchTradingDays(endDate: endDate, count: 66);
});

/// ==================== 原有 Mock Providers（保留兼容） ====================

final sectorServiceProvider = Provider<MockSectorService>((ref) {
  return MockSectorService();
});

final hotSectorsProvider =
    FutureProvider.family<List<SectorService>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getHotSectors(periodType, limit: 10);
});

final allSectorsProvider =
    FutureProvider.family<List<SectorService>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getAllSectors(limit: 50);
});

final hotStocksProvider =
    FutureProvider.family<List<HotStock>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getHotStocks(periodType, limit: 30);
});

final sectorDetailProvider =
    FutureProvider.family<SectorService?, (String, String)>(
        (ref, params) async {
  final (sectorName, periodType) = params;
  final service = ref.watch(sectorServiceProvider);
  return service.getSectorDetail(sectorName, periodType);
});
