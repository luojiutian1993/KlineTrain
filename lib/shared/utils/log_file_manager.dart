import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class LogFileConfig {
  final int maxFileSizeMB;
  final int maxFileCount;
  final int maxAgeDays;

  const LogFileConfig({
    this.maxFileSizeMB = 10,
    this.maxFileCount = 7,
    this.maxAgeDays = 7,
  });

  int get maxFileSizeBytes => maxFileSizeMB * 1024 * 1024;
}

class LogFileManager {
  static LogFileManager? _instance;
  final Map<String, IOSink> _sinks = {};
  Timer? _cleanupTimer;
  LogFileConfig _config;

  LogFileManager._() : _config = const LogFileConfig() {
    _startCleanupTimer();
  }

  static LogFileManager get instance {
    _instance ??= LogFileManager._();
    return _instance!;
  }

  void configure(LogFileConfig config) {
    _config = config;
  }

  void _startCleanupTimer() {
    _cleanupTimer?.cancel();
    _cleanupTimer = Timer.periodic(const Duration(hours: 6), (_) {
      cleanupOldLogs();
    });
  }

  Future<IOSink> getSink(String filePath) async {
    if (_sinks.containsKey(filePath)) {
      final file = File(filePath);
      if (await file.exists() &&
          await file.length() > _config.maxFileSizeBytes) {
        await _rotateLog(filePath);
      }
      return _sinks[filePath]!;
    }

    await _ensureDirectoryExists(filePath);
    final file = File(filePath);

    if (await file.exists() && await file.length() > _config.maxFileSizeBytes) {
      await _rotateLog(filePath);
    }

    _sinks[filePath] = file.openWrite(mode: FileMode.append);
    return _sinks[filePath]!;
  }

  Future<void> _ensureDirectoryExists(String filePath) async {
    final dir = Directory(filePath).parent;
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
  }

  Future<void> _rotateLog(String filePath) async {
    _sinks[filePath]?.close();
    _sinks.remove(filePath);

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final rotatedPath = '$filePath.$timestamp';

    final file = File(filePath);
    if (await file.exists()) {
      await file.rename(rotatedPath);
    }

    await _cleanupOldRotatedFiles(filePath);
  }

  Future<void> _cleanupOldRotatedFiles(String basePath) async {
    final dir = Directory(basePath).parent;

    try {
      final entities = await dir.list().toList();
      final rotatedFiles = entities.whereType<File>().where((f) {
        return f.path.startsWith('$basePath.');
      }).toList();

      rotatedFiles.sort((a, b) => b.path.compareTo(a.path));

      if (rotatedFiles.length >= _config.maxFileCount) {
        final toDelete = rotatedFiles.skip(_config.maxFileCount);
        for (final file in toDelete) {
          await file.delete();
        }
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> write(String filePath, String content) async {
    final sink = await getSink(filePath);
    sink.writeln(content);
    await sink.flush();
  }

  Future<void> cleanupOldLogs() async {
    final docDir = await getApplicationDocumentsDirectory();

    await _cleanupDirectory('${docDir.path}/errors');
    await _cleanupDirectory('${docDir.path}/performance');
  }

  Future<void> _cleanupDirectory(String dirPath) async {
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;

      final now = DateTime.now();
      final cutoff = now.subtract(Duration(days: _config.maxAgeDays));

      final files = await dir.list().toList();
      for (final entity in files) {
        if (entity is File) {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        }
      }

      final fileName = dirPath.split('/').last;
      await _cleanupOldRotatedFiles('$dirPath/$fileName.log');
    } catch (e) {
      // ignore
    }
  }

  Future<Map<String, dynamic>> getLogStats() async {
    final docDir = await getApplicationDocumentsDirectory();
    final stats = <String, dynamic>{};

    await _addLogDirStats(stats, '${docDir.path}/errors');
    await _addLogDirStats(stats, '${docDir.path}/performance');

    return stats;
  }

  Future<void> _addLogDirStats(
      Map<String, dynamic> stats, String dirPath) async {
    final key = dirPath.split('/').last;
    try {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        stats[key] = {'count': 0, 'totalSize': 0};
        return;
      }

      final files = await dir.list().toList();
      int totalSize = 0;
      for (final file in files.whereType<File>()) {
        totalSize += await file.length();
      }

      stats[key] = {
        'count': files.whereType<File>().length,
        'totalSize': totalSize,
        'totalSizeMB': (totalSize / 1024 / 1024).toStringAsFixed(2),
      };
    } catch (e) {
      stats[key] = {'count': 0, 'totalSize': 0};
    }
  }

  Future<void> close() async {
    _cleanupTimer?.cancel();
    for (final sink in _sinks.values) {
      await sink.close();
    }
    _sinks.clear();
  }
}

final logFileManager = LogFileManager.instance;
