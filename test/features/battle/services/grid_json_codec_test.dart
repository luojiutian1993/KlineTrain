// 网格 JSON 编解码测试
//
// TDD-RED → GREEN: 验证档位列表和失败信息的 JSON 序列化
// 关键场景：
// 1. 编码后的 JSON 合法可解析
// 2. 解码后的对象字段完全还原
// 3. 非法 JSON 抛出 FormatException（防御性）
// 4. 空字符串返回空列表（容错）

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/grid_level.dart';
import 'package:kline_trainer/features/battle/services/grid_json_codec.dart';

void main() {
  group('GridJsonCodec - 档位列表', () {
    test('编码：单档位 → 合法 JSON 字符串', () {
      final level = GridLevel(
        index: 0,
        side: GridSide.sell,
        price: 20.90,
        quantity: 100,
        state: GridLevelState.pending,
        isBoundary: true,
      );

      final encoded = GridJsonCodec.encodeLevels([level]);
      expect(encoded, isA<String>());
      // 必须能被 jsonDecode 解析
      final decoded = json.decode(encoded);
      expect(decoded, isA<List>());
      expect(decoded.length, 1);
    });

    test('解码：合法 JSON → 档位列表，字段完全还原', () {
      final original = [
        GridLevel(
          index: 0,
          side: GridSide.sell,
          price: 20.90,
          quantity: 100,
          state: GridLevelState.triggered,
          isBoundary: true,
        ),
        GridLevel(
          index: 1,
          side: GridSide.buy,
          price: 18.92,
          quantity: 200,
          state: GridLevelState.failed,
          isBoundary: false,
          failureReason: 'empty_position',
          failedAtDayIndex: 50,
        ),
      ];

      final encoded = GridJsonCodec.encodeLevels(original);
      final decoded = GridJsonCodec.decodeLevels(encoded);

      expect(decoded.length, 2);

      expect(decoded[0].index, 0);
      expect(decoded[0].side, GridSide.sell);
      expect(decoded[0].price, 20.90);
      expect(decoded[0].quantity, 100);
      expect(decoded[0].state, GridLevelState.triggered);
      expect(decoded[0].isBoundary, isTrue);

      expect(decoded[1].index, 1);
      expect(decoded[1].side, GridSide.buy);
      expect(decoded[1].state, GridLevelState.failed);
      expect(decoded[1].failureReason, 'empty_position');
      expect(decoded[1].failedAtDayIndex, 50);
    });

    test('解码：非法 JSON → 抛出 FormatException', () {
      expect(
        () => GridJsonCodec.decodeLevels('not a json'),
        throwsA(isA<FormatException>()),
      );
    });

    test('解码：空字符串 → 返回空列表', () {
      expect(GridJsonCodec.decodeLevels(''), isEmpty);
    });

    test('解码：合法 JSON 但不是数组 → 返回空列表', () {
      expect(GridJsonCodec.decodeLevels('{"a":1}'), isEmpty);
    });

    test('空列表编码解码往返不变', () {
      final encoded = GridJsonCodec.encodeLevels([]);
      final decoded = GridJsonCodec.decodeLevels(encoded);
      expect(decoded, isEmpty);
    });
  });

  group('GridJsonCodec - 失败原因', () {
    test('编码失败原因 → 合法 JSON', () {
      final encoded = GridJsonCodec.encodeFailedReason(
        'empty_position',
        50,
      );
      expect(encoded, isA<String>());

      final decoded = json.decode(encoded) as Map<String, dynamic>;
      expect(decoded['reason'], 'empty_position');
      expect(decoded['atDayIndex'], 50);
    });

    test('解码失败原因列表：合法 JSON → 列表', () {
      final input = '['
          '{"reason":"empty_position","atDayIndex":50},'
          '{"reason":"insufficient_funds","atDayIndex":51}'
          ']';

      final decoded = GridJsonCodec.decodeFailedReasons(input);
      expect(decoded.length, 2);
      expect(decoded[0]['reason'], 'empty_position');
      expect(decoded[0]['atDayIndex'], 50);
      expect(decoded[1]['reason'], 'insufficient_funds');
    });

    test('解码失败原因：非法 JSON → 返回空列表（防御性）', () {
      expect(GridJsonCodec.decodeFailedReasons('invalid'), isEmpty);
    });

    test('解码失败原因：空字符串 → 返回空列表', () {
      expect(GridJsonCodec.decodeFailedReasons(''), isEmpty);
    });
  });
}
