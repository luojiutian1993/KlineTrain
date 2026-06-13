// 随机起始日计算器
// 纯函数类：根据股票的全部历史数据范围，随机选择训练起始日
// 考虑33天指标缓冲（MA、MACD等指标需要前置数据）+ 150天训练周期
//
// → AC-002, AC-014, AC-015
//   关联需求：换股随机性与上证走势同步_需求.md (REQ-056)

import 'dart:math';
import 'package:kline_trainer/data/models/kline_model.dart';

class RandomStartDateCalculator {
  final Random _random;

  /// 构造：可注入随机数生成器（用于测试）
  RandomStartDateCalculator({Random? random}) : _random = random ?? Random();

  /// 计算随机起始日
  ///
  /// [klineData]: 股票的全部历史K线数据（已按日期升序或乱序均可，内部会排序）
  /// [minBufferDays]: 指标计算缓冲天数（默认 33 天，MA、MACD等需要）
  /// [trainingDays]: 训练周期天数（默认 150 天）
  ///
  /// 返回：在 [T_first + minBufferDays, T_last - trainingDays] 范围内随机选一天
  ///
  /// 异常：
  /// - klineData 为空 → ArgumentError('股票数据为空')
  /// - 数据范围 < minBufferDays + trainingDays → ArgumentError('数据范围不足：需 ≥ N 天')
  DateTime? compute({
    required List<KlineModel> klineData,
    int minBufferDays = 33,
    int trainingDays = 150,
  }) {
    if (klineData.isEmpty) {
      throw ArgumentError('股票数据为空');
    }

    final requiredDays = minBufferDays + trainingDays;

    // 内部排序：按 timestamp 升序
    final sorted = List.of(klineData)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    if (sorted.length < requiredDays) {
      throw ArgumentError(
        '数据范围不足：需 ≥ $requiredDays 天（$minBufferDays 指标缓冲 + $trainingDays 训练），'
        '实际 ${sorted.length} 天',
      );
    }

    final tFirst = sorted.first.dateTime;
    final tLast = sorted.last.dateTime;

    // 随机起点范围：[T_first + minBufferDays, T_last - trainingDays]
    // 用毫秒级精度做随机，避免日期对齐问题
    final minMs =
        tFirst.add(Duration(days: minBufferDays)).millisecondsSinceEpoch;
    final maxMs =
        tLast.subtract(Duration(days: trainingDays)).millisecondsSinceEpoch;

    // 边界：minMs 可能 > maxMs（边界唯一解）
    final rangeMs = maxMs - minMs;
    if (rangeMs <= 0) {
      return DateTime.fromMillisecondsSinceEpoch(minMs);
    }

    // 范围可能 > 2^31 毫秒（约 24.8 天），超过 Random.nextInt 上限
    // 用 Random.nextDouble 归一化后映射到范围
    final ratio = _random.nextDouble();
    final randomMs = (rangeMs * ratio).toInt();

    return DateTime.fromMillisecondsSinceEpoch(minMs + randomMs);
  }
}
