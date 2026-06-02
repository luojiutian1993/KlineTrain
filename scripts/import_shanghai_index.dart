import 'dart:io';
import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:kline_trainer/data/database/app_database.dart';
import 'package:kline_trainer/data/database/tables/index_data_table.dart';

void main(List<String> arguments) async {
  String filePath = '/Users/lin/dev/KlineTrain/shanghai_index_history.csv';
  bool force = false;
  bool verbose = false;

  for (var arg in arguments) {
    if (arg.startsWith('--file=')) {
      filePath = arg.split('=').last;
    } else if (arg == '--force') {
      force = true;
    } else if (arg == '--verbose') {
      verbose = true;
    }
  }

  final importer = ShanghaiIndexImporter();
  final result = await importer.import(
    filePath,
    onProgress: (loaded, total) {
      if (verbose) {
        print(
            '导入进度: $loaded/$total (${((loaded / total) * 100).toStringAsFixed(1)}%)');
      }
    },
    force: force,
  );

  print('\n=== 导入报告 ===');
  print('总行数: ${result.totalRows}');
  print('成功导入: ${result.successCount}');
  print('重复跳过: ${result.duplicateCount}');
  print('失败: ${result.failedCount}');

  if (result.errorMessages.isNotEmpty) {
    print('\n错误详情:');
    for (var error in result.errorMessages.take(5)) {
      print('- $error');
    }
    if (result.errorMessages.length > 5) {
      print('... 还有 ${result.errorMessages.length - 5} 条错误');
    }
  }

  exit(result.failedCount > 0 ? 1 : 0);
}

class ShanghaiIndexImporter {
  final AppDatabase _database = AppDatabase();

  Future<ImportResult> import(
    String filePath, {
    void Function(int loaded, int total)? onProgress,
    bool force = false,
  }) async {
    final result = ImportResult();

    try {
      if (!File(filePath).existsSync()) {
        result.errorMessages.add('文件不存在: $filePath');
        return result;
      }

      final rows = await _parseCsv(filePath);
      result.totalRows = rows.length;

      if (rows.isEmpty) {
        result.errorMessages.add('CSV文件为空或无法解析');
        return result;
      }

      if (force) {
        await _clearExistingData();
      }

      await _insertBatch(rows, onProgress, result);
    } catch (e) {
      result.errorMessages.add('导入过程发生错误: $e');
    } finally {
      await _database.close();
    }

    return result;
  }

  Future<List<Map<String, dynamic>>> _parseCsv(String filePath) async {
    final file = File(filePath);
    final contents = await file.readAsString();
    final csv = CsvToListConverter().convert(contents);

    final headers = csv[0].map((e) => e.toString().toLowerCase()).toList();
    final rows = <Map<String, dynamic>>[];

    for (int i = 1; i < csv.length; i++) {
      final row = csv[i];
      final map = <String, dynamic>{};

      for (int j = 0; j < headers.length && j < row.length; j++) {
        map[headers[j]] = row[j];
      }

      if (_validateRow(map)) {
        rows.add(map);
      }
    }

    return rows;
  }

  bool _validateRow(Map<String, dynamic> row) {
    if (row['date'] == null || row['date'].toString().isEmpty) return false;
    if (row['open'] == null || _parseDouble(row['open']) == null) return false;
    if (row['close'] == null || _parseDouble(row['close']) == null)
      return false;
    if (row['high'] == null || _parseDouble(row['high']) == null) return false;
    if (row['low'] == null || _parseDouble(row['low']) == null) return false;
    if (row['volume'] == null || _parseDouble(row['volume']) == null)
      return false;

    final open = _parseDouble(row['open'])!;
    final close = _parseDouble(row['close'])!;
    final high = _parseDouble(row['high'])!;
    final low = _parseDouble(row['low'])!;
    final volume = _parseDouble(row['volume'])!;

    if (open <= 0 || close <= 0 || high <= 0 || low <= 0) return false;
    if (high < open || high < close) return false;
    if (low > open || low > close) return false;
    if (volume < 0) return false;

    return true;
  }

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    final str = value.toString().trim();
    return double.tryParse(str);
  }

  Future<void> _clearExistingData() async {
    await _database.delete(_database.indexData).go();
  }

  Future<void> _insertBatch(
    List<Map<String, dynamic>> rows,
    void Function(int loaded, int total)? onProgress,
    ImportResult result,
  ) async {
    const batchSize = 500;

    for (int i = 0; i < rows.length; i += batchSize) {
      final batchRows = rows.sublist(
          i, i + batchSize > rows.length ? rows.length : i + batchSize);

      await _database.transaction(() async {
        for (final row in batchRows) {
          try {
            final indexData = IndexDataCompanion(
              symbol: const Value('000001.XSHG'),
              period: const Value('day'),
              tradeDate: Value(row['date'].toString()),
              open: Value(_parseDouble(row['open'])!),
              close: Value(_parseDouble(row['close'])!),
              high: Value(_parseDouble(row['high'])!),
              low: Value(_parseDouble(row['low'])!),
              volume: Value(_parseDouble(row['volume'])!),
            );

            try {
              await _database
                  .into(_database.indexData)
                  .insertOnConflictUpdate(indexData);
              result.successCount++;
            } catch (_) {
              result.duplicateCount++;
            }
          } catch (e) {
            result.failedCount++;
            result.errorMessages
                .add('第${i + batchRows.indexOf(row) + 1}行导入失败: $e');
          }
        }
      });

      onProgress?.call(i + batchRows.length, rows.length);
    }
  }
}

class ImportResult {
  int totalRows = 0;
  int successCount = 0;
  int failedCount = 0;
  int duplicateCount = 0;
  List<String> errorMessages = [];
}
