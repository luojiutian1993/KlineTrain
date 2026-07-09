import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/services/sector_service.dart';

// ==================== 常量定义 ====================

/// 周期类型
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

/// SharedPreferences Key
const _periodKey = 'sector_period_type';

// ==================== Providers ====================

/// 当前选中周期 Provider
final sectorPeriodProvider = StateNotifierProvider<SectorPeriodNotifier, PeriodType>((ref) {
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
      // 忽略错误，使用默认值
    }
  }

  Future<void> setPeriod(PeriodType period) async {
    state = period;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_periodKey, period.value);
    } catch (e) {
      // 忽略错误
    }
  }
}

/// 自定义周期范围 Provider
final customPeriodRangeProvider = StateProvider<SectorDateRange?>((ref) => null);

/// 日期范围（避免与 Flutter DateTimeRange 冲突）
class SectorDateRange {
  final DateTime start;
  final DateTime end;

  SectorDateRange({required this.start, required this.end});

  String get label {
    final startStr = '${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final endStr = '${end.month.toString().padLeft(2, '0')}-${end.day.toString().padLeft(2, '0')}';
    return '$startStr ~ $endStr';
  }
}

/// 板块服务 Provider（Mock 实现）
final sectorServiceProvider = Provider<MockSectorService>((ref) {
  return MockSectorService();
});

/// 热门板块列表 Provider
final hotSectorsProvider = FutureProvider.family<List<SectorService>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getHotSectors(periodType, limit: 10);
});

/// 全部板块列表 Provider
final allSectorsProvider = FutureProvider.family<List<SectorService>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getAllSectors(limit: 50);
});

/// 热股榜 Provider
final hotStocksProvider = FutureProvider.family<List<HotStock>, String>((ref, periodType) async {
  final service = ref.watch(sectorServiceProvider);
  return service.getHotStocks(periodType, limit: 30);
});

/// 板块详情 Provider
final sectorDetailProvider = FutureProvider.family<SectorService?, (String, String)>((ref, params) async {
  final (sectorName, periodType) = params;
  final service = ref.watch(sectorServiceProvider);
  return service.getSectorDetail(sectorName, periodType);
});
