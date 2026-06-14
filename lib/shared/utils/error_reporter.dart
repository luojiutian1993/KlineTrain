import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'log_file_manager.dart';

enum ErrorSeverity {
  low,
  medium,
  high,
  critical,
}

class ErrorRecord {
  final String message;
  final dynamic error;
  final StackTrace? stackTrace;
  DateTime timestamp;
  final ErrorSeverity severity;
  Map<String, dynamic>? context;
  int occurrenceCount;

  ErrorRecord({
    required this.message,
    this.error,
    this.stackTrace,
    this.severity = ErrorSeverity.medium,
    this.context,
  })  : timestamp = DateTime.now(),
        occurrenceCount = 1;

  Map<String, dynamic> toJson() {
    return {
      'message': message,
      'error': error?.toString(),
      'stack_trace': stackTrace?.toString(),
      'timestamp': timestamp.toIso8601String(),
      'severity': severity.name,
      'context': context,
      'occurrence_count': occurrenceCount,
    };
  }
}

String _getErrorKey(String message, dynamic error) {
  final errorType = error.runtimeType.toString();
  return '$errorType:$message';
}

class ErrorReporter {
  static ErrorReporter? _instance;
  final Map<String, ErrorRecord> _errors = {};
  final int _maxErrors = 100;
  Timer? _persistTimer;
  String? _logFilePath;
  final LogFileManager _fileManager;

  ErrorReporter._() : _fileManager = logFileManager {
    _init();
  }

  static ErrorReporter get instance {
    _instance ??= ErrorReporter._();
    return _instance!;
  }

  static void initialize() {
    _instance = ErrorReporter._();
  }

  Future<void> _init() async {
    try {
      final docDir = await getApplicationDocumentsDirectory();
      _logFilePath = '${docDir.path}/errors/errors.log';
      _startPersistTimer();
    } catch (e) {
      // ignore
    }
  }

  void _startPersistTimer() {
    _persistTimer?.cancel();
    _persistTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      _persistErrors();
    });
  }

  void report(dynamic message, [dynamic error, StackTrace? stackTrace]) {
    final key = _getErrorKey(message.toString(), error);

    if (_errors.containsKey(key)) {
      final record = _errors[key]!;
      record.occurrenceCount++;
      record.timestamp = DateTime.now();
    } else {
      _errors[key] = ErrorRecord(
        message: message.toString(),
        error: error,
        stackTrace: stackTrace,
        severity: _determineSeverity(error),
      );
    }

    if (_errors.length > _maxErrors) {
      final oldestKey = _errors.entries
          .reduce(
              (a, b) => a.value.timestamp.isBefore(b.value.timestamp) ? a : b)
          .key;
      _errors.remove(oldestKey);
    }

    if (_errors[key]?.severity == ErrorSeverity.critical) {
      _persistErrors();
    }
  }

  ErrorSeverity _determineSeverity(dynamic error) {
    if (error is OutOfMemoryError) return ErrorSeverity.critical;
    if (error is SocketException) return ErrorSeverity.high;
    if (error is FormatException) return ErrorSeverity.medium;
    return ErrorSeverity.low;
  }

  void reportWithContext({
    required dynamic message,
    dynamic error,
    StackTrace? stackTrace,
    Map<String, dynamic>? context,
  }) {
    final key = _getErrorKey(message.toString(), error);

    if (_errors.containsKey(key)) {
      final record = _errors[key]!;
      record.occurrenceCount++;
      record.timestamp = DateTime.now();
      if (context != null) {
        record.context = context;
      }
    } else {
      _errors[key] = ErrorRecord(
        message: message.toString(),
        error: error,
        stackTrace: stackTrace,
        severity: _determineSeverity(error),
        context: context,
      );
    }
  }

  Future<void> _persistErrors() async {
    if (_errors.isEmpty || _logFilePath == null) return;

    try {
      for (final record in _errors.values) {
        await _fileManager.write(_logFilePath!, jsonEncode(record.toJson()));
      }
    } catch (e) {
      // ignore
    }
  }

  Map<String, dynamic> getSummary() {
    final summary = <String, dynamic>{
      'total_errors': _errors.length,
      'critical_count': _errors.values
          .where((e) => e.severity == ErrorSeverity.critical)
          .length,
      'high_count':
          _errors.values.where((e) => e.severity == ErrorSeverity.high).length,
      'errors': _errors.values.map((e) => e.toJson()).toList(),
    };
    return summary;
  }

  Future<String?> exportLogs() async {
    if (_logFilePath == null) return null;

    try {
      final file = File(_logFilePath!);
      return file.readAsString();
    } catch (e) {
      return null;
    }
  }

  void clear() {
    _errors.clear();
  }

  Future<void> close() async {
    _persistTimer?.cancel();
    await _persistErrors();
  }
}

final errorReporter = ErrorReporter.instance;
