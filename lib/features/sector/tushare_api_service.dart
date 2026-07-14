import 'package:dio/dio.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

class TushareApiService {
  final Dio _dio;

  TushareApiService({Dio? dio}) : _dio = dio ?? _createDio();

  static Dio _createDio() {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
  }

  Future<HotSectorsResponse> fetchHotSectors({
    required String targetDate,
    int turnGap = 5,
    bool enableMa200Filter = true,
    bool includeConcept = false,
  }) async {
    try {
      logService.debug(
          '[TushareApiService] fetchHotSectors: $targetDate, turnGap=$turnGap');

      final response = await _dio.post(
        'http://localhost:8000/api/sectors/hot',
        data: {
          'target_date': targetDate,
          'turn_gap': turnGap,
          'enable_ma200_filter': enableMa200Filter,
          'include_concept': includeConcept,
        },
      );

      logService.debug(
          '[TushareApiService] fetchHotSectors success: ${response.data}');

      final data = response.data as Map<String, dynamic>;
      if (data['data'] != null) {
        final sectorsData = data['data'] as Map<String, dynamic>;
        if (sectorsData['hot_sectors'] != null) {
          final hotSectors = sectorsData['hot_sectors'] as List<dynamic>;
          for (var sector in hotSectors) {
            final s = sector as Map<String, dynamic>;
            if (s['rps_values'] != null) {
              final rps = s['rps_values'] as Map<dynamic, dynamic>;
              final newRps = <String, double>{};
              for (var entry in rps.entries) {
                newRps[entry.key.toString()] = (entry.value as num).toDouble();
              }
              s['rps_values'] = newRps;
            }
          }
        }
      }

      return HotSectorsResponse.fromJson(data);
    } catch (e) {
      logService.error('[TushareApiService] fetchHotSectors error: $e');
      return HotSectorsResponse(success: false, error: e.toString());
    }
  }

  Future<TradingDaysResponse> fetchTradingDays({
    required String endDate,
    int count = 66,
  }) async {
    try {
      logService.debug('[TushareApiService] fetchTradingDays: $endDate');

      final response = await _dio.get(
        'http://localhost:8000/api/trading_days',
        queryParameters: {
          'end_date': endDate,
          'count': count,
        },
      );

      return TradingDaysResponse.fromJson(response.data);
    } catch (e) {
      logService.error('[TushareApiService] fetchTradingDays error: $e');
      return TradingDaysResponse(success: false, error: e.toString());
    }
  }
}
