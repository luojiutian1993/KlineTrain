import 'dart:io';

void main(List<String> arguments) {
  String filePath = '/Users/lin/dev/KlineTrain/shanghai_index_history.csv';
  String dbPath = '/Users/lin/dev/KlineTrain/lib/data/database/stock_data.db';
  
  for (var arg in arguments) {
    if (arg.startsWith('--file=')) {
      filePath = arg.split('=').last;
    } else if (arg.startsWith('--db=')) {
      dbPath = arg.split('=').last;
    }
  }

  print('📥 CSV文件: $filePath');
  print('📦 数据库: $dbPath');
  
  if (!File(filePath).existsSync()) {
    print('❌ CSV文件不存在: $filePath');
    exit(1);
  }

  final csvFile = File(filePath);
  final lines = csvFile.readAsLinesSync();
  
  if (lines.isEmpty) {
    print('❌ CSV文件为空');
    exit(1);
  }
  
  final headers = lines[0].split(',').map((e) => e.trim().toLowerCase()).toList();
  final rows = lines.sublist(1);
  
  print('📊 读取到 ${rows.length} 行数据');
  
  int successCount = 0;
  int failedCount = 0;
  
  for (int i = 0; i < rows.length; i++) {
    final line = rows[i];
    final values = _parseCsvLine(line);
    
    if (values.length < headers.length) {
      failedCount++;
      continue;
    }
    
    final rowMap = <String, String>{};
    for (int j = 0; j < headers.length && j < values.length; j++) {
      rowMap[headers[j]] = values[j];
    }
    
    if (!_validateRow(rowMap)) {
      failedCount++;
      continue;
    }
    
    successCount++;
    
    if ((i + 1) % 1000 == 0) {
      print('🔄 已验证 ${i + 1}/${rows.length} 行');
    }
  }
  
  print('\n=== 验证报告 ===');
  print('总行数: ${rows.length}');
  print('验证通过: $successCount');
  print('验证失败: $failedCount');
  
  if (failedCount > 0) {
    print('❌ 存在验证失败的行，请检查数据格式');
    exit(1);
  }
  
  print('\n✅ 数据验证完成，准备导入数据库...');
}

List<String> _parseCsvLine(String line) {
  final result = <String>[];
  final buffer = StringBuffer();
  bool inQuotes = false;
  
  for (int i = 0; i < line.length; i++) {
    final char = line[i];
    
    if (char == '"') {
      inQuotes = !inQuotes;
    } else if (char == ',' && !inQuotes) {
      result.add(buffer.toString().trim());
      buffer.clear();
    } else {
      buffer.write(char);
    }
  }
  result.add(buffer.toString().trim());
  
  return result;
}

bool _validateRow(Map<String, String> row) {
  if (!row.containsKey('date') || row['date']!.isEmpty) return false;
  if (!row.containsKey('open') || row['open']!.isEmpty) return false;
  if (!row.containsKey('close') || row['close']!.isEmpty) return false;
  if (!row.containsKey('high') || row['high']!.isEmpty) return false;
  if (!row.containsKey('low') || row['low']!.isEmpty) return false;
  if (!row.containsKey('volume') || row['volume']!.isEmpty) return false;
  
  try {
    final open = double.parse(row['open']!);
    final close = double.parse(row['close']!);
    final high = double.parse(row['high']!);
    final low = double.parse(row['low']!);
    final volume = double.parse(row['volume']!);
    
    if (open <= 0 || close <= 0 || high <= 0 || low <= 0) return false;
    if (high < open || high < close) return false;
    if (low > open || low > close) return false;
    if (volume < 0) return false;
  } catch (_) {
    return false;
  }
  
  return true;
}