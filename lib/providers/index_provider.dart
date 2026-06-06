import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/index_repository.dart';

final indexRepositoryProvider = Provider<IndexRepository>((ref) {
  // IndexRepository 使用全局缓存（通过 IndexDataCacheManager 共享数据）
  return IndexRepository();
});
