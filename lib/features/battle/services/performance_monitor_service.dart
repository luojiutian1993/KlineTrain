// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'dart:async';
import 'dart:collection';
import 'package:kline_trainer/shared/utils/log_service.dart';

class PerformanceMetric {
  final String operation;
  final int durationMs;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;

  PerformanceMetric({
    required this.operation,
    required this.durationMs,
    this.metadata,
  }) : timestamp = DateTime.now();
}

class PerformanceReport {
  final String operation;
  final int count;
  final int totalDurationMs;
  final int minDurationMs;
  final int maxDurationMs;
  final double averageDurationMs;
  final double p90DurationMs;
  final double p99DurationMs;

  PerformanceReport({
    required this.operation,
    required this.count,
    required this.totalDurationMs,
    required this.minDurationMs,
    required this.maxDurationMs,
    required this.averageDurationMs,
    required this.p90DurationMs,
    required this.p99DurationMs,
  });

  @override
  String toString() {
    return '''
📊 Performance Report: $operation
├── Count: $count
├── Total: ${totalDurationMs}ms
├── Min: ${minDurationMs}ms
├── Max: ${maxDurationMs}ms
├── Avg: ${averageDurationMs.toStringAsFixed(2)}ms
├── P90: ${p90DurationMs.toStringAsFixed(2)}ms
└── P99: ${p99DurationMs.toStringAsFixed(2)}ms
''';
  }
}

class PerformanceMonitorService {
  PerformanceMonitorService._internal();

  static final PerformanceMonitorService _instance =
      PerformanceMonitorService._internal();

  static PerformanceMonitorService get instance => _instance;

  static const int _maxHistorySize = 1000;
  final List<PerformanceMetric> _history = [];
  final Map<String, Stopwatch> _activeTimers = {};

  void startOperation(String operationName) {
    if (_activeTimers.containsKey(operationName)) {
      logService.debug(
          '⚠️ [PerformanceMonitor] Operation $operationName already running');
      return;
    }
    _activeTimers[operationName] = Stopwatch()..start();
  }

  void endOperation(String operationName, {Map<String, dynamic>? metadata}) {
    final timer = _activeTimers.remove(operationName);
    if (timer == null) {
      logService
          .debug('⚠️ [PerformanceMonitor] No active timer for $operationName');
      return;
    }

    timer.stop();
    final metric = PerformanceMetric(
      operation: operationName,
      durationMs: timer.elapsedMilliseconds,
      metadata: metadata,
    );

    _history.add(metric);
    if (_history.length > _maxHistorySize) {
      _history.removeRange(0, _history.length - _maxHistorySize);
    }

    logService.debug(
        '⏱️ [PerformanceMonitor] $operationName: ${metric.durationMs}ms');
  }

  PerformanceReport generateReport(String operationName) {
    final metrics =
        _history.where((m) => m.operation == operationName).toList();
    if (metrics.isEmpty) {
      return PerformanceReport(
        operation: operationName,
        count: 0,
        totalDurationMs: 0,
        minDurationMs: 0,
        maxDurationMs: 0,
        averageDurationMs: 0,
        p90DurationMs: 0,
        p99DurationMs: 0,
      );
    }

    final durations = metrics.map((m) => m.durationMs).toList()..sort();
    final count = durations.length;
    final total = durations.reduce((a, b) => a + b);
    final min = durations.first;
    final max = durations.last;
    final avg = total / count;

    final p90Index = ((count * 0.90).ceil() - 1).clamp(0, count - 1);
    final p99Index = ((count * 0.99).ceil() - 1).clamp(0, count - 1);

    return PerformanceReport(
      operation: operationName,
      count: count,
      totalDurationMs: total,
      minDurationMs: min,
      maxDurationMs: max,
      averageDurationMs: avg,
      p90DurationMs: durations[p90Index].toDouble(),
      p99DurationMs: durations[p99Index].toDouble(),
    );
  }

  void printAllReports() {
    final operations = _history.map((m) => m.operation).toSet();
    for (final op in operations) {
      logService.debug(generateReport(op));
    }
  }

  void clearHistory() {
    _history.clear();
    _activeTimers.clear();
    logService.debug('🧹 [PerformanceMonitor] History cleared');
  }

  Map<String, dynamic> getStats() {
    final operations = _history.map((m) => m.operation).toSet();
    final stats = <String, dynamic>{};
    for (final op in operations) {
      final report = generateReport(op);
      stats[op] = {
        'count': report.count,
        'avg_ms': report.averageDurationMs,
        'p90_ms': report.p90DurationMs,
        'p99_ms': report.p99DurationMs,
      };
    }
    return stats;
  }
}
