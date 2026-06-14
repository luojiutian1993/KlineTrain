import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

enum LogLevel {
  debug,
  info,
  warn,
  error,
}

class LogConfig {
  final LogLevel minLevel;
  final bool enableJsonOutput;
  final bool enableFileLogging;

  const LogConfig({
    this.minLevel = LogLevel.info,
    this.enableJsonOutput = false,
    this.enableFileLogging = false,
  });

  static const LogConfig development = LogConfig(
    minLevel: LogLevel.debug,
    enableJsonOutput: false,
    enableFileLogging: false,
  );

  static const LogConfig production = LogConfig(
    minLevel: LogLevel.info,
    enableJsonOutput: true,
    enableFileLogging: true,
  );
}

class AppLogger {
  final Logger _logger;
  final LogConfig _config;
  final String? _tag;

  AppLogger({
    LogConfig? config,
    String? tag,
  })  : _config = config ?? _defaultConfig,
        _tag = tag,
        _logger = Logger(
          printer: (config?.enableJsonOutput ?? false)
              ? PrettyPrinter(methodCount: 0)
              : PrettyPrinter(
                  methodCount: 2,
                  errorMethodCount: 8,
                  lineLength: 120,
                  colors: true,
                  printEmojis: true,
                  dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
                ),
        );

  static LogConfig _defaultConfig =
      kReleaseMode ? LogConfig.production : LogConfig.development;

  static void configure(LogConfig config) {
    _defaultConfig = config;
  }

  void d(dynamic message) {
    if (_shouldLog(LogLevel.debug)) {
      _logger.d(_formatMessage(message));
    }
  }

  void i(dynamic message) {
    if (_shouldLog(LogLevel.info)) {
      _logger.i(_formatMessage(message));
    }
  }

  void w(dynamic message) {
    if (_shouldLog(LogLevel.warn)) {
      _logger.w(_formatMessage(message));
    }
  }

  void e(dynamic message, {dynamic error, StackTrace? stackTrace}) {
    if (_shouldLog(LogLevel.error)) {
      _logger.e(_formatMessage(message), error: error, stackTrace: stackTrace);
    }
  }

  void perf(String operation, Duration duration,
      [Map<String, dynamic>? metadata]) {
    if (_shouldLog(LogLevel.info)) {
      final msg = '[PERF] $operation took ${duration.inMilliseconds}ms';
      _logger.i(metadata != null ? '$msg | $metadata' : msg);
    }
  }

  bool _shouldLog(LogLevel level) {
    return level.index >= _config.minLevel.index;
  }

  dynamic _formatMessage(dynamic message) {
    if (_tag != null) {
      return '[$_tag] $message';
    }
    return message;
  }
}

final appLogger = AppLogger();

AppLogger createLogger(String tag) {
  return AppLogger(tag: tag);
}
