import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'log_file_manager.dart';

enum PerformanceMetric {
  databaseQuery,
  networkRequest,
  functionExecution,
  uiRender,
  memoryUsage,
  cpuUsage,
}

class PerformanceRecord {
  final PerformanceMetric metric;
  final String operation;
  final Duration duration;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;

  PerformanceRecord({
    required this.metric,
    required this.operation,
    required this.duration,
    this.metadata,
  }) : timestamp = DateTime.now();

  Map<String, dynamic> toJson() {
    return {
      'metric': metric.name,
      'operation': operation,
      'duration_ms': duration.inMilliseconds,
      'timestamp': timestamp.toIso8601String(),
      'metadata': metadata,
    };
  }
}

class PerformanceAlert {
  final String operation;
  final Duration duration;
  final String severity;
  final PerformanceMetric metric;
  final Map<String, dynamic>? metadata;

  PerformanceAlert({
    required this.operation,
    required this.duration,
    required this.severity,
    required this.metric,
    this.metadata,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': 'performance_alert',
      'operation': operation,
      'duration_ms': duration.inMilliseconds,
      'severity': severity,
      'metric': metric.name,
      'metadata': metadata,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}

class PerformanceThresholds {
  final Duration databaseQuery;
  final Duration networkRequest;
  final Duration functionExecution;
  final Duration uiRender;

  const PerformanceThresholds({
    this.databaseQuery = const Duration(milliseconds: 500),
    this.networkRequest = const Duration(seconds: 3),
    this.functionExecution = const Duration(milliseconds: 100),
    this.uiRender = const Duration(milliseconds: 16),
  });
}

class PerformanceMonitor {
  static PerformanceMonitor? _instance;
  final List<PerformanceRecord> _records = [];
  final List<PerformanceAlert> _alerts = [];
  final int _maxRecords = 1000;
  final int _maxAlerts = 100;
  Timer? _persistTimer;
  String? _logFilePath;
  String? _alertFilePath;
  bool _enabled = true;
  PerformanceThresholds _thresholds = const PerformanceThresholds();
  final LogFileManager _fileManager;

  PerformanceMonitor._() : _fileManager = logFileManager {
    _init();
  }

  static PerformanceMonitor get instance {
    _instance ??= PerformanceMonitor._();
    return _instance!;
  }

  static void initialize({bool enabled = true}) {
    _instance = PerformanceMonitor._();
    _instance!._enabled = enabled;
  }

  void setThresholds(PerformanceThresholds thresholds) {
    _thresholds = thresholds;
  }

  Future<void> _init() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      _logFilePath = '${docDir.path}/performance/metrics.log';
      _alertFilePath = '${docDir.path}/performance/alerts.log';
      _startPersistTimer();
    } catch (e) {
      // ignore
    }
  }

  void _startPersistTimer() {
    _persistTimer?.cancel();
    _persistTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _persistRecords();
    });
  }

  void record(PerformanceMetric metric, String operation, Duration duration,
      [Map<String, dynamic>? metadata]) {
    if (!_enabled) return;

    final record = PerformanceRecord(
      metric: metric,
      operation: operation,
      duration: duration,
      metadata: metadata,
    );

    _records.add(record);

    if (_records.length > _maxRecords) {
      _records.removeRange(0, _records.length - _maxRecords);
    }

    final threshold = _getThreshold(metric);
    if (duration > threshold) {
      final severity = duration > threshold * 2 ? 'CRITICAL' : 'WARN';
      _recordAlert(record, severity);
    }
  }

  Duration _getThreshold(PerformanceMetric metric) {
    switch (metric) {
      case PerformanceMetric.databaseQuery:
        return _thresholds.databaseQuery;
      case PerformanceMetric.networkRequest:
        return _thresholds.networkRequest;
      case PerformanceMetric.functionExecution:
        return _thresholds.functionExecution;
      case PerformanceMetric.uiRender:
        return _thresholds.uiRender;
      default:
        return const Duration(seconds: 1);
    }
  }

  void _recordAlert(PerformanceRecord record, String severity) {
    final alert = PerformanceAlert(
      operation: record.operation,
      duration: record.duration,
      severity: severity,
      metric: record.metric,
      metadata: record.metadata,
    );

    _alerts.add(alert);

    if (_alerts.length > _maxAlerts) {
      _alerts.removeRange(0, _alerts.length - _maxAlerts);
    }
  }

  T monitor<T>(
    String operation,
    PerformanceMetric metric,
    T Function() fn, [
    Map<String, dynamic> Function()? metadataFn,
  ]) {
    if (!_enabled) return fn();

    final stopwatch = Stopwatch()..start();
    try {
      return fn();
    } finally {
      stopwatch.stop();
      record(metric, operation, stopwatch.elapsed, metadataFn?.call());
    }
  }

  Future<T> monitorAsync<T>(
    String operation,
    PerformanceMetric metric,
    Future<T> Function() fn, [
    Map<String, dynamic> Function()? metadataFn,
  ]) async {
    if (!_enabled) return fn();

    final stopwatch = Stopwatch()..start();
    try {
      return await fn();
    } finally {
      stopwatch.stop();
      record(metric, operation, stopwatch.elapsed, metadataFn?.call());
    }
  }

  PerformanceTracker track(String operation, PerformanceMetric metric) {
    return PerformanceTracker._(this, operation, metric);
  }

  Future<void> _persistRecords() async {
    if (_records.isEmpty || _logFilePath == null) return;

    final recordsToPersist = List<PerformanceRecord>.from(_records);
    _records.clear();

    try {
      for (final record in recordsToPersist) {
        await _fileManager.write(_logFilePath!, jsonEncode(record.toJson()));
      }
    } catch (e) {
      // ignore
    }

    if (_alerts.isNotEmpty && _alertFilePath != null) {
      final alertsToPersist = List<PerformanceAlert>.from(_alerts);
      _alerts.clear();

      try {
        for (final alert in alertsToPersist) {
          await _fileManager.write(_alertFilePath!, jsonEncode(alert.toJson()));
        }
      } catch (e) {
        // ignore
      }
    }
  }

  Map<String, dynamic> getSummary() {
    final summary = <String, dynamic>{
      'total_records': _records.length,
      'total_alerts': _alerts.length,
      'metrics': <String, dynamic>{},
    };

    for (final metric in PerformanceMetric.values) {
      final metricRecords = _records.where((r) => r.metric == metric).toList();
      if (metricRecords.isEmpty) continue;

      final durations = metricRecords.map((r) => r.duration.inMilliseconds);
      summary['metrics'][metric.name] = {
        'count': metricRecords.length,
        'avg_ms': durations.reduce((a, b) => a + b) / metricRecords.length,
        'min_ms': durations.reduce((a, b) => a < b ? a : b),
        'max_ms': durations.reduce((a, b) => a > b ? a : b),
      };
    }

    return summary;
  }

  Future<String?> exportData() async {
    if (_logFilePath == null) return null;

    try {
      final file = File(_logFilePath!);
      return file.readAsString();
    } catch (e) {
      return null;
    }
  }

  Future<void> close() async {
    _persistTimer?.cancel();
    await _persistRecords();
  }
}

class PerformanceTracker {
  final PerformanceMonitor _monitor;
  final String _operation;
  final PerformanceMetric _metric;
  final Stopwatch _stopwatch;
  Map<String, dynamic>? _metadata;

  PerformanceTracker._(this._monitor, this._operation, this._metric)
      : _stopwatch = Stopwatch()..start();

  void setMetadata(Map<String, dynamic> metadata) {
    _metadata = metadata;
  }

  void stop() {
    _stopwatch.stop();
    _monitor.record(_metric, _operation, _stopwatch.elapsed, _metadata);
  }
}

final performanceMonitor = PerformanceMonitor.instance;
