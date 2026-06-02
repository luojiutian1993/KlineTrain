import 'dart:io';

/// 数据库同步脚本
/// 确保本地数据库、assets数据库保持一致
void main(List<String> args) async {
  print('========================================');
  print('      数据库同步工具 v1.0');
  print('========================================');

  // 路径配置
  final projectRoot = Directory.current.path;
  final localDbPath = '$projectRoot/lib/data/database/stock_data.db';
  final assetsDbPath = '$projectRoot/assets/data/stock_data/stock_data.db';
  
  print('\n📁 项目根目录: $projectRoot');
  print('📁 本地数据库: $localDbPath');
  print('📁 assets数据库: $assetsDbPath');

  // 检查本地数据库是否存在
  final localDbFile = File(localDbPath);
  final assetsDbFile = File(assetsDbPath);

  if (!localDbFile.existsSync()) {
    print('❌ 本地数据库不存在: $localDbPath');
    return;
  }

  if (!assetsDbFile.existsSync()) {
    print('❌ assets数据库不存在: $assetsDbPath');
    return;
  }

  // 获取文件大小
  final localSize = localDbFile.lengthSync();
  final assetsSize = assetsDbFile.lengthSync();

  print('\n📊 数据库大小对比:');
  print('   本地数据库: ${_formatSize(localSize)}');
  print('   assets数据库: ${_formatSize(assetsSize)}');

  // 比较两个数据库
  if (localSize == assetsSize) {
    print('✅ 本地数据库与assets数据库大小相同');
    
    // 检查index_data表数据
    await _checkIndexData(localDbPath, '本地数据库');
    await _checkIndexData(assetsDbPath, 'assets数据库');
  } else {
    print('❌ 数据库大小不一致!');
    print('   本地数据库大小: $localSize bytes');
    print('   assets数据库大小: $assetsSize bytes');

    // 询问是否同步
    print('\n是否将本地数据库同步到assets? (y/n)');
    final input = stdin.readLineSync();
    if (input?.toLowerCase() == 'y') {
      await _copyDatabase(localDbPath, assetsDbPath);
      print('✅ 同步完成!');
    } else {
      print('⚠️ 取消同步');
    }
  }

  print('\n========================================');
}

/// 格式化文件大小
String _formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

/// 检查index_data表数据
Future<void> _checkIndexData(String dbPath, String name) async {
  try {
    final result = await Process.run('sqlite3', [dbPath, 'SELECT COUNT(*) FROM index_data;']);
    if (result.exitCode == 0) {
      final count = int.tryParse(result.stdout.toString().trim()) ?? 0;
      print('   $name index_data记录数: $count');
    } else {
      print('   ❌ 无法查询 $name: ${result.stderr}');
    }
  } catch (e) {
    print('   ❌ 查询失败: $e');
  }
}

/// 复制数据库
Future<void> _copyDatabase(String source, String destination) async {
  try {
    print('📤 正在复制数据库...');
    final sourceFile = File(source);
    final destFile = File(destination);
    
    // 备份目标文件
    if (destFile.existsSync()) {
      final backupPath = '$destination.bak';
      await destFile.copy(backupPath);
      print('   📋 已备份到: $backupPath');
    }
    
    await sourceFile.copy(destination);
    print('   ✅ 复制成功');
  } catch (e) {
    print('   ❌ 复制失败: $e');
  }
}