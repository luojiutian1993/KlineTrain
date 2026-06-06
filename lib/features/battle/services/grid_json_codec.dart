// 网格 JSON 编解码
//
// 在 conditional_orders.parameters (TEXT) 字段中存储网格档位和失败信息。
// 防御性：解析失败 → 返回空数据而非崩溃。

import 'dart:convert';

import 'package:kline_trainer/features/battle/models/grid_level.dart';

class GridJsonCodec {
  /// 编码档位列表为 JSON 字符串
  static String encodeLevels(List<GridLevel> levels) {
    final data = levels.map(_levelToJson).toList();
    return json.encode(data);
  }

  /// 解码档位列表
  ///
  /// 异常处理：
  /// - 非法 JSON → 抛 FormatException（调用方决定如何处理）
  /// - 空字符串 → 返回空列表
  /// - 合法 JSON 但非数组 → 返回空列表（防御性）
  static List<GridLevel> decodeLevels(String jsonStr) {
    if (jsonStr.isEmpty) return <GridLevel>[];
    final decoded = json.decode(jsonStr);
    if (decoded is! List) return <GridLevel>[];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(_levelFromJson)
        .toList();
  }  /// 编码失败原因为 JSON 字符串
  static String encodeFailedReason(String reason, int atDayIndex) {
    return json.encode({
      'reason': reason,
      'atDayIndex': atDayIndex,
    });
  }

  /// 解码失败原因列表
  ///
  /// 防御性：解析失败 → 返回空列表
  static List<Map<String, dynamic>> decodeFailedReasons(String jsonStr) {
    if (jsonStr.isEmpty) return <Map<String, dynamic>>[];
    try {
      final decoded = json.decode(jsonStr);
      if (decoded is! List) return <Map<String, dynamic>>[];
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  // ─────────── 私有：单档位 JSON 转换 ───────────

  static Map<String, dynamic> _levelToJson(GridLevel l) {
    return {
      'index': l.index,
      'side': l.side == GridSide.buy ? 'buy' : 'sell',
      'price': l.price,
      'quantity': l.quantity,
      'state': _stateToString(l.state),
      'isBoundary': l.isBoundary,
      'failureReason': l.failureReason,
      'failedAtDayIndex': l.failedAtDayIndex,
    };
  }

  static GridLevel _levelFromJson(Map<String, dynamic> map) {
    return GridLevel(
      index: (map['index'] as num).toInt(),
      side: map['side'] == 'buy' ? GridSide.buy : GridSide.sell,
      price: (map['price'] as num).toDouble(),
      quantity: (map['quantity'] as num).toInt(),
      state: _stateFromString(map['state'] as String? ?? 'pending'),
      isBoundary: map['isBoundary'] as bool? ?? false,
      failureReason: map['failureReason'] as String?,
      failedAtDayIndex: (map['failedAtDayIndex'] as num?)?.toInt(),
    );
  }

  static String _stateToString(GridLevelState s) {
    switch (s) {
      case GridLevelState.pending:
        return 'pending';
      case GridLevelState.triggered:
        return 'triggered';
      case GridLevelState.failed:
        return 'failed';
    }
  }

  static GridLevelState _stateFromString(String s) {
    switch (s) {
      case 'triggered':
        return GridLevelState.triggered;
      case 'failed':
        return GridLevelState.failed;
      case 'pending':
      default:
        return GridLevelState.pending;
    }
  }
}
