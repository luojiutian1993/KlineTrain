import 'package:dio/dio.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

class TushareApiService {
  final Dio _dio;

  TushareApiService({Dio? dio}) : _dio = dio ?? _createDio();

  static Dio _createDio() {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 180),
        receiveTimeout: const Duration(seconds: 180),
        sendTimeout: const Duration(seconds: 180),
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
        'http://192.168.31.107:8000/api/sectors/hot',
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

  Future<HotSectorsResponse> fetchHotSectorsBatch({
    required String targetDate,
    int days = 7,
    int turnGap = 5,
    bool enableMa200Filter = true,
    bool includeConcept = false,
  }) async {
    try {
      logService.debug(
          '[TushareApiService] fetchHotSectorsBatch: $targetDate, days=$days');

      final response = await _dio.post(
        'http://192.168.31.107:8000/api/sectors/hot/batch',
        data: {
          'target_date': targetDate,
          'days': days,
          'turn_gap': turnGap,
          'enable_ma200_filter': enableMa200Filter,
          'include_concept': includeConcept,
        },
      );

      final data = response.data as Map<String, dynamic>;
      return HotSectorsResponse.fromJson(data);
    } catch (e) {
      logService.error('[TushareApiService] fetchHotSectorsBatch error: $e');
      return HotSectorsResponse(success: false, error: e.toString());
    }
  }
}
