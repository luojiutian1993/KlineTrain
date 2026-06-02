import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/index_repository.dart';
import '../data/services/database_service.dart';

final globalIndexRepository = IndexRepository(
  DatabaseService.instance.dbPath,
);

final indexRepositoryProvider = Provider<IndexRepository>((ref) {
  print('📦 IndexRepository 使用全局单例，共享缓存');
  return globalIndexRepository;
});
