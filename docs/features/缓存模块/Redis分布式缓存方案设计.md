# Redis分布式缓存方案设计

## 1. 方案概述

### 1.1. 背景与目标

随着业务发展，需要将应用迁移到云服务器环境。为了提升系统性能、支持水平扩展和数据共享，需要设计一套完整的Redis分布式缓存方案。

**核心目标**：
- 实现多实例间的缓存数据共享
- 提升缓存命中率和系统响应速度
- 支持缓存数据持久化
- 提供高可用的缓存服务
- 建立完善的监控和运维体系

### 1.2. 设计原则

| 原则 | 说明 |
|-----|------|
| **一致性** | 保证缓存与数据源的数据一致性 |
| **高可用** | 支持Redis集群和哨兵模式 |
| **高性能** | 优化数据序列化和网络传输 |
| **可扩展** | 支持动态扩容和分片 |
| **容错性** | 具备故障降级和重试机制 |
| **可监控** | 提供完善的监控指标和日志 |

## 2. 架构设计

### 2.1. 整体架构图

```
┌─────────────────────────────────────────────────────────────────┐
│                        应用层                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  App Server  │  │  App Server  │  │  App Server  │          │
│  │     (Pod)    │  │     (Pod)    │  │     (Pod)    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                    │
│         ▼                 ▼                 ▼                    │
│  ┌─────────────────────────────────────────────────────┐          │
│  │               CacheManager                         │          │
│  │  ┌──────────────┐               ┌──────────────┐   │          │
│  │  │ MemoryCache  │               │  RedisCache   │   │          │
│  │  │  (一级缓存)   │               │  (二级缓存)   │   │          │
│  │  └──────────────┘               └──────────────┘   │          │
│  └─────────────────────────────────────────────────────┘          │
└──────────────────────────┬────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│                      Redis 集群层                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │   Master     │  │    Slave     │  │    Slave     │          │
│  │   (主节点)   │  │   (从节点)   │  │   (从节点)   │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                    │
│         └────────────────┼─────────────────┘                    │
│                          ▼                                     │
│               ┌──────────────┐                                 │
│               │   Sentinel   │                                 │
│               │   (哨兵节点)  │                                 │
│               └──────────────┘                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2. 缓存层次设计

| 层级 | 缓存类型 | 存储位置 | 容量限制 | 适用场景 |
|-----|---------|---------|---------|---------|
| **L1** | 内存缓存 | 应用进程内 | 有限（100MB） | 高频访问、低延迟要求 |
| **L2** | Redis缓存 | 分布式集群 | 大容量（GB级） | 多实例共享、数据持久化 |

### 2.3. 缓存策略

```dart
// 读写策略：先读L1，再读L2，最后读DB
Future<T?> get(String key) async {
  // 1. 优先从L1内存缓存读取
  final l1Value = await _l1Cache.get<T>(key);
  if (l1Value != null) {
    _metrics.recordHit('L1');
    return l1Value;
  }
  
  // 2. 从L2 Redis缓存读取
  final l2Value = await _l2Cache.get<T>(key);
  if (l2Value != null) {
    _metrics.recordHit('L2');
    // 预热到L1
    await _l1Cache.set(key, l2Value);
    return l2Value;
  }
  
  // 3. 从数据库读取
  _metrics.recordMiss();
  return null;
}

// 写入策略：同时写入L1、L2和DB
Future<void> set(String key, dynamic value, {Duration? ttl}) async {
  await _l1Cache.set(key, value, ttl: ttl);
  await _l2Cache.set(key, value, ttl: ttl);
  // DB写入由业务层处理
}
```

## 3. Redis部署方案

### 3.1. 部署模式对比

| 模式 | 架构 | 优点 | 缺点 | 适用场景 |
|-----|------|------|------|---------|
| **单机模式** | 单节点 | 部署简单、性能最高 | 无高可用、单点故障 | 开发/测试环境 |
| **主从模式** | 1主N从 | 读性能扩展、数据备份 | 主节点单点故障 | 小规模生产环境 |
| **哨兵模式** | 主从+哨兵 | 自动故障转移、高可用 | 配置较复杂 | 中大规模生产环境 |
| **集群模式** | 多主多从 | 水平扩展、高可用 | 复杂度高、跨槽操作复杂 | 大规模生产环境 |

### 3.2. 推荐部署方案

**生产环境推荐**：**哨兵模式**（1主2从1哨兵）

```
Redis Master (6379)
    ↓ 复制
Redis Slave 1 (6380)
    ↓ 复制
Redis Slave 2 (6381)
    
Redis Sentinel (26379) - 监控主从状态，自动故障转移
```

### 3.3. 云服务器配置建议

| 配置项 | 建议值 | 说明 |
|-------|-------|------|
| **实例类型** | Redis 4核8GB | 根据业务量调整 |
| **内存限制** | 80% maxmemory | 防止内存溢出 |
| **持久化策略** | RDB+AOF | RDB备份，AOF保证数据安全 |
| **连接池大小** | 50-200 | 根据并发量调整 |

## 4. 数据序列化方案

### 4.1. 序列化格式对比

| 格式 | 优点 | 缺点 | 适用场景 |
|-----|------|------|---------|
| **JSON** | 通用、可读、跨语言 | 体积较大、性能一般 | 通用场景 |
| **MessagePack** | 体积小、性能高 | 二进制、不可读 | 高性能要求场景 |
| **Protocol Buffers** | 体积小、类型安全 | 需要定义schema | 结构化数据 |
| **Gzip压缩** | 体积小 | 增加CPU开销 | 大对象存储 |

### 4.2. 推荐方案

**策略**：根据数据类型选择不同序列化方式

```dart
class CacheSerializer {
  /// 序列化数据
  static String serialize(dynamic value) {
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    
    // 对于复杂对象，根据大小选择序列化方式
    final jsonString = json.encode(value);
    
    // 大对象启用Gzip压缩
    if (jsonString.length > 1024) {
      return _compress(jsonString);
    }
    
    return jsonString;
  }
  
  /// 反序列化数据
  static T? deserialize<T>(String value) {
    // 检查是否为压缩数据
    if (_isCompressed(value)) {
      value = _decompress(value);
    }
    
    if (T == String) return value as T;
    if (T == int) return int.tryParse(value) as T?;
    if (T == double) return double.tryParse(value) as T?;
    if (T == bool) return (value.toLowerCase() == 'true') as T;
    
    return json.decode(value) as T?;
  }
}
```

### 4.3. 数据类型支持

| Dart类型 | Redis存储类型 | 序列化方式 |
|---------|-------------|-----------|
| `String` | String | 直接存储 |
| `int/double` | String | 转字符串 |
| `bool` | String | "true"/"false" |
| `List/Map` | String | JSON序列化 |
| `Object` | String | JSON序列化 |
| `List<KlineModel>` | String | JSON序列化 |

## 5. 缓存一致性保障

### 5.1. 数据更新策略

**方案：写穿策略（Write-Through）**

```
应用写入 → L1缓存 → L2缓存 → 数据库
              ↓          ↓
           异步刷新    异步刷新
```

### 5.2. 缓存失效策略

| 策略 | 适用场景 | 实现方式 |
|-----|---------|---------|
| **TTL过期** | 非实时数据 | 设置过期时间自动失效 |
| **主动删除** | 数据更新时 | 更新DB后立即删除缓存 |
| **定时刷新** | 周期性数据 | 定时任务重新计算并更新 |

### 5.3. 缓存穿透/击穿/雪崩防护

```dart
class CacheProtector {
  /// 布隆过滤器 - 防止缓存穿透
  final BloomFilter _bloomFilter = BloomFilter();
  
  /// 分布式锁 - 防止缓存击穿（热点key过期）
  final RedisLock _lock = RedisLock();
  
  /// 随机过期时间 - 防止缓存雪崩
  static Duration addRandomJitter(Duration baseTtl) {
    final jitter = Random().nextInt(300); // 0-5分钟随机偏移
    return baseTtl + Duration(seconds: jitter);
  }
  
  Future<T?> getWithProtection<T>(String key, Future<T?> Function() fallback) async {
    // 1. 布隆过滤器检查
    if (!_bloomFilter.mightContain(key)) {
      return null; // 快速返回，防止穿透
    }
    
    // 2. 尝试获取缓存
    var value = await _cache.get<T>(key);
    if (value != null) {
      return value;
    }
    
    // 3. 获取分布式锁
    if (await _lock.acquire(key)) {
      try {
        // 双重检查
        value = await _cache.get<T>(key);
        if (value != null) {
          return value;
        }
        
        // 从数据源获取
        value = await fallback();
        if (value != null) {
          await _cache.set(key, value, ttl: addRandomJitter(CacheTtl.medium));
        }
      } finally {
        await _lock.release(key);
      }
    }
    
    return value;
  }
}
```

## 6. 高可用与容错机制

### 6.1. 连接池设计

```dart
class RedisConnectionPool {
  final List<RedisConnection> _connections = [];
  final int _maxPoolSize;
  final CacheConfig _config;
  
  RedisConnectionPool({
    required CacheConfig config,
    int maxPoolSize = 10,
  })  : _config = config,
        _maxPoolSize = maxPoolSize;
  
  Future<Command> acquire() async {
    // 优先使用空闲连接
    for (var conn in _connections) {
      if (conn.isAvailable) {
        conn.markBusy();
        return conn.command!;
      }
    }
    
    // 创建新连接
    if (_connections.length < _maxPoolSize) {
      final conn = await _createConnection();
      conn.markBusy();
      return conn.command!;
    }
    
    // 等待可用连接（带超时）
    throw TimeoutException('连接池已满');
  }
  
  void release(Command command) {
    for (var conn in _connections) {
      if (conn.command == command) {
        conn.markAvailable();
        break;
      }
    }
  }
}
```

### 6.2. 故障降级机制

```dart
class RedisFailover {
  bool _isRedisAvailable = true;
  final Duration _retryInterval = const Duration(seconds: 30);
  
  Future<T?> executeWithFailover<T>(
    Future<T?> Function() operation,
  ) async {
    if (!_isRedisAvailable) {
      return null; // 降级到只使用内存缓存
    }
    
    try {
      final result = await operation();
      _isRedisAvailable = true;
      return result;
    } catch (e) {
      _isRedisAvailable = false;
      _scheduleRetry();
      return null; // 降级
    }
  }
  
  void _scheduleRetry() {
    Future.delayed(_retryInterval, () async {
      // 尝试重新连接
      try {
        await _testConnection();
        _isRedisAvailable = true;
      } catch (e) {
        _scheduleRetry();
      }
    });
  }
}
```

### 6.3. 重试策略

```dart
class RetryPolicy {
  static Future<T> execute<T>(
    Future<T> Function() operation, {
    int maxRetries = 3,
    Duration initialDelay = const Duration(milliseconds: 100),
  }) async {
    Exception? lastError;
    
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        return await operation();
      } catch (e) {
        lastError = e as Exception;
        
        if (attempt < maxRetries - 1) {
          final delay = initialDelay * pow(2, attempt);
          await Future.delayed(delay);
        }
      }
    }
    
    throw lastError ?? Exception('操作失败');
  }
}
```

## 7. 缓存监控与运维

### 7.1. 监控指标

| 指标类别 | 指标名称 | 说明 | 告警阈值 |
|---------|---------|------|---------|
| **命中率** | `cache_hit_rate` | 缓存命中百分比 | < 70% |
| **内存使用** | `memory_used` | Redis内存占用 | > 80% maxmemory |
| **连接数** | `connections` | 活跃连接数 | > 150 |
| **响应时间** | `response_time` | 平均响应时间 | > 100ms |
| **错误率** | `error_rate` | 错误请求百分比 | > 5% |

### 7.2. 监控实现

```dart
class CacheMetrics {
  int _l1Hits = 0;
  int _l2Hits = 0;
  int _misses = 0;
  int _errors = 0;
  final Stopwatch _latencyTimer = Stopwatch();
  
  void recordHit(String level) {
    if (level == 'L1') _l1Hits++;
    else if (level == 'L2') _l2Hits++;
  }
  
  void recordMiss() => _misses++;
  void recordError() => _errors++;
  
  Map<String, dynamic> getStats() {
    final total = _l1Hits + _l2Hits + _misses;
    final hitRate = total > 0 
        ? ((_l1Hits + _l2Hits) / total * 100).toStringAsFixed(2) 
        : '0.00';
    
    return {
      'l1_hits': _l1Hits,
      'l2_hits': _l2Hits,
      'misses': _misses,
      'hit_rate': '$hitRate%',
      'errors': _errors,
    };
  }
  
  void reset() {
    _l1Hits = _l2Hits = _misses = _errors = 0;
  }
}
```

### 7.3. 运维命令

| 命令 | 说明 | 示例 |
|-----|------|------|
| `redis-cli info` | 查看Redis状态信息 | `redis-cli info stats` |
| `redis-cli monitor` | 实时监控命令 | `redis-cli monitor` |
| `redis-cli FLUSHDB` | 清空当前数据库 | 谨慎使用 |
| `redis-cli SAVE` | 手动触发RDB备份 | `redis-cli SAVE` |
| `redis-cli BGSAVE` | 后台触发RDB备份 | `redis-cli BGSAVE` |

## 8. 缓存预热方案

### 8.1. 预热时机

| 场景 | 触发时机 | 预热内容 |
|-----|---------|---------|
| **应用启动** | 服务启动后 | 热门股票K线数据 |
| **定时任务** | 每日凌晨 | 前一日数据汇总 |
| **事件触发** | 数据更新后 | 更新相关缓存 |

### 8.2. 预热实现

```dart
class CacheWarmer {
  final KlineRepository _klineRepo;
  final CacheManager _cacheManager;
  
  /// 预热热门股票数据
  Future<void> warmUpHotStocks() async {
    const hotSymbols = [
      'SH600519', 'SZ300750', 'SH601318', 'SH600036'
    ];
    
    for (final symbol in hotSymbols) {
      await _warmUpKlineData(symbol);
    }
  }
  
  /// 预热单只股票数据
  Future<void> _warmUpKlineData(String symbol) async {
    try {
      final data = await _klineRepo.fetchKlineData(
        symbol: symbol,
        timeframe: 'day',
        limit: 200,
      );
      
      if (data.isNotEmpty) {
        await _cacheManager.setWithNamespace(
          CacheNamespaces.kline,
          '${symbol}_day_200',
          data,
          ttl: CacheTtl.long,
        );
      }
    } catch (e) {
      print('预热失败: $symbol - $e');
    }
  }
  
  /// 定时预热任务
  void scheduleDailyWarmUp() {
    // 每天凌晨2点执行预热
    final scheduler = Schedule();
    scheduler.scheduleDaily(
      hour: 2,
      task: warmUpHotStocks,
    );
  }
}
```

## 9. 安全与权限

### 9.1. 访问控制

```bash
# Redis配置文件 redis.conf

# 绑定IP（生产环境限制内网访问）
bind 10.0.0.1 127.0.0.1

# 禁止公网访问
protected-mode yes

# 设置密码
requirepass YourStrongPassword123!

# 限制命令（禁止危险命令）
rename-command CONFIG ""
rename-command FLUSHDB ""
rename-command FLUSHALL ""
rename-command SHUTDOWN ""
```

### 9.2. 网络安全

- **防火墙规则**：只允许应用服务器IP访问Redis端口
- **SSL/TLS**：生产环境启用Redis加密传输
- **VPC隔离**：Redis部署在私有网络内

## 10. 部署与迁移计划

### 10.1. 迁移步骤

| 阶段 | 步骤 | 说明 |
|-----|------|------|
| **Phase 1** | 部署Redis哨兵集群 | 1主2从1哨兵 |
| **Phase 2** | 配置应用连接 | 更新配置文件 |
| **Phase 3** | 灰度启用 | 部分实例启用Redis |
| **Phase 4** | 全量启用 | 所有实例启用Redis |
| **Phase 5** | 监控观察 | 观察指标，优化配置 |

### 10.2. 回滚方案

```dart
// 配置开关，支持快速回滚
class CacheFeatureToggle {
  static bool useRedis = true;
  
  static void disableRedis() {
    useRedis = false;
    print('Redis缓存已禁用，降级到内存缓存');
  }
  
  static void enableRedis() {
    useRedis = true;
    print('Redis缓存已启用');
  }
}
```

### 10.3. 配置示例

```yaml
# config/redis.yaml
redis:
  enabled: true
  host: redis-master.example.com
  port: 6379
  password: ${REDIS_PASSWORD}
  database: 0
  connection_pool_size: 50
  timeout_seconds: 5
  sentinel:
    enabled: true
    master_name: mymaster
    nodes:
      - redis-sentinel-1.example.com:26379
      - redis-sentinel-2.example.com:26379
```

## 11. 代码变更清单

### 11.1. 新增文件

| 文件路径 | 描述 |
|---------|------|
| `lib/data/services/cache/redis_connection_pool.dart` | Redis连接池实现 |
| `lib/data/services/cache/cache_protector.dart` | 缓存防护（布隆过滤器、分布式锁） |
| `lib/data/services/cache/cache_metrics.dart` | 缓存监控指标 |
| `lib/data/services/cache/cache_warmer.dart` | 缓存预热服务 |
| `lib/data/services/cache/cache_serializer.dart` | 数据序列化工具 |

### 11.2. 修改文件

| 文件路径 | 修改内容 |
|---------|---------|
| `lib/data/services/cache/redis_cache_service.dart` | 增强连接管理、添加重试机制 |
| `lib/data/services/cache/cache_manager.dart` | 集成监控、添加故障降级 |
| `lib/data/services/cache/cache.dart` | 添加序列化接口 |

### 11.3. 配置文件

| 文件路径 | 描述 |
|---------|------|
| `config/redis.yaml` | Redis配置文件 |
| `config/env/production.yaml` | 生产环境配置 |

## 12. 总结

### 12.1. 方案要点

1. **两层缓存架构**：L1内存缓存 + L2 Redis分布式缓存
2. **高可用部署**：哨兵模式实现自动故障转移
3. **数据一致性**：写穿策略 + 主动失效 + TTL过期
4. **防护机制**：布隆过滤器防穿透、分布式锁防击穿、随机TTL防雪崩
5. **监控运维**：完善的指标监控和运维工具

### 12.2. 预期收益

| 指标 | 预期改善 |
|-----|---------|
| **缓存命中率** | 提升至80%以上 |
| **系统响应时间** | 降低50%以上 |
| **数据库压力** | 减少60%以上 |
| **数据共享** | 多实例数据同步 |
| **高可用性** | 99.9%以上 |

### 12.3. 后续工作

1. 完成Redis集群部署和配置
2. 实现连接池和防护机制
3. 集成监控系统
4. 进行性能测试和压测
5. 制定运维手册