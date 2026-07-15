// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'hot_sector_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$HotSectorModelImpl _$$HotSectorModelImplFromJson(Map<String, dynamic> json) =>
    _$HotSectorModelImpl(
      code: json['code'] as String,
      name: json['name'] as String,
      stockCount: (json['stock_count'] as num).toInt(),
      todayReturn: (json['today_return'] as num).toDouble(),
      rpsValues: (json['rps_values'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(k, (e as num?)?.toDouble()),
      ),
      isBreakout: json['is_breakout'] as bool,
      breakoutDaysAgo: (json['breakout_days_ago'] as num).toInt(),
      topStocks: (json['top_stocks'] as List<dynamic>)
          .map((e) => HotSectorStock.fromJson(e as Map<String, dynamic>))
          .toList(),
      firstDate: json['first_date'] as String?,
      lastDate: json['last_date'] as String?,
      occurrences: (json['occurrences'] as num?)?.toInt(),
    );

Map<String, dynamic> _$$HotSectorModelImplToJson(
        _$HotSectorModelImpl instance) =>
    <String, dynamic>{
      'code': instance.code,
      'name': instance.name,
      'stock_count': instance.stockCount,
      'today_return': instance.todayReturn,
      'rps_values': instance.rpsValues,
      'is_breakout': instance.isBreakout,
      'breakout_days_ago': instance.breakoutDaysAgo,
      'top_stocks': instance.topStocks,
      'first_date': instance.firstDate,
      'last_date': instance.lastDate,
      'occurrences': instance.occurrences,
    };

_$HotSectorStockImpl _$$HotSectorStockImplFromJson(Map<String, dynamic> json) =>
    _$HotSectorStockImpl(
      tsCode: json['ts_code'] as String,
      name: json['name'] as String,
      returnRate: (json['return'] as num).toDouble(),
    );

Map<String, dynamic> _$$HotSectorStockImplToJson(
        _$HotSectorStockImpl instance) =>
    <String, dynamic>{
      'ts_code': instance.tsCode,
      'name': instance.name,
      'return': instance.returnRate,
    };

_$HotSectorsResponseImpl _$$HotSectorsResponseImplFromJson(
        Map<String, dynamic> json) =>
    _$HotSectorsResponseImpl(
      success: json['success'] as bool,
      data: json['data'] == null
          ? null
          : HotSectorsData.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] as String?,
    );

Map<String, dynamic> _$$HotSectorsResponseImplToJson(
        _$HotSectorsResponseImpl instance) =>
    <String, dynamic>{
      'success': instance.success,
      'data': instance.data,
      'error': instance.error,
    };

_$HotSectorsDataImpl _$$HotSectorsDataImplFromJson(Map<String, dynamic> json) =>
    _$HotSectorsDataImpl(
      targetDate: json['target_date'] as String,
      hotSectors: (json['hot_sectors'] as List<dynamic>)
          .map((e) => HotSectorModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      exitedSectors: (json['exited_sectors'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      totalSectorsAnalyzed: (json['total_sectors_analyzed'] as num).toInt(),
      days: (json['days'] as num?)?.toInt(),
      searchedDates: (json['searched_dates'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
    );

Map<String, dynamic> _$$HotSectorsDataImplToJson(
        _$HotSectorsDataImpl instance) =>
    <String, dynamic>{
      'target_date': instance.targetDate,
      'hot_sectors': instance.hotSectors,
      'exited_sectors': instance.exitedSectors,
      'total_sectors_analyzed': instance.totalSectorsAnalyzed,
      'days': instance.days,
      'searched_dates': instance.searchedDates,
    };

_$TradingDaysResponseImpl _$$TradingDaysResponseImplFromJson(
        Map<String, dynamic> json) =>
    _$TradingDaysResponseImpl(
      success: json['success'] as bool,
      data: (json['data'] as List<dynamic>?)?.map((e) => e as String).toList(),
      error: json['error'] as String?,
    );

Map<String, dynamic> _$$TradingDaysResponseImplToJson(
        _$TradingDaysResponseImpl instance) =>
    <String, dynamic>{
      'success': instance.success,
      'data': instance.data,
      'error': instance.error,
    };

_$HotSectorsParamsImpl _$$HotSectorsParamsImplFromJson(
        Map<String, dynamic> json) =>
    _$HotSectorsParamsImpl(
      targetDate: json['targetDate'] as String,
      turnGap: (json['turnGap'] as num?)?.toInt() ?? 5,
      enableMa200Filter: json['enableMa200Filter'] as bool? ?? true,
      includeConcept: json['includeConcept'] as bool? ?? false,
    );

Map<String, dynamic> _$$HotSectorsParamsImplToJson(
        _$HotSectorsParamsImpl instance) =>
    <String, dynamic>{
      'targetDate': instance.targetDate,
      'turnGap': instance.turnGap,
      'enableMa200Filter': instance.enableMa200Filter,
      'includeConcept': instance.includeConcept,
    };

_$HotSectorsBatchParamsImpl _$$HotSectorsBatchParamsImplFromJson(
        Map<String, dynamic> json) =>
    _$HotSectorsBatchParamsImpl(
      targetDate: json['targetDate'] as String,
      days: (json['days'] as num?)?.toInt() ?? 7,
      turnGap: (json['turnGap'] as num?)?.toInt() ?? 5,
      enableMa200Filter: json['enableMa200Filter'] as bool? ?? true,
      includeConcept: json['includeConcept'] as bool? ?? false,
    );

Map<String, dynamic> _$$HotSectorsBatchParamsImplToJson(
        _$HotSectorsBatchParamsImpl instance) =>
    <String, dynamic>{
      'targetDate': instance.targetDate,
      'days': instance.days,
      'turnGap': instance.turnGap,
      'enableMa200Filter': instance.enableMa200Filter,
      'includeConcept': instance.includeConcept,
    };
