import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import './logger.dart';
import './performance_monitor.dart';
import './error_reporter.dart';
import './log_file_manager.dart';

class LogService {
  static final LogService _instance = LogService._();
  final AppLogger _logger;
  final PerformanceMonitor _performanceMonitor;
  final ErrorReporter _errorReporter;
  final LogFileManager _fileManager;

  LogService._()
      : _logger = appLogger,
        _performanceMonitor = performanceMonitor,
        _errorReporter = errorReporter,
        _fileManager = logFileManager;

  static LogService get instance => _instance;

  /// 初始化 Sentry
  static Future<void> initializeSentry({
    required String dsn,
    String? environment,
    String? release,
    double tracesSampleRate = 0.1,
  }) async {
    await SentryFlutter.init(
      (options) {
        options.dsn = dsn;
        options.environment =
            environment ?? (kReleaseMode ? 'production' : 'development');
        options.release = release ?? '1.0.0';
        options.tracesSampleRate = tracesSampleRate;
        options.enableAutoPerformanceTracing = true;
        options.maxBreadcrumbs = 50;
      },
      appRunner: () => instance.info('Sentry initialized'),
    );
  }

  void debug(dynamic message) {
    _logger.d(message);
  }

  void info(dynamic message) {
    _logger.i(message);
    // 上报到 Sentry
    if (kReleaseMode) {
      Sentry.captureMessage(message.toString(), level: SentryLevel.info);
    }
  }

  void warn(dynamic message) {
    _logger.w(message);
    // 上报到 Sentry
    if (kReleaseMode) {
      Sentry.captureMessage(message.toString(), level: SentryLevel.warning);
    }
  }

  void error(dynamic message, {dynamic error, StackTrace? stackTrace}) {
    _logger.e(message, error: error, stackTrace: stackTrace);
    _errorReporter.report(message, error, stackTrace);

    // 上报到 Sentry
    if (kReleaseMode && error != null) {
      Sentry.captureException(
        error,
        stackTrace: stackTrace,
        withScope: (scope) {
          scope.setTag('message', message.toString());
        },
      );
    }
  }

  void perf(String operation, Duration duration,
      [Map<String, dynamic>? metadata]) {
    _logger.perf(operation, duration, metadata);
    _performanceMonitor.record(
      PerformanceMetric.functionExecution,
      operation,
      duration,
      metadata,
    );

    // 上报性能告警到 Sentry
    if (kReleaseMode && duration.inMilliseconds > 1000) {
      final severity = duration.inMilliseconds > 2000 ? 'CRITICAL' : 'WARN';
      Sentry.captureMessage(
        '[PERF $severity] $operation took ${duration.inMilliseconds}ms',
        level: severity == 'CRITICAL' ? SentryLevel.error : SentryLevel.warning,
        withScope: (scope) {
          scope.setTag('type', 'performance_alert');
          scope.setTag('operation', operation);
          scope.setTag('severity', severity);
        },
      );
    }
  }

  T monitor<T>(String operation, T Function() fn) {
    return _performanceMonitor.monitor(
      operation,
      PerformanceMetric.functionExecution,
      fn,
    );
  }

  Future<T> monitorAsync<T>(String operation, Future<T> Function() fn) {
    return _performanceMonitor.monitorAsync(
      operation,
      PerformanceMetric.functionExecution,
      fn,
    );
  }

  void reportError(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    _errorReporter.report(message, error, stackTrace);

    if (kReleaseMode && error != null) {
      Sentry.captureException(
        error,
        stackTrace: stackTrace,
        withScope: (scope) {
          scope.setTag('message', message.toString());
        },
      );
    }
  }

  void reportErrorWithContext({
    required dynamic message,
    dynamic error,
    StackTrace? stackTrace,
    Map<String, dynamic>? context,
  }) {
    _errorReporter.reportWithContext(
      message: message,
      error: error,
      stackTrace: stackTrace,
      context: context,
    );

    if (kReleaseMode) {
      Sentry.captureException(
        error ?? message,
        stackTrace: stackTrace,
        withScope: (scope) {
          scope.setTag('message', message.toString());
          if (context != null) {
            context.forEach((key, value) {
              scope.setTag(key, value.toString());
            });
          }
        },
      );
    }
  }

  void configure(
      {LogConfig? logConfig, PerformanceThresholds? perfThresholds}) {
    if (logConfig != null) {
      AppLogger.configure(logConfig);
    }
    if (perfThresholds != null) {
      _performanceMonitor.setThresholds(perfThresholds);
    }
  }

  void setPerformanceThresholds(PerformanceThresholds thresholds) {
    _performanceMonitor.setThresholds(thresholds);
  }

  void setLogFileConfig(LogFileConfig config) {
    _fileManager.configure(config);
  }

  Future<void> cleanupOldLogs() async {
    await _fileManager.cleanupOldLogs();
  }

  Future<Map<String, dynamic>> getLogStats() async {
    return await _fileManager.getLogStats();
  }

  Map<String, dynamic> getSummary() {
    return {
      'performance': _performanceMonitor.getSummary(),
      'errors': _errorReporter.getSummary(),
    };
  }

  Future<void> close() async {
    await _performanceMonitor.close();
    await _errorReporter.close();
    await _fileManager.close();
  }

  // ========== Sentry 相关 ==========

  /// 设置用户
  static Future<void> setUser({
    String? id,
    String? email,
    String? username,
  }) async {
    await Sentry.configureScope((scope) {
      scope.setUser(SentryUser(
        id: id,
        email: email,
        username: username,
      ));
    });
  }

  /// 清除用户
  static Future<void> clearUser() async {
    await Sentry.configureScope((scope) {
      scope.setUser(null);
    });
  }

  /// 设置标签
  static Future<void> setTag(String key, String value) async {
    await Sentry.configureScope((scope) {
      scope.setTag(key, value);
    });
  }

  /// 添加面包屑
  static Future<void> addBreadcrumb({
    required String message,
    String? category,
    Map<String, dynamic>? data,
  }) async {
    await Sentry.addBreadcrumb(
      Breadcrumb(
        message: message,
        category: category ?? 'app',
        data: data,
        timestamp: DateTime.now(),
      ),
    );
  }
}

final logService = LogService.instance;

void assertDebug(dynamic condition, [String? message]) {
  if (kDebugMode) {
    assert(condition is bool ? condition : true, message);
  }
}
