/// 统一缓存管理器
///
/// 提供统一的缓存接口，支持：
/// - 多命名空间隔离
/// - LRU/LFU/TTL 淘汰策略
/// - 容量限制
/// - 命中率统计
/// - 缓存预热和失效机制
///
/// 使用方式：
/// ```dart
/// // 初始化
/// UnifiedCacheManager().initialize({
///   CacheNamespace.indexData: CacheConfig(...),
///   CacheNamespace.indicator: CacheConfig(...),
/// });
///
/// // 使用
/// final cached = UnifiedCacheManager().get('index_data', 'key');
/// UnifiedCacheManager().set('index_data', 'key', value);
/// ```
library;

import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

// ============================================================================
// 公共配置和枚举
// ============================================================================

/// 淘汰策略
enum EvictionPolicy {
  /// 最近最少使用
  lru,

  /// 最不经常使用
  lfu,

  /// 时间过期优先
  ttl,

  /// 内存大小限制优先
  size,
}

/// 缓存配置
class CacheConfig {
  /// 最大条目数
  final int maxSize;

  /// 最大内存占用（MB）
  final int maxMemoryMB;

  /// 默认TTL
  final Duration defaultTtl;

  /// 淘汰策略
  final EvictionPolicy policy;

  /// 是否启用预热
  final bool enablePreheat;

  /// 是否启用统计
  final bool enableStats;

  const CacheConfig({
    this.maxSize = 1000,
    this.maxMemoryMB = 100,
    this.defaultTtl = const Duration(hours: 1),
    this.policy = EvictionPolicy.lru,
    this.enablePreheat = false,
    this.enableStats = true,
  });
}

/// 缓存命名空间
class CacheNamespace {
  static const String indexData = 'index_data';
  static const String indicator = 'indicator';
  static const String periodKline = 'period_kline';
  static const String replay = 'replay';
  static const String amplitude = 'amplitude';
  static const String user = 'user';
  static const String session = 'session';
}

// ============================================================================
// 缓存条目
// ============================================================================

/// 缓存条目
@visibleForTesting
class CacheEntry {
  /// 缓存键
  final String key;

  /// 缓存值
  final dynamic value;

  /// 创建时间
  final DateTime createdAt;

  /// TTL
  final Duration ttl;

  /// 估算的内存占用（KB）
  final int estimatedSizeKB;

  /// 访问次数
  int accessCount = 0;

  /// 最后访问时间
  DateTime lastAccessedAt;

  CacheEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.ttl,
    this.estimatedSizeKB = 1,
  }) : lastAccessedAt = createdAt;

  /// 更新访问时间
  void touch() {
    accessCount++;
    lastAccessedAt = DateTime.now();
  }

  /// 是否过期
  bool get isExpired {
    if (ttl == Duration.zero) return false; // 永久缓存
    return DateTime.now().difference(createdAt) > ttl;
  }
}

// ============================================================================
// 缓存区域
// ============================================================================

/// 缓存区域
@visibleForTesting
class CacheRegion {
  /// 命名空间
  final String namespace;

  /// 配置
  final CacheConfig config;

  /// 缓存数据
  final Map<String, CacheEntry> _cache = {};

  /// 访问顺序（用于LRU）
  final LinkedHashMap<String, CacheEntry> _accessOrder = LinkedHashMap();

  CacheRegion({
    required this.namespace,
    required this.config,
  });

  /// 获取缓存
  T? get<T>(String key) {
    final entry = _cache[key];
    if (entry == null) return null;

    // 检查TTL
    if (entry.isExpired) {
      _removeEntry(key);
      return null;
    }

    // 更新访问顺序
    entry.touch();
    _updateAccessOrder(key);

    return entry.value as T;
  }

  /// 设置缓存
  void set<T>(String key, T value, {Duration? ttl}) {
    final entry = CacheEntry(
      key: key,
      value: value,
      createdAt: DateTime.now(),
      ttl: ttl ?? config.defaultTtl,
      estimatedSizeKB: _estimateSize(value),
    );

    _cache[key] = entry;
    _accessOrder[key] = entry;

    // 淘汰检查
    _evictIfNeeded();
  }

  /// 删除缓存
  void remove(String key) {
    _removeEntry(key);
  }

  /// 清空缓存
  void clear() {
    _cache.clear();
    _accessOrder.clear();
  }

  /// 按前缀清理
  void clearByPrefix(String prefix) {
    final keysToRemove =
        _cache.keys.where((k) => k.startsWith(prefix)).toList();
    for (final key in keysToRemove) {
      _removeEntry(key);
    }
  }

  /// 获取缓存数量
  int get size => _cache.length;

  /// 估算内存占用（KB）
  int get estimatedMemoryKB =>
      _cache.values.fold(0, (sum, e) => sum + e.estimatedSizeKB);

  /// 估算内存占用（MB）
  int get estimatedMemoryMB => (estimatedMemoryKB / 1024).ceil();

  /// 检查是否存在
  bool containsKey(String key) => _cache.containsKey(key);

  /// 获取所有键
  Set<String> get keys => _cache.keys.toSet();

  void _removeEntry(String key) {
    _cache.remove(key);
    _accessOrder.remove(key);
  }

  void _updateAccessOrder(String key) {
    final entry = _cache[key];
    if (entry != null) {
      _accessOrder.remove(key);
      _accessOrder[key] = entry;
    }
  }

  void _evictIfNeeded() {
    // 按条目数淘汰
    while (_cache.length > config.maxSize) {
      _evictOne();
    }

    // 按内存大小淘汰
    while (estimatedMemoryMB > config.maxMemoryMB) {
      _evictOne();
    }
  }

  void _evictOne() {
    if (_cache.isEmpty) return;

    switch (config.policy) {
      case EvictionPolicy.lru:
        // 淘汰最久未访问的
        final oldestKey = _accessOrder.keys.first;
        _removeEntry(oldestKey);
        break;
      case EvictionPolicy.lfu:
        // 淘汰访问次数最少的
        final leastUsed = _cache.values
            .reduce((a, b) => a.accessCount < b.accessCount ? a : b);
        _removeEntry(leastUsed.key);
        break;
      case EvictionPolicy.ttl:
        // 优先淘汰过期的
        final expired = _cache.values.where((e) => e.isExpired).toList();
        if (expired.isNotEmpty) {
          _removeEntry(expired.first.key);
        } else {
          // 无过期条目，按LRU淘汰
          final oldestKey = _accessOrder.keys.first;
          _removeEntry(oldestKey);
        }
        break;
      case EvictionPolicy.size:
        // 淘汰占用内存最大的
        final largest = _cache.values
            .reduce((a, b) => a.estimatedSizeKB > b.estimatedSizeKB ? a : b);
        _removeEntry(largest.key);
        break;
    }
  }

  int _estimateSize(dynamic value) {
    // 简化估算：根据类型估算内存占用
    if (value is List) {
      return (value.length * 10).ceil(); // 每条约10KB
    }
    if (value is Map) {
      return (value.length * 5).ceil(); // 每条约5KB
    }
    return 1; // 其他类型默认1KB
  }
}

// ============================================================================
// 缓存统计
// ============================================================================

/// 缓存统计
class CacheStats {
  final String namespace;
  int hits = 0;
  int misses = 0;
  int sets = 0;
  int evictions = 0;
  int currentSize = 0;

  CacheStats(this.namespace);

  /// 命中率
  double get hitRate {
    final total = hits + misses;
    if (total == 0) return 0;
    return (hits / total) * 100;
  }

  Map<String, dynamic> toJson() {
    return {
      'namespace': namespace,
      'hits': hits,
      'misses': misses,
      'sets': sets,
      'evictions': evictions,
      'currentSize': currentSize,
      'hitRate': double.parse(hitRate.toStringAsFixed(2)),
    };
  }
}

/// 内存使用情况
class MemoryUsage {
  final int totalEntries;
  final int estimatedMemoryMB;
  final Map<String, int> regions;

  MemoryUsage({
    required this.totalEntries,
    required this.estimatedMemoryMB,
    required this.regions,
  });

  Map<String, dynamic> toJson() {
    return {
      'totalEntries': totalEntries,
      'estimatedMemoryMB': estimatedMemoryMB,
      'regions': regions,
    };
  }
}

// ============================================================================
// 缓存预热任务
// ============================================================================

/// 预热任务
@visibleForTesting
abstract class PreheatTask {
  final String name;
  final String namespace;

  PreheatTask({required this.name, required this.namespace});

  Future<void> execute(Map<String, CacheRegion> regions);
}

// ============================================================================
// 缓存失效规则
// ============================================================================

/// 失效规则
@visibleForTesting
abstract class InvalidationRule {
  final String namespace;

  InvalidationRule({required this.namespace});

  bool shouldInvalidate(String source, dynamic data);
  void invalidate(
      String namespace, String prefix, Map<String, CacheRegion> regions);
}

// ============================================================================
// 统一缓存管理器
// ============================================================================

/// 统一缓存管理器
///
/// 单例模式，提供统一的缓存接口。
///
/// 使用方式：
/// ```dart
/// // 初始化（在 main.dart 中）
/// await UnifiedCacheManager().initialize();
///
/// // 获取缓存
/// final value = UnifiedCacheManager().get<String>('namespace', 'key');
///
/// // 设置缓存
/// UnifiedCacheManager().set('namespace', 'key', value, ttl: Duration(hours: 1));
///
/// // 获取或计算
/// final value = await UnifiedCacheManager().getOrCompute(
///   'namespace',
///   'key',
///   () => computeValue(),
/// );
/// ```
class UnifiedCacheManager {
  static final UnifiedCacheManager _instance = UnifiedCacheManager._internal();
  factory UnifiedCacheManager() => _instance;

  bool _initialized = false;
  final Map<String, CacheRegion> _regions = {};
  final Map<String, CacheStats> _stats = {};
  final List<PreheatTask> _preheatTasks = [];
  final List<InvalidationRule> _invalidationRules = [];

  UnifiedCacheManager._internal();

  /// 是否已初始化
  bool get isInitialized => _initialized;

  /// 初始化缓存区域
  ///
  /// 应在应用启动时调用。
  ///
  /// 示例：
  /// ```dart
  /// await UnifiedCacheManager().initialize();
  /// ```
  Future<void> initialize({
    Map<String, CacheConfig>? customConfigs,
  }) async {
    if (_initialized) {
      logService.debug('[UnifiedCacheManager] 已初始化，跳过');
      return;
    }

    // 默认配置
    final configs = customConfigs ?? _defaultConfigs;

    // 创建缓存区域
    for (final entry in configs.entries) {
      _regions[entry.key] = CacheRegion(
        namespace: entry.key,
        config: entry.value,
      );
      _stats[entry.key] = CacheStats(entry.key);
    }

    _initialized = true;
    logService.info('[UnifiedCacheManager] 初始化完成，共 ${_regions.length} 个缓存区域');
  }

  /// 默认配置
  Map<String, CacheConfig> get _defaultConfigs => {
        CacheNamespace.indexData: const CacheConfig(
          maxSize: 5000,
          maxMemoryMB: 50,
          defaultTtl: Duration(days: 1),
          policy: EvictionPolicy.lru,
          enablePreheat: true,
        ),
        CacheNamespace.indicator: const CacheConfig(
          maxSize: 200,
          maxMemoryMB: 20,
          defaultTtl: Duration(hours: 1),
          policy: EvictionPolicy.lru,
        ),
        CacheNamespace.periodKline: const CacheConfig(
          maxSize: 100,
          maxMemoryMB: 100,
          defaultTtl: Duration(minutes: 30),
          policy: EvictionPolicy.lru,
        ),
        CacheNamespace.replay: const CacheConfig(
          maxSize: 50,
          maxMemoryMB: 200,
          defaultTtl: Duration.zero, // 永久
          policy: EvictionPolicy.lfu,
        ),
        CacheNamespace.amplitude: const CacheConfig(
          maxSize: 5000,
          maxMemoryMB: 10,
          defaultTtl: Duration(days: 1),
          policy: EvictionPolicy.ttl,
        ),
        CacheNamespace.user: const CacheConfig(
          maxSize: 10,
          maxMemoryMB: 1,
          defaultTtl: Duration.zero, // 永久
          policy: EvictionPolicy.lru,
        ),
        CacheNamespace.session: const CacheConfig(
          maxSize: 100,
          maxMemoryMB: 50,
          defaultTtl: Duration(days: 1),
          policy: EvictionPolicy.ttl,
        ),
      };

  /// 获取缓存
  T? get<T>(String namespace, String key) {
    final region = _regions[namespace];
    if (region == null) {
      logService.warn('[UnifiedCacheManager] 未知命名空间: $namespace');
      return null;
    }

    final value = region.get<T>(key);

    // 记录统计
    if (region.config.enableStats) {
      final stats = _stats[namespace]!;
      if (value != null) {
        stats.hits++;
      } else {
        stats.misses++;
      }
      stats.currentSize = region.size;
    }

    return value;
  }

  /// 设置缓存
  void set<T>(String namespace, String key, T value, {Duration? ttl}) {
    final region = _regions[namespace];
    if (region == null) {
      logService.warn('[UnifiedCacheManager] 未知命名空间: $namespace');
      return;
    }

    region.set<T>(key, value, ttl: ttl);

    // 记录统计
    if (region.config.enableStats) {
      _stats[namespace]!.sets++;
    }
  }

  /// 获取或计算
  ///
  /// 如果缓存存在，直接返回；如果不存在，调用 computeFn 计算并缓存。
  ///
  /// 示例：
  /// ```dart
  /// final data = await cache.getOrCompute(
  ///   'namespace',
  ///   'key',
  ///   () async => await fetchData(),
  /// );
  /// ```
  Future<T> getOrCompute<T>(
    String namespace,
    String key,
    Future<T> Function() computeFn, {
    Duration? ttl,
  }) async {
    final cached = get<T>(namespace, key);
    if (cached != null) {
      return cached;
    }

    final value = await computeFn();
    set<T>(namespace, key, value, ttl: ttl);
    return value;
  }

  /// 同步版本的获取或计算
  T getOrComputeSync<T>(
    String namespace,
    String key,
    T Function() computeFn, {
    Duration? ttl,
  }) {
    final cached = get<T>(namespace, key);
    if (cached != null) {
      return cached;
    }

    final value = computeFn();
    set<T>(namespace, key, value, ttl: ttl);
    return value;
  }

  /// 删除缓存
  void remove(String namespace, String key) {
    _regions[namespace]?.remove(key);
  }

  /// 清空命名空间
  void clearNamespace(String namespace) {
    _regions[namespace]?.clear();
    logService.debug('[UnifiedCacheManager] 清空命名空间: $namespace');
  }

  /// 按前缀清理
  void clearByPrefix(String namespace, String prefix) {
    _regions[namespace]?.clearByPrefix(prefix);
    logService.debug('[UnifiedCacheManager] 清理前缀: $namespace/$prefix*');
  }

  /// 清空所有缓存
  void clearAll() {
    for (final region in _regions.values) {
      region.clear();
    }
    logService.info('[UnifiedCacheManager] 清空所有缓存');
  }

  /// 注册预热任务
  void registerPreheatTask(PreheatTask task) {
    _preheatTasks.add(task);
    logService.debug('[UnifiedCacheManager] 注册预热任务: ${task.name}');
  }

  /// 预热缓存
  Future<void> preheat() async {
    if (!_initialized) {
      logService.warn('[UnifiedCacheManager] 未初始化，无法预热');
      return;
    }

    logService.info('[UnifiedCacheManager] 开始预热...');

    for (final task in _preheatTasks) {
      try {
        final startTime = DateTime.now();
        await task.execute(_regions);
        final elapsed = DateTime.now().difference(startTime).inMilliseconds;
        logService
            .info('[UnifiedCacheManager] 预热任务完成: ${task.name} (${elapsed}ms)');
      } catch (e) {
        logService.error('[UnifiedCacheManager] 预热任务失败: ${task.name}',
            error: e);
      }
    }

    logService.info('[UnifiedCacheManager] 预热完成');
  }

  /// 注册失效规则
  void registerInvalidationRule(InvalidationRule rule) {
    _invalidationRules.add(rule);
    logService.debug('[UnifiedCacheManager] 注册失效规则: ${rule.namespace}');
  }

  /// 触发失效
  void invalidate(String source, dynamic data) {
    for (final rule in _invalidationRules) {
      if (rule.shouldInvalidate(source, data)) {
        rule.invalidate(rule.namespace, '', _regions);
      }
    }
  }

  /// 获取统计信息
  CacheStats getStats(String namespace) {
    return _stats[namespace] ?? CacheStats(namespace);
  }

  /// 获取所有统计信息
  Map<String, CacheStats> getAllStats() {
    return Map.from(_stats);
  }

  /// 获取内存使用情况
  MemoryUsage getMemoryUsage() {
    int totalEntries = 0;
    int estimatedMemoryMB = 0;
    final regions = <String, int>{};

    for (final entry in _regions.entries) {
      totalEntries += entry.value.size;
      estimatedMemoryMB += entry.value.estimatedMemoryMB;
      regions[entry.key] = entry.value.estimatedMemoryMB;
    }

    return MemoryUsage(
      totalEntries: totalEntries,
      estimatedMemoryMB: estimatedMemoryMB,
      regions: regions,
    );
  }

  /// 获取缓存区域信息
  Map<String, Map<String, dynamic>> getRegionsInfo() {
    final info = <String, Map<String, dynamic>>{};
    for (final entry in _regions.entries) {
      info[entry.key] = {
        'size': entry.value.size,
        'maxSize': entry.value.config.maxSize,
        'memoryMB': entry.value.estimatedMemoryMB,
        'maxMemoryMB': entry.value.config.maxMemoryMB,
        'policy': entry.value.config.policy.name,
      };
    }
    return info;
  }

  /// 报告缓存状态
  void report() {
    final memory = getMemoryUsage();
    logService.info(
        '[UnifiedCacheManager] 内存使用: ${memory.estimatedMemoryMB}MB, ${memory.totalEntries} 条目');

    for (final entry in getAllStats().entries) {
      final stats = entry.value;
      logService.debug(
        '  ${entry.key}: hits=${stats.hits}, misses=${stats.misses}, '
        'hitRate=${stats.hitRate.toStringAsFixed(1)}%, size=${stats.currentSize}',
      );
    }
  }

  /// 检查是否已初始化，未初始化则初始化
  Future<void> ensureInitialized() async {
    if (!_initialized) {
      await initialize();
    }
  }
}
