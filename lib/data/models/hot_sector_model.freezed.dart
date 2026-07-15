// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'hot_sector_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

HotSectorModel _$HotSectorModelFromJson(Map<String, dynamic> json) {
  return _HotSectorModel.fromJson(json);
}

/// @nodoc
mixin _$HotSectorModel {
  String get code => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  @JsonKey(name: 'stock_count')
  int get stockCount => throw _privateConstructorUsedError;
  @JsonKey(name: 'today_return')
  double get todayReturn => throw _privateConstructorUsedError;
  @JsonKey(name: 'rps_values')
  Map<String, double?> get rpsValues => throw _privateConstructorUsedError;
  @JsonKey(name: 'is_breakout')
  bool get isBreakout => throw _privateConstructorUsedError;
  @JsonKey(name: 'breakout_days_ago')
  int get breakoutDaysAgo => throw _privateConstructorUsedError;
  @JsonKey(name: 'top_stocks')
  List<HotSectorStock> get topStocks => throw _privateConstructorUsedError;
  @JsonKey(name: 'first_date')
  String? get firstDate => throw _privateConstructorUsedError;
  @JsonKey(name: 'last_date')
  String? get lastDate => throw _privateConstructorUsedError;
  @JsonKey(name: 'occurrences')
  int? get occurrences => throw _privateConstructorUsedError;

  /// Serializes this HotSectorModel to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorModelCopyWith<HotSectorModel> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorModelCopyWith<$Res> {
  factory $HotSectorModelCopyWith(
          HotSectorModel value, $Res Function(HotSectorModel) then) =
      _$HotSectorModelCopyWithImpl<$Res, HotSectorModel>;
  @useResult
  $Res call(
      {String code,
      String name,
      @JsonKey(name: 'stock_count') int stockCount,
      @JsonKey(name: 'today_return') double todayReturn,
      @JsonKey(name: 'rps_values') Map<String, double?> rpsValues,
      @JsonKey(name: 'is_breakout') bool isBreakout,
      @JsonKey(name: 'breakout_days_ago') int breakoutDaysAgo,
      @JsonKey(name: 'top_stocks') List<HotSectorStock> topStocks,
      @JsonKey(name: 'first_date') String? firstDate,
      @JsonKey(name: 'last_date') String? lastDate,
      @JsonKey(name: 'occurrences') int? occurrences});
}

/// @nodoc
class _$HotSectorModelCopyWithImpl<$Res, $Val extends HotSectorModel>
    implements $HotSectorModelCopyWith<$Res> {
  _$HotSectorModelCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? name = null,
    Object? stockCount = null,
    Object? todayReturn = null,
    Object? rpsValues = null,
    Object? isBreakout = null,
    Object? breakoutDaysAgo = null,
    Object? topStocks = null,
    Object? firstDate = freezed,
    Object? lastDate = freezed,
    Object? occurrences = freezed,
  }) {
    return _then(_value.copyWith(
      code: null == code
          ? _value.code
          : code // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      stockCount: null == stockCount
          ? _value.stockCount
          : stockCount // ignore: cast_nullable_to_non_nullable
              as int,
      todayReturn: null == todayReturn
          ? _value.todayReturn
          : todayReturn // ignore: cast_nullable_to_non_nullable
              as double,
      rpsValues: null == rpsValues
          ? _value.rpsValues
          : rpsValues // ignore: cast_nullable_to_non_nullable
              as Map<String, double?>,
      isBreakout: null == isBreakout
          ? _value.isBreakout
          : isBreakout // ignore: cast_nullable_to_non_nullable
              as bool,
      breakoutDaysAgo: null == breakoutDaysAgo
          ? _value.breakoutDaysAgo
          : breakoutDaysAgo // ignore: cast_nullable_to_non_nullable
              as int,
      topStocks: null == topStocks
          ? _value.topStocks
          : topStocks // ignore: cast_nullable_to_non_nullable
              as List<HotSectorStock>,
      firstDate: freezed == firstDate
          ? _value.firstDate
          : firstDate // ignore: cast_nullable_to_non_nullable
              as String?,
      lastDate: freezed == lastDate
          ? _value.lastDate
          : lastDate // ignore: cast_nullable_to_non_nullable
              as String?,
      occurrences: freezed == occurrences
          ? _value.occurrences
          : occurrences // ignore: cast_nullable_to_non_nullable
              as int?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$HotSectorModelImplCopyWith<$Res>
    implements $HotSectorModelCopyWith<$Res> {
  factory _$$HotSectorModelImplCopyWith(_$HotSectorModelImpl value,
          $Res Function(_$HotSectorModelImpl) then) =
      __$$HotSectorModelImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String code,
      String name,
      @JsonKey(name: 'stock_count') int stockCount,
      @JsonKey(name: 'today_return') double todayReturn,
      @JsonKey(name: 'rps_values') Map<String, double?> rpsValues,
      @JsonKey(name: 'is_breakout') bool isBreakout,
      @JsonKey(name: 'breakout_days_ago') int breakoutDaysAgo,
      @JsonKey(name: 'top_stocks') List<HotSectorStock> topStocks,
      @JsonKey(name: 'first_date') String? firstDate,
      @JsonKey(name: 'last_date') String? lastDate,
      @JsonKey(name: 'occurrences') int? occurrences});
}

/// @nodoc
class __$$HotSectorModelImplCopyWithImpl<$Res>
    extends _$HotSectorModelCopyWithImpl<$Res, _$HotSectorModelImpl>
    implements _$$HotSectorModelImplCopyWith<$Res> {
  __$$HotSectorModelImplCopyWithImpl(
      _$HotSectorModelImpl _value, $Res Function(_$HotSectorModelImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorModel
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? name = null,
    Object? stockCount = null,
    Object? todayReturn = null,
    Object? rpsValues = null,
    Object? isBreakout = null,
    Object? breakoutDaysAgo = null,
    Object? topStocks = null,
    Object? firstDate = freezed,
    Object? lastDate = freezed,
    Object? occurrences = freezed,
  }) {
    return _then(_$HotSectorModelImpl(
      code: null == code
          ? _value.code
          : code // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      stockCount: null == stockCount
          ? _value.stockCount
          : stockCount // ignore: cast_nullable_to_non_nullable
              as int,
      todayReturn: null == todayReturn
          ? _value.todayReturn
          : todayReturn // ignore: cast_nullable_to_non_nullable
              as double,
      rpsValues: null == rpsValues
          ? _value._rpsValues
          : rpsValues // ignore: cast_nullable_to_non_nullable
              as Map<String, double?>,
      isBreakout: null == isBreakout
          ? _value.isBreakout
          : isBreakout // ignore: cast_nullable_to_non_nullable
              as bool,
      breakoutDaysAgo: null == breakoutDaysAgo
          ? _value.breakoutDaysAgo
          : breakoutDaysAgo // ignore: cast_nullable_to_non_nullable
              as int,
      topStocks: null == topStocks
          ? _value._topStocks
          : topStocks // ignore: cast_nullable_to_non_nullable
              as List<HotSectorStock>,
      firstDate: freezed == firstDate
          ? _value.firstDate
          : firstDate // ignore: cast_nullable_to_non_nullable
              as String?,
      lastDate: freezed == lastDate
          ? _value.lastDate
          : lastDate // ignore: cast_nullable_to_non_nullable
              as String?,
      occurrences: freezed == occurrences
          ? _value.occurrences
          : occurrences // ignore: cast_nullable_to_non_nullable
              as int?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorModelImpl implements _HotSectorModel {
  const _$HotSectorModelImpl(
      {required this.code,
      required this.name,
      @JsonKey(name: 'stock_count') required this.stockCount,
      @JsonKey(name: 'today_return') required this.todayReturn,
      @JsonKey(name: 'rps_values')
      required final Map<String, double?> rpsValues,
      @JsonKey(name: 'is_breakout') required this.isBreakout,
      @JsonKey(name: 'breakout_days_ago') required this.breakoutDaysAgo,
      @JsonKey(name: 'top_stocks')
      required final List<HotSectorStock> topStocks,
      @JsonKey(name: 'first_date') this.firstDate,
      @JsonKey(name: 'last_date') this.lastDate,
      @JsonKey(name: 'occurrences') this.occurrences})
      : _rpsValues = rpsValues,
        _topStocks = topStocks;

  factory _$HotSectorModelImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorModelImplFromJson(json);

  @override
  final String code;
  @override
  final String name;
  @override
  @JsonKey(name: 'stock_count')
  final int stockCount;
  @override
  @JsonKey(name: 'today_return')
  final double todayReturn;
  final Map<String, double?> _rpsValues;
  @override
  @JsonKey(name: 'rps_values')
  Map<String, double?> get rpsValues {
    if (_rpsValues is EqualUnmodifiableMapView) return _rpsValues;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_rpsValues);
  }

  @override
  @JsonKey(name: 'is_breakout')
  final bool isBreakout;
  @override
  @JsonKey(name: 'breakout_days_ago')
  final int breakoutDaysAgo;
  final List<HotSectorStock> _topStocks;
  @override
  @JsonKey(name: 'top_stocks')
  List<HotSectorStock> get topStocks {
    if (_topStocks is EqualUnmodifiableListView) return _topStocks;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_topStocks);
  }

  @override
  @JsonKey(name: 'first_date')
  final String? firstDate;
  @override
  @JsonKey(name: 'last_date')
  final String? lastDate;
  @override
  @JsonKey(name: 'occurrences')
  final int? occurrences;

  @override
  String toString() {
    return 'HotSectorModel(code: $code, name: $name, stockCount: $stockCount, todayReturn: $todayReturn, rpsValues: $rpsValues, isBreakout: $isBreakout, breakoutDaysAgo: $breakoutDaysAgo, topStocks: $topStocks, firstDate: $firstDate, lastDate: $lastDate, occurrences: $occurrences)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorModelImpl &&
            (identical(other.code, code) || other.code == code) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.stockCount, stockCount) ||
                other.stockCount == stockCount) &&
            (identical(other.todayReturn, todayReturn) ||
                other.todayReturn == todayReturn) &&
            const DeepCollectionEquality()
                .equals(other._rpsValues, _rpsValues) &&
            (identical(other.isBreakout, isBreakout) ||
                other.isBreakout == isBreakout) &&
            (identical(other.breakoutDaysAgo, breakoutDaysAgo) ||
                other.breakoutDaysAgo == breakoutDaysAgo) &&
            const DeepCollectionEquality()
                .equals(other._topStocks, _topStocks) &&
            (identical(other.firstDate, firstDate) ||
                other.firstDate == firstDate) &&
            (identical(other.lastDate, lastDate) ||
                other.lastDate == lastDate) &&
            (identical(other.occurrences, occurrences) ||
                other.occurrences == occurrences));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      code,
      name,
      stockCount,
      todayReturn,
      const DeepCollectionEquality().hash(_rpsValues),
      isBreakout,
      breakoutDaysAgo,
      const DeepCollectionEquality().hash(_topStocks),
      firstDate,
      lastDate,
      occurrences);

  /// Create a copy of HotSectorModel
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorModelImplCopyWith<_$HotSectorModelImpl> get copyWith =>
      __$$HotSectorModelImplCopyWithImpl<_$HotSectorModelImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorModelImplToJson(
      this,
    );
  }
}

abstract class _HotSectorModel implements HotSectorModel {
  const factory _HotSectorModel(
      {required final String code,
      required final String name,
      @JsonKey(name: 'stock_count') required final int stockCount,
      @JsonKey(name: 'today_return') required final double todayReturn,
      @JsonKey(name: 'rps_values')
      required final Map<String, double?> rpsValues,
      @JsonKey(name: 'is_breakout') required final bool isBreakout,
      @JsonKey(name: 'breakout_days_ago') required final int breakoutDaysAgo,
      @JsonKey(name: 'top_stocks')
      required final List<HotSectorStock> topStocks,
      @JsonKey(name: 'first_date') final String? firstDate,
      @JsonKey(name: 'last_date') final String? lastDate,
      @JsonKey(name: 'occurrences')
      final int? occurrences}) = _$HotSectorModelImpl;

  factory _HotSectorModel.fromJson(Map<String, dynamic> json) =
      _$HotSectorModelImpl.fromJson;

  @override
  String get code;
  @override
  String get name;
  @override
  @JsonKey(name: 'stock_count')
  int get stockCount;
  @override
  @JsonKey(name: 'today_return')
  double get todayReturn;
  @override
  @JsonKey(name: 'rps_values')
  Map<String, double?> get rpsValues;
  @override
  @JsonKey(name: 'is_breakout')
  bool get isBreakout;
  @override
  @JsonKey(name: 'breakout_days_ago')
  int get breakoutDaysAgo;
  @override
  @JsonKey(name: 'top_stocks')
  List<HotSectorStock> get topStocks;
  @override
  @JsonKey(name: 'first_date')
  String? get firstDate;
  @override
  @JsonKey(name: 'last_date')
  String? get lastDate;
  @override
  @JsonKey(name: 'occurrences')
  int? get occurrences;

  /// Create a copy of HotSectorModel
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorModelImplCopyWith<_$HotSectorModelImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

HotSectorStock _$HotSectorStockFromJson(Map<String, dynamic> json) {
  return _HotSectorStock.fromJson(json);
}

/// @nodoc
mixin _$HotSectorStock {
  @JsonKey(name: 'ts_code')
  String get tsCode => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  @JsonKey(name: 'return')
  double get returnRate => throw _privateConstructorUsedError;

  /// Serializes this HotSectorStock to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorStock
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorStockCopyWith<HotSectorStock> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorStockCopyWith<$Res> {
  factory $HotSectorStockCopyWith(
          HotSectorStock value, $Res Function(HotSectorStock) then) =
      _$HotSectorStockCopyWithImpl<$Res, HotSectorStock>;
  @useResult
  $Res call(
      {@JsonKey(name: 'ts_code') String tsCode,
      String name,
      @JsonKey(name: 'return') double returnRate});
}

/// @nodoc
class _$HotSectorStockCopyWithImpl<$Res, $Val extends HotSectorStock>
    implements $HotSectorStockCopyWith<$Res> {
  _$HotSectorStockCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorStock
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? tsCode = null,
    Object? name = null,
    Object? returnRate = null,
  }) {
    return _then(_value.copyWith(
      tsCode: null == tsCode
          ? _value.tsCode
          : tsCode // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      returnRate: null == returnRate
          ? _value.returnRate
          : returnRate // ignore: cast_nullable_to_non_nullable
              as double,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$HotSectorStockImplCopyWith<$Res>
    implements $HotSectorStockCopyWith<$Res> {
  factory _$$HotSectorStockImplCopyWith(_$HotSectorStockImpl value,
          $Res Function(_$HotSectorStockImpl) then) =
      __$$HotSectorStockImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {@JsonKey(name: 'ts_code') String tsCode,
      String name,
      @JsonKey(name: 'return') double returnRate});
}

/// @nodoc
class __$$HotSectorStockImplCopyWithImpl<$Res>
    extends _$HotSectorStockCopyWithImpl<$Res, _$HotSectorStockImpl>
    implements _$$HotSectorStockImplCopyWith<$Res> {
  __$$HotSectorStockImplCopyWithImpl(
      _$HotSectorStockImpl _value, $Res Function(_$HotSectorStockImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorStock
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? tsCode = null,
    Object? name = null,
    Object? returnRate = null,
  }) {
    return _then(_$HotSectorStockImpl(
      tsCode: null == tsCode
          ? _value.tsCode
          : tsCode // ignore: cast_nullable_to_non_nullable
              as String,
      name: null == name
          ? _value.name
          : name // ignore: cast_nullable_to_non_nullable
              as String,
      returnRate: null == returnRate
          ? _value.returnRate
          : returnRate // ignore: cast_nullable_to_non_nullable
              as double,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorStockImpl implements _HotSectorStock {
  const _$HotSectorStockImpl(
      {@JsonKey(name: 'ts_code') required this.tsCode,
      required this.name,
      @JsonKey(name: 'return') required this.returnRate});

  factory _$HotSectorStockImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorStockImplFromJson(json);

  @override
  @JsonKey(name: 'ts_code')
  final String tsCode;
  @override
  final String name;
  @override
  @JsonKey(name: 'return')
  final double returnRate;

  @override
  String toString() {
    return 'HotSectorStock(tsCode: $tsCode, name: $name, returnRate: $returnRate)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorStockImpl &&
            (identical(other.tsCode, tsCode) || other.tsCode == tsCode) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.returnRate, returnRate) ||
                other.returnRate == returnRate));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, tsCode, name, returnRate);

  /// Create a copy of HotSectorStock
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorStockImplCopyWith<_$HotSectorStockImpl> get copyWith =>
      __$$HotSectorStockImplCopyWithImpl<_$HotSectorStockImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorStockImplToJson(
      this,
    );
  }
}

abstract class _HotSectorStock implements HotSectorStock {
  const factory _HotSectorStock(
          {@JsonKey(name: 'ts_code') required final String tsCode,
          required final String name,
          @JsonKey(name: 'return') required final double returnRate}) =
      _$HotSectorStockImpl;

  factory _HotSectorStock.fromJson(Map<String, dynamic> json) =
      _$HotSectorStockImpl.fromJson;

  @override
  @JsonKey(name: 'ts_code')
  String get tsCode;
  @override
  String get name;
  @override
  @JsonKey(name: 'return')
  double get returnRate;

  /// Create a copy of HotSectorStock
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorStockImplCopyWith<_$HotSectorStockImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

HotSectorsResponse _$HotSectorsResponseFromJson(Map<String, dynamic> json) {
  return _HotSectorsResponse.fromJson(json);
}

/// @nodoc
mixin _$HotSectorsResponse {
  bool get success => throw _privateConstructorUsedError;
  HotSectorsData? get data => throw _privateConstructorUsedError;
  String? get error => throw _privateConstructorUsedError;

  /// Serializes this HotSectorsResponse to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorsResponseCopyWith<HotSectorsResponse> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorsResponseCopyWith<$Res> {
  factory $HotSectorsResponseCopyWith(
          HotSectorsResponse value, $Res Function(HotSectorsResponse) then) =
      _$HotSectorsResponseCopyWithImpl<$Res, HotSectorsResponse>;
  @useResult
  $Res call({bool success, HotSectorsData? data, String? error});

  $HotSectorsDataCopyWith<$Res>? get data;
}

/// @nodoc
class _$HotSectorsResponseCopyWithImpl<$Res, $Val extends HotSectorsResponse>
    implements $HotSectorsResponseCopyWith<$Res> {
  _$HotSectorsResponseCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? data = freezed,
    Object? error = freezed,
  }) {
    return _then(_value.copyWith(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      data: freezed == data
          ? _value.data
          : data // ignore: cast_nullable_to_non_nullable
              as HotSectorsData?,
      error: freezed == error
          ? _value.error
          : error // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $HotSectorsDataCopyWith<$Res>? get data {
    if (_value.data == null) {
      return null;
    }

    return $HotSectorsDataCopyWith<$Res>(_value.data!, (value) {
      return _then(_value.copyWith(data: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$HotSectorsResponseImplCopyWith<$Res>
    implements $HotSectorsResponseCopyWith<$Res> {
  factory _$$HotSectorsResponseImplCopyWith(_$HotSectorsResponseImpl value,
          $Res Function(_$HotSectorsResponseImpl) then) =
      __$$HotSectorsResponseImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({bool success, HotSectorsData? data, String? error});

  @override
  $HotSectorsDataCopyWith<$Res>? get data;
}

/// @nodoc
class __$$HotSectorsResponseImplCopyWithImpl<$Res>
    extends _$HotSectorsResponseCopyWithImpl<$Res, _$HotSectorsResponseImpl>
    implements _$$HotSectorsResponseImplCopyWith<$Res> {
  __$$HotSectorsResponseImplCopyWithImpl(_$HotSectorsResponseImpl _value,
      $Res Function(_$HotSectorsResponseImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? data = freezed,
    Object? error = freezed,
  }) {
    return _then(_$HotSectorsResponseImpl(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      data: freezed == data
          ? _value.data
          : data // ignore: cast_nullable_to_non_nullable
              as HotSectorsData?,
      error: freezed == error
          ? _value.error
          : error // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorsResponseImpl implements _HotSectorsResponse {
  const _$HotSectorsResponseImpl(
      {required this.success, this.data, this.error});

  factory _$HotSectorsResponseImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorsResponseImplFromJson(json);

  @override
  final bool success;
  @override
  final HotSectorsData? data;
  @override
  final String? error;

  @override
  String toString() {
    return 'HotSectorsResponse(success: $success, data: $data, error: $error)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorsResponseImpl &&
            (identical(other.success, success) || other.success == success) &&
            (identical(other.data, data) || other.data == data) &&
            (identical(other.error, error) || other.error == error));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, success, data, error);

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorsResponseImplCopyWith<_$HotSectorsResponseImpl> get copyWith =>
      __$$HotSectorsResponseImplCopyWithImpl<_$HotSectorsResponseImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorsResponseImplToJson(
      this,
    );
  }
}

abstract class _HotSectorsResponse implements HotSectorsResponse {
  const factory _HotSectorsResponse(
      {required final bool success,
      final HotSectorsData? data,
      final String? error}) = _$HotSectorsResponseImpl;

  factory _HotSectorsResponse.fromJson(Map<String, dynamic> json) =
      _$HotSectorsResponseImpl.fromJson;

  @override
  bool get success;
  @override
  HotSectorsData? get data;
  @override
  String? get error;

  /// Create a copy of HotSectorsResponse
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorsResponseImplCopyWith<_$HotSectorsResponseImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

HotSectorsData _$HotSectorsDataFromJson(Map<String, dynamic> json) {
  return _HotSectorsData.fromJson(json);
}

/// @nodoc
mixin _$HotSectorsData {
  @JsonKey(name: 'target_date')
  String get targetDate => throw _privateConstructorUsedError;
  @JsonKey(name: 'hot_sectors')
  List<HotSectorModel> get hotSectors => throw _privateConstructorUsedError;
  @JsonKey(name: 'exited_sectors')
  List<String> get exitedSectors => throw _privateConstructorUsedError;
  @JsonKey(name: 'total_sectors_analyzed')
  int get totalSectorsAnalyzed => throw _privateConstructorUsedError;
  @JsonKey(name: 'days')
  int? get days => throw _privateConstructorUsedError;
  @JsonKey(name: 'searched_dates')
  List<String>? get searchedDates => throw _privateConstructorUsedError;

  /// Serializes this HotSectorsData to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorsData
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorsDataCopyWith<HotSectorsData> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorsDataCopyWith<$Res> {
  factory $HotSectorsDataCopyWith(
          HotSectorsData value, $Res Function(HotSectorsData) then) =
      _$HotSectorsDataCopyWithImpl<$Res, HotSectorsData>;
  @useResult
  $Res call(
      {@JsonKey(name: 'target_date') String targetDate,
      @JsonKey(name: 'hot_sectors') List<HotSectorModel> hotSectors,
      @JsonKey(name: 'exited_sectors') List<String> exitedSectors,
      @JsonKey(name: 'total_sectors_analyzed') int totalSectorsAnalyzed,
      @JsonKey(name: 'days') int? days,
      @JsonKey(name: 'searched_dates') List<String>? searchedDates});
}

/// @nodoc
class _$HotSectorsDataCopyWithImpl<$Res, $Val extends HotSectorsData>
    implements $HotSectorsDataCopyWith<$Res> {
  _$HotSectorsDataCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorsData
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? hotSectors = null,
    Object? exitedSectors = null,
    Object? totalSectorsAnalyzed = null,
    Object? days = freezed,
    Object? searchedDates = freezed,
  }) {
    return _then(_value.copyWith(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      hotSectors: null == hotSectors
          ? _value.hotSectors
          : hotSectors // ignore: cast_nullable_to_non_nullable
              as List<HotSectorModel>,
      exitedSectors: null == exitedSectors
          ? _value.exitedSectors
          : exitedSectors // ignore: cast_nullable_to_non_nullable
              as List<String>,
      totalSectorsAnalyzed: null == totalSectorsAnalyzed
          ? _value.totalSectorsAnalyzed
          : totalSectorsAnalyzed // ignore: cast_nullable_to_non_nullable
              as int,
      days: freezed == days
          ? _value.days
          : days // ignore: cast_nullable_to_non_nullable
              as int?,
      searchedDates: freezed == searchedDates
          ? _value.searchedDates
          : searchedDates // ignore: cast_nullable_to_non_nullable
              as List<String>?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$HotSectorsDataImplCopyWith<$Res>
    implements $HotSectorsDataCopyWith<$Res> {
  factory _$$HotSectorsDataImplCopyWith(_$HotSectorsDataImpl value,
          $Res Function(_$HotSectorsDataImpl) then) =
      __$$HotSectorsDataImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {@JsonKey(name: 'target_date') String targetDate,
      @JsonKey(name: 'hot_sectors') List<HotSectorModel> hotSectors,
      @JsonKey(name: 'exited_sectors') List<String> exitedSectors,
      @JsonKey(name: 'total_sectors_analyzed') int totalSectorsAnalyzed,
      @JsonKey(name: 'days') int? days,
      @JsonKey(name: 'searched_dates') List<String>? searchedDates});
}

/// @nodoc
class __$$HotSectorsDataImplCopyWithImpl<$Res>
    extends _$HotSectorsDataCopyWithImpl<$Res, _$HotSectorsDataImpl>
    implements _$$HotSectorsDataImplCopyWith<$Res> {
  __$$HotSectorsDataImplCopyWithImpl(
      _$HotSectorsDataImpl _value, $Res Function(_$HotSectorsDataImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorsData
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? hotSectors = null,
    Object? exitedSectors = null,
    Object? totalSectorsAnalyzed = null,
    Object? days = freezed,
    Object? searchedDates = freezed,
  }) {
    return _then(_$HotSectorsDataImpl(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      hotSectors: null == hotSectors
          ? _value._hotSectors
          : hotSectors // ignore: cast_nullable_to_non_nullable
              as List<HotSectorModel>,
      exitedSectors: null == exitedSectors
          ? _value._exitedSectors
          : exitedSectors // ignore: cast_nullable_to_non_nullable
              as List<String>,
      totalSectorsAnalyzed: null == totalSectorsAnalyzed
          ? _value.totalSectorsAnalyzed
          : totalSectorsAnalyzed // ignore: cast_nullable_to_non_nullable
              as int,
      days: freezed == days
          ? _value.days
          : days // ignore: cast_nullable_to_non_nullable
              as int?,
      searchedDates: freezed == searchedDates
          ? _value._searchedDates
          : searchedDates // ignore: cast_nullable_to_non_nullable
              as List<String>?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorsDataImpl implements _HotSectorsData {
  const _$HotSectorsDataImpl(
      {@JsonKey(name: 'target_date') required this.targetDate,
      @JsonKey(name: 'hot_sectors')
      required final List<HotSectorModel> hotSectors,
      @JsonKey(name: 'exited_sectors')
      required final List<String> exitedSectors,
      @JsonKey(name: 'total_sectors_analyzed')
      required this.totalSectorsAnalyzed,
      @JsonKey(name: 'days') this.days,
      @JsonKey(name: 'searched_dates') final List<String>? searchedDates})
      : _hotSectors = hotSectors,
        _exitedSectors = exitedSectors,
        _searchedDates = searchedDates;

  factory _$HotSectorsDataImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorsDataImplFromJson(json);

  @override
  @JsonKey(name: 'target_date')
  final String targetDate;
  final List<HotSectorModel> _hotSectors;
  @override
  @JsonKey(name: 'hot_sectors')
  List<HotSectorModel> get hotSectors {
    if (_hotSectors is EqualUnmodifiableListView) return _hotSectors;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_hotSectors);
  }

  final List<String> _exitedSectors;
  @override
  @JsonKey(name: 'exited_sectors')
  List<String> get exitedSectors {
    if (_exitedSectors is EqualUnmodifiableListView) return _exitedSectors;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_exitedSectors);
  }

  @override
  @JsonKey(name: 'total_sectors_analyzed')
  final int totalSectorsAnalyzed;
  @override
  @JsonKey(name: 'days')
  final int? days;
  final List<String>? _searchedDates;
  @override
  @JsonKey(name: 'searched_dates')
  List<String>? get searchedDates {
    final value = _searchedDates;
    if (value == null) return null;
    if (_searchedDates is EqualUnmodifiableListView) return _searchedDates;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  String toString() {
    return 'HotSectorsData(targetDate: $targetDate, hotSectors: $hotSectors, exitedSectors: $exitedSectors, totalSectorsAnalyzed: $totalSectorsAnalyzed, days: $days, searchedDates: $searchedDates)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorsDataImpl &&
            (identical(other.targetDate, targetDate) ||
                other.targetDate == targetDate) &&
            const DeepCollectionEquality()
                .equals(other._hotSectors, _hotSectors) &&
            const DeepCollectionEquality()
                .equals(other._exitedSectors, _exitedSectors) &&
            (identical(other.totalSectorsAnalyzed, totalSectorsAnalyzed) ||
                other.totalSectorsAnalyzed == totalSectorsAnalyzed) &&
            (identical(other.days, days) || other.days == days) &&
            const DeepCollectionEquality()
                .equals(other._searchedDates, _searchedDates));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      targetDate,
      const DeepCollectionEquality().hash(_hotSectors),
      const DeepCollectionEquality().hash(_exitedSectors),
      totalSectorsAnalyzed,
      days,
      const DeepCollectionEquality().hash(_searchedDates));

  /// Create a copy of HotSectorsData
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorsDataImplCopyWith<_$HotSectorsDataImpl> get copyWith =>
      __$$HotSectorsDataImplCopyWithImpl<_$HotSectorsDataImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorsDataImplToJson(
      this,
    );
  }
}

abstract class _HotSectorsData implements HotSectorsData {
  const factory _HotSectorsData(
          {@JsonKey(name: 'target_date') required final String targetDate,
          @JsonKey(name: 'hot_sectors')
          required final List<HotSectorModel> hotSectors,
          @JsonKey(name: 'exited_sectors')
          required final List<String> exitedSectors,
          @JsonKey(name: 'total_sectors_analyzed')
          required final int totalSectorsAnalyzed,
          @JsonKey(name: 'days') final int? days,
          @JsonKey(name: 'searched_dates') final List<String>? searchedDates}) =
      _$HotSectorsDataImpl;

  factory _HotSectorsData.fromJson(Map<String, dynamic> json) =
      _$HotSectorsDataImpl.fromJson;

  @override
  @JsonKey(name: 'target_date')
  String get targetDate;
  @override
  @JsonKey(name: 'hot_sectors')
  List<HotSectorModel> get hotSectors;
  @override
  @JsonKey(name: 'exited_sectors')
  List<String> get exitedSectors;
  @override
  @JsonKey(name: 'total_sectors_analyzed')
  int get totalSectorsAnalyzed;
  @override
  @JsonKey(name: 'days')
  int? get days;
  @override
  @JsonKey(name: 'searched_dates')
  List<String>? get searchedDates;

  /// Create a copy of HotSectorsData
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorsDataImplCopyWith<_$HotSectorsDataImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

TradingDaysResponse _$TradingDaysResponseFromJson(Map<String, dynamic> json) {
  return _TradingDaysResponse.fromJson(json);
}

/// @nodoc
mixin _$TradingDaysResponse {
  bool get success => throw _privateConstructorUsedError;
  List<String>? get data => throw _privateConstructorUsedError;
  String? get error => throw _privateConstructorUsedError;

  /// Serializes this TradingDaysResponse to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of TradingDaysResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $TradingDaysResponseCopyWith<TradingDaysResponse> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $TradingDaysResponseCopyWith<$Res> {
  factory $TradingDaysResponseCopyWith(
          TradingDaysResponse value, $Res Function(TradingDaysResponse) then) =
      _$TradingDaysResponseCopyWithImpl<$Res, TradingDaysResponse>;
  @useResult
  $Res call({bool success, List<String>? data, String? error});
}

/// @nodoc
class _$TradingDaysResponseCopyWithImpl<$Res, $Val extends TradingDaysResponse>
    implements $TradingDaysResponseCopyWith<$Res> {
  _$TradingDaysResponseCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of TradingDaysResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? data = freezed,
    Object? error = freezed,
  }) {
    return _then(_value.copyWith(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      data: freezed == data
          ? _value.data
          : data // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      error: freezed == error
          ? _value.error
          : error // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$TradingDaysResponseImplCopyWith<$Res>
    implements $TradingDaysResponseCopyWith<$Res> {
  factory _$$TradingDaysResponseImplCopyWith(_$TradingDaysResponseImpl value,
          $Res Function(_$TradingDaysResponseImpl) then) =
      __$$TradingDaysResponseImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({bool success, List<String>? data, String? error});
}

/// @nodoc
class __$$TradingDaysResponseImplCopyWithImpl<$Res>
    extends _$TradingDaysResponseCopyWithImpl<$Res, _$TradingDaysResponseImpl>
    implements _$$TradingDaysResponseImplCopyWith<$Res> {
  __$$TradingDaysResponseImplCopyWithImpl(_$TradingDaysResponseImpl _value,
      $Res Function(_$TradingDaysResponseImpl) _then)
      : super(_value, _then);

  /// Create a copy of TradingDaysResponse
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? success = null,
    Object? data = freezed,
    Object? error = freezed,
  }) {
    return _then(_$TradingDaysResponseImpl(
      success: null == success
          ? _value.success
          : success // ignore: cast_nullable_to_non_nullable
              as bool,
      data: freezed == data
          ? _value._data
          : data // ignore: cast_nullable_to_non_nullable
              as List<String>?,
      error: freezed == error
          ? _value.error
          : error // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$TradingDaysResponseImpl implements _TradingDaysResponse {
  const _$TradingDaysResponseImpl(
      {required this.success, final List<String>? data, this.error})
      : _data = data;

  factory _$TradingDaysResponseImpl.fromJson(Map<String, dynamic> json) =>
      _$$TradingDaysResponseImplFromJson(json);

  @override
  final bool success;
  final List<String>? _data;
  @override
  List<String>? get data {
    final value = _data;
    if (value == null) return null;
    if (_data is EqualUnmodifiableListView) return _data;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  final String? error;

  @override
  String toString() {
    return 'TradingDaysResponse(success: $success, data: $data, error: $error)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$TradingDaysResponseImpl &&
            (identical(other.success, success) || other.success == success) &&
            const DeepCollectionEquality().equals(other._data, _data) &&
            (identical(other.error, error) || other.error == error));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType, success, const DeepCollectionEquality().hash(_data), error);

  /// Create a copy of TradingDaysResponse
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$TradingDaysResponseImplCopyWith<_$TradingDaysResponseImpl> get copyWith =>
      __$$TradingDaysResponseImplCopyWithImpl<_$TradingDaysResponseImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$TradingDaysResponseImplToJson(
      this,
    );
  }
}

abstract class _TradingDaysResponse implements TradingDaysResponse {
  const factory _TradingDaysResponse(
      {required final bool success,
      final List<String>? data,
      final String? error}) = _$TradingDaysResponseImpl;

  factory _TradingDaysResponse.fromJson(Map<String, dynamic> json) =
      _$TradingDaysResponseImpl.fromJson;

  @override
  bool get success;
  @override
  List<String>? get data;
  @override
  String? get error;

  /// Create a copy of TradingDaysResponse
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$TradingDaysResponseImplCopyWith<_$TradingDaysResponseImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

HotSectorsParams _$HotSectorsParamsFromJson(Map<String, dynamic> json) {
  return _HotSectorsParams.fromJson(json);
}

/// @nodoc
mixin _$HotSectorsParams {
  String get targetDate => throw _privateConstructorUsedError;
  int get turnGap => throw _privateConstructorUsedError;
  bool get enableMa200Filter => throw _privateConstructorUsedError;
  bool get includeConcept => throw _privateConstructorUsedError;

  /// Serializes this HotSectorsParams to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorsParams
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorsParamsCopyWith<HotSectorsParams> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorsParamsCopyWith<$Res> {
  factory $HotSectorsParamsCopyWith(
          HotSectorsParams value, $Res Function(HotSectorsParams) then) =
      _$HotSectorsParamsCopyWithImpl<$Res, HotSectorsParams>;
  @useResult
  $Res call(
      {String targetDate,
      int turnGap,
      bool enableMa200Filter,
      bool includeConcept});
}

/// @nodoc
class _$HotSectorsParamsCopyWithImpl<$Res, $Val extends HotSectorsParams>
    implements $HotSectorsParamsCopyWith<$Res> {
  _$HotSectorsParamsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorsParams
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? turnGap = null,
    Object? enableMa200Filter = null,
    Object? includeConcept = null,
  }) {
    return _then(_value.copyWith(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      turnGap: null == turnGap
          ? _value.turnGap
          : turnGap // ignore: cast_nullable_to_non_nullable
              as int,
      enableMa200Filter: null == enableMa200Filter
          ? _value.enableMa200Filter
          : enableMa200Filter // ignore: cast_nullable_to_non_nullable
              as bool,
      includeConcept: null == includeConcept
          ? _value.includeConcept
          : includeConcept // ignore: cast_nullable_to_non_nullable
              as bool,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$HotSectorsParamsImplCopyWith<$Res>
    implements $HotSectorsParamsCopyWith<$Res> {
  factory _$$HotSectorsParamsImplCopyWith(_$HotSectorsParamsImpl value,
          $Res Function(_$HotSectorsParamsImpl) then) =
      __$$HotSectorsParamsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String targetDate,
      int turnGap,
      bool enableMa200Filter,
      bool includeConcept});
}

/// @nodoc
class __$$HotSectorsParamsImplCopyWithImpl<$Res>
    extends _$HotSectorsParamsCopyWithImpl<$Res, _$HotSectorsParamsImpl>
    implements _$$HotSectorsParamsImplCopyWith<$Res> {
  __$$HotSectorsParamsImplCopyWithImpl(_$HotSectorsParamsImpl _value,
      $Res Function(_$HotSectorsParamsImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorsParams
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? turnGap = null,
    Object? enableMa200Filter = null,
    Object? includeConcept = null,
  }) {
    return _then(_$HotSectorsParamsImpl(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      turnGap: null == turnGap
          ? _value.turnGap
          : turnGap // ignore: cast_nullable_to_non_nullable
              as int,
      enableMa200Filter: null == enableMa200Filter
          ? _value.enableMa200Filter
          : enableMa200Filter // ignore: cast_nullable_to_non_nullable
              as bool,
      includeConcept: null == includeConcept
          ? _value.includeConcept
          : includeConcept // ignore: cast_nullable_to_non_nullable
              as bool,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorsParamsImpl implements _HotSectorsParams {
  const _$HotSectorsParamsImpl(
      {required this.targetDate,
      this.turnGap = 5,
      this.enableMa200Filter = true,
      this.includeConcept = false});

  factory _$HotSectorsParamsImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorsParamsImplFromJson(json);

  @override
  final String targetDate;
  @override
  @JsonKey()
  final int turnGap;
  @override
  @JsonKey()
  final bool enableMa200Filter;
  @override
  @JsonKey()
  final bool includeConcept;

  @override
  String toString() {
    return 'HotSectorsParams(targetDate: $targetDate, turnGap: $turnGap, enableMa200Filter: $enableMa200Filter, includeConcept: $includeConcept)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorsParamsImpl &&
            (identical(other.targetDate, targetDate) ||
                other.targetDate == targetDate) &&
            (identical(other.turnGap, turnGap) || other.turnGap == turnGap) &&
            (identical(other.enableMa200Filter, enableMa200Filter) ||
                other.enableMa200Filter == enableMa200Filter) &&
            (identical(other.includeConcept, includeConcept) ||
                other.includeConcept == includeConcept));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
      runtimeType, targetDate, turnGap, enableMa200Filter, includeConcept);

  /// Create a copy of HotSectorsParams
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorsParamsImplCopyWith<_$HotSectorsParamsImpl> get copyWith =>
      __$$HotSectorsParamsImplCopyWithImpl<_$HotSectorsParamsImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorsParamsImplToJson(
      this,
    );
  }
}

abstract class _HotSectorsParams implements HotSectorsParams {
  const factory _HotSectorsParams(
      {required final String targetDate,
      final int turnGap,
      final bool enableMa200Filter,
      final bool includeConcept}) = _$HotSectorsParamsImpl;

  factory _HotSectorsParams.fromJson(Map<String, dynamic> json) =
      _$HotSectorsParamsImpl.fromJson;

  @override
  String get targetDate;
  @override
  int get turnGap;
  @override
  bool get enableMa200Filter;
  @override
  bool get includeConcept;

  /// Create a copy of HotSectorsParams
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorsParamsImplCopyWith<_$HotSectorsParamsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

HotSectorsBatchParams _$HotSectorsBatchParamsFromJson(
    Map<String, dynamic> json) {
  return _HotSectorsBatchParams.fromJson(json);
}

/// @nodoc
mixin _$HotSectorsBatchParams {
  String get targetDate => throw _privateConstructorUsedError;
  int get days => throw _privateConstructorUsedError;
  int get turnGap => throw _privateConstructorUsedError;
  bool get enableMa200Filter => throw _privateConstructorUsedError;
  bool get includeConcept => throw _privateConstructorUsedError;

  /// Serializes this HotSectorsBatchParams to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of HotSectorsBatchParams
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $HotSectorsBatchParamsCopyWith<HotSectorsBatchParams> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $HotSectorsBatchParamsCopyWith<$Res> {
  factory $HotSectorsBatchParamsCopyWith(HotSectorsBatchParams value,
          $Res Function(HotSectorsBatchParams) then) =
      _$HotSectorsBatchParamsCopyWithImpl<$Res, HotSectorsBatchParams>;
  @useResult
  $Res call(
      {String targetDate,
      int days,
      int turnGap,
      bool enableMa200Filter,
      bool includeConcept});
}

/// @nodoc
class _$HotSectorsBatchParamsCopyWithImpl<$Res,
        $Val extends HotSectorsBatchParams>
    implements $HotSectorsBatchParamsCopyWith<$Res> {
  _$HotSectorsBatchParamsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of HotSectorsBatchParams
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? days = null,
    Object? turnGap = null,
    Object? enableMa200Filter = null,
    Object? includeConcept = null,
  }) {
    return _then(_value.copyWith(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      days: null == days
          ? _value.days
          : days // ignore: cast_nullable_to_non_nullable
              as int,
      turnGap: null == turnGap
          ? _value.turnGap
          : turnGap // ignore: cast_nullable_to_non_nullable
              as int,
      enableMa200Filter: null == enableMa200Filter
          ? _value.enableMa200Filter
          : enableMa200Filter // ignore: cast_nullable_to_non_nullable
              as bool,
      includeConcept: null == includeConcept
          ? _value.includeConcept
          : includeConcept // ignore: cast_nullable_to_non_nullable
              as bool,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$HotSectorsBatchParamsImplCopyWith<$Res>
    implements $HotSectorsBatchParamsCopyWith<$Res> {
  factory _$$HotSectorsBatchParamsImplCopyWith(
          _$HotSectorsBatchParamsImpl value,
          $Res Function(_$HotSectorsBatchParamsImpl) then) =
      __$$HotSectorsBatchParamsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String targetDate,
      int days,
      int turnGap,
      bool enableMa200Filter,
      bool includeConcept});
}

/// @nodoc
class __$$HotSectorsBatchParamsImplCopyWithImpl<$Res>
    extends _$HotSectorsBatchParamsCopyWithImpl<$Res,
        _$HotSectorsBatchParamsImpl>
    implements _$$HotSectorsBatchParamsImplCopyWith<$Res> {
  __$$HotSectorsBatchParamsImplCopyWithImpl(_$HotSectorsBatchParamsImpl _value,
      $Res Function(_$HotSectorsBatchParamsImpl) _then)
      : super(_value, _then);

  /// Create a copy of HotSectorsBatchParams
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetDate = null,
    Object? days = null,
    Object? turnGap = null,
    Object? enableMa200Filter = null,
    Object? includeConcept = null,
  }) {
    return _then(_$HotSectorsBatchParamsImpl(
      targetDate: null == targetDate
          ? _value.targetDate
          : targetDate // ignore: cast_nullable_to_non_nullable
              as String,
      days: null == days
          ? _value.days
          : days // ignore: cast_nullable_to_non_nullable
              as int,
      turnGap: null == turnGap
          ? _value.turnGap
          : turnGap // ignore: cast_nullable_to_non_nullable
              as int,
      enableMa200Filter: null == enableMa200Filter
          ? _value.enableMa200Filter
          : enableMa200Filter // ignore: cast_nullable_to_non_nullable
              as bool,
      includeConcept: null == includeConcept
          ? _value.includeConcept
          : includeConcept // ignore: cast_nullable_to_non_nullable
              as bool,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$HotSectorsBatchParamsImpl implements _HotSectorsBatchParams {
  const _$HotSectorsBatchParamsImpl(
      {required this.targetDate,
      this.days = 7,
      this.turnGap = 5,
      this.enableMa200Filter = true,
      this.includeConcept = false});

  factory _$HotSectorsBatchParamsImpl.fromJson(Map<String, dynamic> json) =>
      _$$HotSectorsBatchParamsImplFromJson(json);

  @override
  final String targetDate;
  @override
  @JsonKey()
  final int days;
  @override
  @JsonKey()
  final int turnGap;
  @override
  @JsonKey()
  final bool enableMa200Filter;
  @override
  @JsonKey()
  final bool includeConcept;

  @override
  String toString() {
    return 'HotSectorsBatchParams(targetDate: $targetDate, days: $days, turnGap: $turnGap, enableMa200Filter: $enableMa200Filter, includeConcept: $includeConcept)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$HotSectorsBatchParamsImpl &&
            (identical(other.targetDate, targetDate) ||
                other.targetDate == targetDate) &&
            (identical(other.days, days) || other.days == days) &&
            (identical(other.turnGap, turnGap) || other.turnGap == turnGap) &&
            (identical(other.enableMa200Filter, enableMa200Filter) ||
                other.enableMa200Filter == enableMa200Filter) &&
            (identical(other.includeConcept, includeConcept) ||
                other.includeConcept == includeConcept));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, targetDate, days, turnGap,
      enableMa200Filter, includeConcept);

  /// Create a copy of HotSectorsBatchParams
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$HotSectorsBatchParamsImplCopyWith<_$HotSectorsBatchParamsImpl>
      get copyWith => __$$HotSectorsBatchParamsImplCopyWithImpl<
          _$HotSectorsBatchParamsImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$HotSectorsBatchParamsImplToJson(
      this,
    );
  }
}

abstract class _HotSectorsBatchParams implements HotSectorsBatchParams {
  const factory _HotSectorsBatchParams(
      {required final String targetDate,
      final int days,
      final int turnGap,
      final bool enableMa200Filter,
      final bool includeConcept}) = _$HotSectorsBatchParamsImpl;

  factory _HotSectorsBatchParams.fromJson(Map<String, dynamic> json) =
      _$HotSectorsBatchParamsImpl.fromJson;

  @override
  String get targetDate;
  @override
  int get days;
  @override
  int get turnGap;
  @override
  bool get enableMa200Filter;
  @override
  bool get includeConcept;

  /// Create a copy of HotSectorsBatchParams
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$HotSectorsBatchParamsImplCopyWith<_$HotSectorsBatchParamsImpl>
      get copyWith => throw _privateConstructorUsedError;
}
