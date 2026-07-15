import 'package:freezed_annotation/freezed_annotation.dart';

part 'hot_sector_model.freezed.dart';
part 'hot_sector_model.g.dart';

@freezed
class HotSectorModel with _$HotSectorModel {
  const factory HotSectorModel({
    required String code,
    required String name,
    @JsonKey(name: 'stock_count') required int stockCount,
    @JsonKey(name: 'today_return') required double todayReturn,
    @JsonKey(name: 'rps_values') required Map<String, double?> rpsValues,
    @JsonKey(name: 'is_breakout') required bool isBreakout,
    @JsonKey(name: 'breakout_days_ago') required int breakoutDaysAgo,
    @JsonKey(name: 'top_stocks') required List<HotSectorStock> topStocks,
    @JsonKey(name: 'first_date') String? firstDate,
    @JsonKey(name: 'last_date') String? lastDate,
    @JsonKey(name: 'occurrences') int? occurrences,
  }) = _HotSectorModel;

  factory HotSectorModel.fromJson(Map<String, dynamic> json) =>
      _$HotSectorModelFromJson(json);
}

@freezed
class HotSectorStock with _$HotSectorStock {
  const factory HotSectorStock({
    @JsonKey(name: 'ts_code') required String tsCode,
    required String name,
    @JsonKey(name: 'return') required double returnRate,
  }) = _HotSectorStock;

  factory HotSectorStock.fromJson(Map<String, dynamic> json) =>
      _$HotSectorStockFromJson(json);
}

@freezed
class HotSectorsResponse with _$HotSectorsResponse {
  const factory HotSectorsResponse({
    required bool success,
    HotSectorsData? data,
    String? error,
  }) = _HotSectorsResponse;

  factory HotSectorsResponse.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsResponseFromJson(json);
}

@freezed
class HotSectorsData with _$HotSectorsData {
  const factory HotSectorsData({
    @JsonKey(name: 'target_date') required String targetDate,
    @JsonKey(name: 'hot_sectors') required List<HotSectorModel> hotSectors,
    @JsonKey(name: 'exited_sectors') required List<String> exitedSectors,
    @JsonKey(name: 'total_sectors_analyzed') required int totalSectorsAnalyzed,
    @JsonKey(name: 'days') int? days,
    @JsonKey(name: 'searched_dates') List<String>? searchedDates,
  }) = _HotSectorsData;

  factory HotSectorsData.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsDataFromJson(json);
}

@freezed
class TradingDaysResponse with _$TradingDaysResponse {
  const factory TradingDaysResponse({
    required bool success,
    List<String>? data,
    String? error,
  }) = _TradingDaysResponse;

  factory TradingDaysResponse.fromJson(Map<String, dynamic> json) =>
      _$TradingDaysResponseFromJson(json);
}

@freezed
class HotSectorsParams with _$HotSectorsParams {
  const factory HotSectorsParams({
    required String targetDate,
    @Default(5) int turnGap,
    @Default(true) bool enableMa200Filter,
    @Default(false) bool includeConcept,
  }) = _HotSectorsParams;

  factory HotSectorsParams.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsParamsFromJson(json);
}

@freezed
class HotSectorsBatchParams with _$HotSectorsBatchParams {
  const factory HotSectorsBatchParams({
    required String targetDate,
    @Default(7) int days,
    @Default(5) int turnGap,
    @Default(true) bool enableMa200Filter,
    @Default(false) bool includeConcept,
  }) = _HotSectorsBatchParams;

  factory HotSectorsBatchParams.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsBatchParamsFromJson(json);
}
