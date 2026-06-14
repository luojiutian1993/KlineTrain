import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'log_service.dart';

class SentryService {
  static SentryService? _instance;
  static bool _initialized = false;

  SentryService._();

  static SentryService get instance {
    _instance ??= SentryService._();
    return _instance!;
  }

  /// 初始化 Sentry
  static Future<void> initialize({
    required String dsn,
    String? environment,
    String? release,
    double tracesSampleRate = 0.1,
  }) async {
    if (_initialized) return;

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
      appRunner: () => logService.info('Sentry initialized'),
    );

    _initialized = true;
  }

  /// 报告错误
  static Future<void> reportError({
    required Object error,
    StackTrace? stackTrace,
    Map<String, String>? tags,
  }) async {
    await Sentry.captureException(
      error,
      stackTrace: stackTrace,
      withScope: (scope) {
        if (tags != null) {
          tags.forEach((key, value) => scope.setTag(key, value));
        }
      },
    );
  }

  /// 报告消息
  static Future<void> reportMessage(
    String message, {
    SentryLevel level = SentryLevel.info,
  }) async {
    await Sentry.captureMessage(
      message,
      level: level,
    );
  }

  /// 报告性能告警
  static Future<void> reportPerformanceAlert({
    required String operation,
    required int durationMs,
    required String severity,
  }) async {
    final level =
        severity == 'CRITICAL' ? SentryLevel.error : SentryLevel.warning;

    await Sentry.captureMessage(
      '[PERF $severity] $operation took ${durationMs}ms',
      level: level,
      withScope: (scope) {
        scope.setTag('type', 'performance_alert');
        scope.setTag('operation', operation);
        scope.setTag('severity', severity);
      },
    );
  }

  /// 设置用户上下文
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

  /// 清除用户上下文
  static Future<void> clearUser() async {
    await Sentry.configureScope((scope) {
      scope.setUser(null);
    });
  }

  /// 添加标签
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

  /// 开始事务（性能追踪）
  static ISentrySpan startTransaction(
    String name,
    String operation, {
    String? description,
  }) {
    return Sentry.startTransaction(
      name,
      operation,
      description: description,
    );
  }

  /// 性能追踪装饰器（同步）
  static T trace<T>(
    String name,
    String operation,
    T Function() fn,
  ) {
    final transaction = Sentry.startTransaction(name, operation);

    try {
      final result = fn();
      transaction.status = SpanStatus.ok();
      return result;
    } catch (e, stackTrace) {
      transaction.status = SpanStatus.internalError();
      reportError(
        error: e,
        stackTrace: stackTrace,
        tags: {'operation': operation},
      );
      rethrow;
    } finally {
      transaction.finish();
    }
  }

  /// 性能追踪装饰器（异步）
  static Future<T> traceAsync<T>(
    String name,
    String operation,
    Future<T> Function() fn,
  ) async {
    final transaction = Sentry.startTransaction(name, operation);

    try {
      final result = await fn();
      transaction.status = SpanStatus.ok();
      return result;
    } catch (e, stackTrace) {
      transaction.status = SpanStatus.internalError();
      await reportError(
        error: e,
        stackTrace: stackTrace,
        tags: {'operation': operation},
      );
      rethrow;
    } finally {
      await transaction.finish();
    }
  }
}
