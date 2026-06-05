# Redis 缓存集成评估与实施方案（V1.0）

> **文档版本**：v1.0
> **创建日期**：2026-06-05
> **文档类型**：技术评估 + 实施方案
> **适用范围**：K线训练营App（Phase 1 本地 + Phase 2 云端）
> **状态**：待评审

---

## 0. TL;DR 结论

| 维度 | 结论 |
|---|---|
| 当前是否已集成 Redis | ❌ **未在运行时启用**。pubspec 中已声明 `redis: ^4.0.0` 依赖、`lib/data/services/cache/redis_cache_service.dart` 与 `cache_manager.dart` 已存在，但 `main.dart` 未调用 `CacheManager.initialize(enableRedis: true)`，`.env` 中无 Redis 配置，所有调用方实际只用了 L1 内存缓存。 |
| 是否可以在当前 Flutter 客户端直接连 Redis | ❌ **不推荐**。`redis`（Dart 包）走 TCP/Unix socket，iOS/Android 沙箱网络限制 + TLS/认证配置复杂；更重要的是违反"瘦客户端"原则（客户端不该直连数据库）。 |
| 推荐方案 | ✅ **Phase 1 维持现状**（客户端只做内存缓存），**Phase 2 引入 BFF / API 网关层**，由后端服务使用 Redis 提供热点缓存、会话与限流。客户端通过 HTTP/WS 与后端通信。 |
| 现有 `redis_cache_service.dart` | 建议作为"未来 BFF SDK 雏形"保留在独立 package（`packages/kline_cache_client`），或从客户端代码中**移除**以避免误用。 |
| 何时真正需要 Redis | 用户量进入"多用户并发"、引入服务端会话、需要全应用统一缓存/限流/消息广播时。当前 MVP 阶段用本地 Drift + 内存缓存即可。 |

---

## 1. 系统检查阶段

### 1.1 依赖检查

| 项 | 状态 | 证据 |
|---|---|---|
| `pubspec.yaml` 中 redis 依赖 | ✅ 已声明 | `redis: ^4.0.0`（line 43） |
| `pubspec.yaml` 中 hive 依赖 | ✅ 已声明 | `hive: ^2.2.3`、`hive_flutter: ^1.1.0`（line 44-45） |
| `pubspec.yaml` 中无 ioredis/hiredis/C 扩展 | ✅ 无 | 仅纯 Dart 包 |
| 是否启用 iOS/Android 网络权限 | ❌ 未配置 | iOS `Info.plist` 未声明 `NSAppTransportSecurity` 例外；Android `AndroidManifest.xml` 未声明 `INTERNET` 权限（默认 Flutter 模板已加，但 Redis 直连未走 HTTPS） |
| 是否安装 Redis C 客户端（如需用） | ❌ 无 | 当前纯 Dart `redis` 包，不依赖 `hiredis` |

**结论**：依赖已就位，但**没有任何业务代码真正调用** Redis 服务。`redis` 包被引入但处于"沉睡"状态。

### 1.2 配置文件检查

```bash
# .env 当前内容（不包含 Redis 配置）
API_BASE_URL=https://api.example.com
API_TIMEOUT=30000
APP_NAME=K线训练营
APP_VERSION=1.0.0
DEBUG=true
```

| 配置 | 当前状态 |
|---|---|
| `.env` 中 `REDIS_HOST` | ❌ 无 |
| `.env` 中 `REDIS_PORT` | ❌ 无 |
| `.env` 中 `REDIS_PASSWORD` | ❌ 无 |
| `.env` 中 `REDIS_DB` | ❌ 无 |
| `flutter_dotenv` 读取 | ✅ 已集成（`main.dart` line 14-20） |
| `lib/shared/constants/` 中是否定义 Redis 端点 | ❌ 无 |

### 1.3 代码层 Redis 使用情况

| 文件 | 角色 | 是否被业务调用 |
|---|---|---|
| `lib/data/services/cache/cache.dart` | `CacheService` 抽象 + `MemoryCacheService` 实现 | ✅ L1 缓存底层被复用 |
| `lib/data/services/cache/redis_cache_service.dart` | `RedisCacheService` 实现 `CacheService` | ❌ **未被任何文件 import** |
| `lib/data/services/cache/cache_manager.dart` | `CacheManager`（L1 + 可选 L2） | ✅ 被 `KlineRepository` 调用，但**只走 L1** |
| `lib/data/cache/replay_cache.dart` | 训练复盘单例缓存 | ✅ 被 `BattleProvider` 使用 |

**关键证据 1**：`redis_cache_service.dart` 中无 `print/log` 触达业务路径。

**关键证据 2**：`grep -r "RedisCacheService()" lib/` → 仅 `cache_manager.dart` 自身；`grep -r "enableRedis" lib/` → 0 命中（从未传 `true`）。

**关键证据 3**：所有 `_cacheManager.set/get/...` 调用走的是 L1（`MemoryCacheService`），`CacheManager.initialize()` 从未被调用。

### 1.4 服务器 / 运行环境检查

| 维度 | 现状 |
|---|---|
| 项目类型 | Flutter 客户端（iOS / Android / macOS / Windows） |
| 当前是否含后端服务 | ❌ 无；`.env` 中 `API_BASE_URL` 指向 `api.example.com` 占位 |
| 本机是否安装 Redis | ❌ 不需检查（本项目无后端） |
| 云上 Redis | ❌ 未采购（计划在 Phase 2 引入阿里云 Redis Cluster，见 `docs/project/技术栈.md` §2.5 Phase 2） |
| Redis 服务端是否在运行 | N/A |

### 1.5 现有缓存实现盘点

| 层级 | 名称 | 位置 | 数据 | 生命周期 | 一致性 |
|---|---|---|---|---|---|
| L1-A | `MemoryCacheService` | `lib/data/services/cache/cache.dart` | 通用 K/V | 应用内 TTL | 单进程 |
| L1-B | `ReplayCache`（单例） | `lib/data/cache/replay_cache.dart` | TrainingSession / Trade / Kline | 应用进程 | 启动预热 + 双写 |
| L1-C | `KlineRepository._klineRangeCache` | `lib/data/repositories/kline_repository.dart` | K线范围 | 进程内 | 写入即生效 |
| L1-D | `IndicatorCacheService` | `lib/features/battle/services/indicator_cache_service.dart` | 指标计算结果 | 进程内 | 数据快照校验 |
| L1-E | `TimeRangeService._cachedDateRange` | `lib/data/services/time_range_service.dart` | 日期范围 | 进程内静态 | 启动预热一次 |
| L1-F | `IndexDataCacheManager`（LRU） | `lib/data/repositories/index_data_cache_manager.dart` | 指数数据 | 进程内 LRU 5000 | 范围命中即返回 |
| L2 | Hive | pubspec 声明 | 未使用 | — | — |
| L2（计划） | Redis Cluster | Phase 2 阿里云 | 热点/会话 | 跨实例 | 计划中 |

**结论**：本地端已具备**完整 L1 内存缓存架构**，性能瓶颈（10s+ 复盘卡顿）已通过 2026-06-04 的多层缓存方案解决。**当前没有"必须立即引入 Redis"的痛点**。

---

## 2. 方案设计

### 2.1 总体策略

```
┌──────────────────────────────────────────────────────────────────┐
│                       总体演进路线                                │
│                                                                  │
│  Phase 1（当前）              Phase 2（云端上线）                  │
│  ┌────────────────┐          ┌────────────────────────────┐    │
│  │  Flutter 客户端 │          │   Flutter 客户端（薄）       │    │
│  │  + Drift/SQLite │   ───▶   │   + BFF/Edge（Node/Go）     │    │
│  │  + 内存多级缓存 │          │   + Redis Cluster          │    │
│  └────────────────┘          │   + RDS MySQL              │    │
│                              │   + OSS/OTS                │    │
│                              └────────────────────────────┘    │
└──────────────────────────────────────────────────────────────────┘
```

**核心理念**：**缓存做在"靠近数据消费者"的一侧**。客户端 L1 用内存足够；服务端 L2/L3 才上 Redis。

### 2.2 Phase 1（本地）缓存策略

#### 2.2.1 TTL 配置（沿用现有 + 补充建议）

| 数据 | 建议 TTL | 理由 |
|---|---|---|
| TimeRange 日期范围 | 永久（启动一次） | 数据基本不变 |
| K线范围（按 symbol+period+start+end） | 进程内 | 同一训练内复用 |
| 指标计算结果 | 进程内 | CPU 密集、输入不变即可复用 |
| 训练 Session 列表 | 进程内 | 训练结束后双写 |
| 标的基础信息 | 1 小时 | 盘中基本不变 |
| 选股结果 | 5 分钟 | 行情更新即失效 |
| 系统配置 | 30 分钟 | 极少变 |
| 用户偏好 | 24 小时 | 用户很少改 |

#### 2.2.2 缓存键命名规范（沿用 `CacheNamespaces`）

```
格式: <namespace>:<key>
namespace ∈ {kline, user, market, filter, session, config}

示例:
  kline:SH600000:day:2024-01-01:2024-12-31
  user:1:preferences
  market:A股:hot
  config:trading.defaultPeriod
```

**约束**：
- 禁止直接拼接用户输入到 Key（防注入、过长）
- Value 必须可 JSON 序列化（除 `String/int/double/bool`）
- 命名空间常量化（`CacheNamespaces`），不允许散落字符串

#### 2.2.3 缓存分类与存储策略

| 分类 | 典型数据 | 存储 | 过期策略 | 失效触发 |
|---|---|---|---|---|
| **强一致** | 持仓、订单、条件单状态 | **Drift（不入缓存）** | — | 写后即读 DB |
| **最终一致（短延迟）** | 用户偏好、Session | Memory | 24h | 写时更新 L1 |
| **计算型缓存** | 技术指标 | Memory（`IndicatorCacheService`） | 进程内 | 输入变更 |
| **热点读** | 热门标的、市场配置 | Memory（`MemoryCacheService`） | 30-60min | 定时器刷新 |
| **可重建** | K线范围查询 | Memory（`KlineRepository`） | 进程内 | 换股/重置 |
| **元数据** | 节假日、交易日 | Drift + Memory 索引 | 启动预热 | DB 写入即重建 |

#### 2.2.4 缓存穿透 / 击穿 / 雪崩（Phase 1 客户端版本）

> **现状**：客户端本地缓存没有传统意义上的"穿透/击穿"问题（用户只访问自己的数据，数据全集已下载到 SQLite）。但**业务侧仍需注意**：

| 风险 | 客户端处理策略 |
|---|---|
| **穿透**（反复查不存在的数据） | SQLite 已包含全量 K 线，DB 层 `NULL` 缓存即可 |
| **击穿**（热 key 失效瞬间大量请求打到 DB） | 单客户端单用户，命中即"快路径"；不命中走"慢路径"并写入缓存；不存在"瞬时大量请求" |
| **雪崩**（大量 key 同时过期） | TTL 加 ±10% 随机抖动；新数据**按需懒加载**，没有"批量过期" |

### 2.3 Phase 2（云端）缓存设计

#### 2.3.1 服务端分层

```
┌──────────────────────────────────────────────────────────────┐
│  Client（Flutter）        │ BFF/Edge(Go/Node) │  Data Layer │
│                          │                    │              │
│  L1: 内存缓存             │ L2: Redis Cluster  │ L3: MySQL   │
│  - ReplayCache           │ - 热点K线(5min)     │ - 用户       │
│  - KlineRepository       │ - 用户Session(24h) │ - 交易       │
│  - IndicatorCacheService │ - 配置(1h)         │ - 训练      │
│                          │ - 限流计数(1min)    │              │
│                          │ - 排行榜(实时)      │              │
└──────────────────────────────────────────────────────────────┘
```

#### 2.3.2 Redis Key 命名规范（云端）

```
格式: kl:<env>:<namespace>:<id1>[:<id2>...]
env ∈ {dev, stg, prod}
namespace ∈ {session, kline, user, market, lock, ratelimit, pubsub}

示例:
  kl:prod:session:1:state             → TTL 24h
  kl:prod:kline:SH600000:day:2024-Q1  → TTL 1h
  kl:prod:user:42:profile             → TTL 1h
  kl:prod:market:hot                  → TTL 5min
  kl:prod:ratelimit:user:42:buy       → TTL 1min (INCR + EXPIRE)
  kl:prod:lock:training:42            → TTL 30s (SET NX EX, 防重入)
```

#### 2.3.3 数据结构选择

| 场景 | 数据结构 | 理由 |
|---|---|---|
| K线单条 | `STRING`（JSON） | 简单、可压缩 |
| K线范围 | `STRING`（JSON 数组）<br>或 `ZSET`（按时间戳 score） | ZSET 适合滑动窗口 |
| 训练 Session | `HASH` | 字段多、需部分更新 |
| 用户偏好 | `HASH` | 同上 |
| 排行榜 | `ZSET`（ZADD/ZREVRANGE） | 天然支持 |
| 限流 | `STRING` + `INCR` + `EXPIRE` | 标准 sliding window |
| 分布式锁 | `STRING`（SET NX EX） | Redlock 或简化版 |
| 消息广播 | `PUB/SUB` 或 Stream | Stream 更可靠（带消费位点） |

#### 2.3.4 TTL 设计

| 数据 | TTL | 续期 / 失效 |
|---|---|---|
| Session 状态 | 24h | 滑窗（每次访问续期 1h） |
| K线热段 | 1h | 收盘后失效，次日 09:00 预热 |
| 用户 Profile | 1h | 写时双删 + 重建 |
| 标的信息 | 1 天 | 盘后统一刷新 |
| 限流计数 | 1min | 自然过期 |
| 分布式锁 | 30s | 业务完成主动释放 |
| 系统配置 | 12h | 推送 Pub/Sub 主动失效 |

#### 2.3.5 防护措施

```yaml
缓存穿透（DB 中不存在）:
  - 布隆过滤器: 拦截不存在的 key
  - 空值缓存: 缓存 "<null>" 短 TTL (1-5min)

缓存击穿（热 key 过期瞬间）:
  - 互斥锁: SET NX EX + DB 回源
  - 逻辑过期: value 中存 expireTime, 异步刷新
  - 单飞: in-flight map（同进程只允许一个回源）

缓存雪崩（大量 key 同时过期）:
  - TTL 抖动: base ± 10% 随机
  - 多级缓存: L1 内存兜底
  - 熔断降级: Redis 不可用时直读 DB
```

#### 2.3.6 缓存与 DB 一致性

| 场景 | 策略 | 代码模式 |
|---|---|---|
| 写后立即读 | **Cache-Aside + 双写** | `DB.UPDATE` → `Redis.DEL` → 下次读 miss 时回填 |
| 写后延迟读 | **延迟双删** | `DB.UPDATE` → 异步 500ms 后 `Redis.DEL` |
| 强一致要求 | **读 DB 不读缓存** | 例如：交易结果页直接 `SELECT` |
| 异步刷新 | **Pub/Sub 失效广播** | 写时 `PUBLISH kl:prod:invalidate:kline:SH600000`，所有实例订阅清理 |
| 最终一致 | **TTL 自然过期** | 配置类 12h 内可接受延迟 |

### 2.4 客户端 L1 与服务端 L2 的协作流程（Phase 2）

```
Flutter 客户端                                  BFF/Edge
─────────────────                             ─────────
1. UI 请求 Session
2. L1.Hit? ──── Yes ──▶ 直接返回
   │ No
   ▼
3. HTTP GET /api/sessions/1  ───────────────▶  4. L2(Redis).Hit?
                                                │ Yes → 返回
                                                │ No
                                                ▼
                                              5. SELECT FROM mysql
                                              6. SETEX redis 86400 json
                                              7. 返回数据
   ◀────────────────────────────────────────  8. 响应
9. L1.set(session, ttl=24h)
10. UI 渲染
```

---

## 3. 实施计划

### 3.1 当前（Phase 1）— 仅做"准备工作"

> ⚠️ 本阶段**不实际接入** Redis，仅清理/规整现有代码，避免"半成品"误导后续开发者。

| 阶段 | 任务 | 估时 | 风险 |
|---|---|---|---|
| **P1-S1 评估** | ✅ 当前文档 | — | — |
| **P1-S2 决策** | 确认 `redis_cache_service.dart` 是 **移除** 还是 **迁移到独立 package** | 0.5d | 决策错误导致误用 |
| **P1-S3 清理** | 移除 `redis` 依赖 + 删除/归档 `redis_cache_service.dart` | 0.5d | 编译失败 |
| **P1-S4 验证** | `flutter analyze` + `flutter test` + 主流程跑通 | 0.5d | 缓存穿透 |

> **说明**：考虑到 `redis` 依赖增加 App 体积（虽然不致命）且**当前 0 调用**，建议**直接移除**。Phase 2 再以独立后端工程引入。

### 3.2 Phase 2（云端）— 完整接入

> 假设条件：已采购阿里云 Redis Cluster（社区版 6.x 或 7.x），已部署 BFF（Node.js / Go）。

| 阶段 | 周次 | 任务 | 验收 |
|---|---|---|---|
| **P2-S1 基建** | W1 | BFF 选型、Redis 选型（社区版 vs 企业版）、VPC 安全组、账号体系、命名空间规范 | 文档 + 沙箱集群可用 |
| **P2-S2 客户端 SDK** | W1-W2 | 独立 package `kline_cache_client`：连接池、Lua 脚本、熔断、监控埋点 | 单元测试覆盖率 ≥ 80% |
| **P2-S3 BFF 集成** | W2-W3 | 接入 Redis：Session、K线热点、用户 Profile、限流 | BFF 单元/集成测试通过 |
| **P2-S4 灰度** | W3-W4 | 内部环境 100% 流量 1 周 → 预发 10% 流量 3 天 → 观察命中率/延迟 | 命中率 ≥ 70% 目标 |
| **P2-S5 全量** | W4+ | 生产 100% 流量 | 1 周无 P0/P1 |

### 3.3 灰度发布步骤

```
[Step 1] 仅 dev 环境启用 Redis（enable=true）  →  开发者手动验证
[Step 2] 内部 staging 环境 100% 流量          →  持续 5 个工作日
[Step 3] 预发环境 10% 流量 3 天               →  监控命中/慢查询
[Step 4] 预发环境 50% 流量 3 天               →  对比无缓存基线
[Step 5] 预发环境 100% 流量 3 天              →  准备回滚脚本
[Step 6] 生产 10% → 50% → 100%              →  每阶段 1 天 + 1 天观察
```

### 3.4 回滚机制

| 层级 | 回滚方式 | 触发条件 | RTO |
|---|---|---|---|
| **客户端 L1** | 删除 `redis` 引用，置 `enableRedis=false` | 启动失败/包解析错误 | < 5 min |
| **BFF L2** | 配置中心开关 `redis.enabled=false`（动态生效） | 命中率 < 30% / 错误率 > 1% | < 1 min |
| **Redis 集群** | 主从切换（自动）/ Cluster failover | 节点故障 | < 30s |
| **数据层（MySQL）** | Bypass 缓存，直读 DB | DB 压力大 / 数据不一致 | 即时 |
| **代码层** | Git revert + 重新发布 | Bug | 30-60 min |

**回滚脚本示例（BFF 动态配置）**：
```bash
# 关闭 Redis 走 DB 直读（紧急）
curl -X POST "http://config-center/api/flags" \
  -d '{"key": "cache.redis.enabled", "value": "false"}'
# 验证 BFF 已生效
curl -s "http://bff/health" | jq '.cache_enabled'
# 预期 false
```

### 3.5 性能测试方案

#### 3.5.1 基准测试（无缓存 vs 有缓存）

| 指标 | 无缓存基线 | 缓存目标 | 提升 |
|---|---|---|---|
| K线查询 P50 | 200ms | < 20ms | 10x |
| K线查询 P99 | 500ms | < 80ms | 6x |
| Session 查询 P50 | 50ms | < 5ms | 10x |
| 热点标的列表 P99 | 300ms | < 30ms | 10x |
| BFF QPS 上限 | 5,000 | 20,000+ | 4x |

#### 3.5.2 测试工具

- **wrk / k6 / vegeta**：HTTP 压测
- **redis-benchmark**：原生 Redis 性能基线
- **JMeter**：复杂场景编排

#### 3.5.3 测试场景

| 场景 | 描述 | 持续时间 | 验收 |
|---|---|---|---|
| 冷启动 | 重启后空缓存 | 5 min | P99 < 150ms |
| 稳态 | 持续 1000 QPS 混合读 | 30 min | 命中率 ≥ 70% |
| 突发 | 1s 内 5x 流量 | 5 min | 无 5xx |
| 大 Key | 1MB K线批量 | 1 min | 无 OOM |
| Redis 故障 | kill -9 Redis | 5 min | BFF 自动降级到 DB，1s 内恢复 |
| 过期风暴 | 10000 key 同时过期 | 1 min | 雪崩防护生效，无 P99 尖刺 |

### 3.6 验收标准

| 项 | 标准 |
|---|---|
| **功能** | 100% 现有业务（首页/实战/复盘/记录/我的）功能不变 |
| **性能** | 关键页面 P99 响应 < 500ms（不变） |
| **缓存命中** | L1 ≥ 85%、L2（Redis）≥ 70% |
| **可用性** | Redis 故障时 BFF 自动降级，1s 内恢复 |
| **一致性** | 写后读延迟 < 1s（Cache-Aside + 双删） |
| **监控** | 命中率、QPS、慢查询、内存、连接数 100% 采集 |
| **告警** | 命中率 < 50% / 慢查询 > 100ms / 内存 > 80% 立即告警 |
| **回滚** | 一键回滚，恢复时间 < 5 min |

---

## 4. 关键代码示例

### 4.1 客户端 L1 缓存（保留现状，仅补充示例）

`lib/data/services/cache/cache.dart` 已实现 `MemoryCacheService`，使用方式：

```dart
// 写
await CacheManager().setWithNamespace(
  CacheNamespaces.kline,
  'SH600000:day:2024-01-01:2024-12-31',
  klineList,
  ttl: CacheTtl.long, // 2h
);

// 读
final data = await CacheManager().getWithNamespace<List<KlineModel>>(
  CacheNamespaces.kline,
  'SH600000:day:2024-01-01:2024-12-31',
);
```

### 4.2 客户端移除 Redis 引用（Phase 1 清理脚本）

```yaml
# pubspec.yaml — 移除
dependencies:
  - redis: ^4.0.0      # ❌ 移除
  - hive: ^2.2.3       # ❌ 移除（未使用）
  - hive_flutter: ^1.1.0 # ❌ 移除（未使用）
```

```bash
# 删除文件
rm lib/data/services/cache/redis_cache_service.dart

# 修改 cache_manager.dart
# 删除 _secondaryCache / initialize(enableRedis:...) 相关分支
# 仅保留 L1（MemoryCacheService）

# 验证
flutter pub get
flutter analyze
flutter test
```

### 4.3 服务端（BFF）Redis 客户端示例（Phase 2）

```go
// bff/cache/redis_client.go
package cache

import (
    "context"
    "encoding/json"
    "time"

    "github.com/redis/go-redis/v9"
)

type RedisCache struct {
    client *redis.Client
    prefix string
}

func NewRedis(client *redis.Client, env string) *RedisCache {
    return &RedisCache{client: client, prefix: "kl:" + env}
}

// Get 取值，命中返回 true
func (c *RedisCache) Get(ctx context.Context, ns, key string, dst any) (bool, error) {
    fullKey := c.prefix + ":" + ns + ":" + key
    raw, err := c.client.Get(ctx, fullKey).Bytes()
    if err == redis.Nil {
        return false, nil
    }
    if err != nil {
        return false, err
    }
    return true, json.Unmarshal(raw, dst)
}

// Set 写值 + TTL 抖动
func (c *RedisCache) Set(ctx context.Context, ns, key string, val any, ttl time.Duration) error {
    fullKey := c.prefix + ":" + ns + ":" + key
    data, err := json.Marshal(val)
    if err != nil {
        return err
    }
    // ±10% 抖动防雪崩
    jitter := time.Duration(float64(ttl) * (0.9 + 0.2*rand.Float64()))
    return c.client.Set(ctx, fullKey, data, jitter).Err()
}

// Del 失效
func (c *RedisCache) Del(ctx context.Context, ns, key string) error {
    return c.client.Del(ctx, c.prefix+":"+ns+":"+key).Err()
}

// GetOrLoad 经典 Cache-Aside
func (c *RedisCache) GetOrLoad(
    ctx context.Context, ns, key string, dst any, ttl time.Duration,
    loader func(ctx context.Context) (any, error),
) error {
    hit, err := c.Get(ctx, ns, key, dst)
    if err != nil {
        return err
    }
    if hit {
        return nil
    }
    val, err := loader(ctx)
    if err != nil {
        return err
    }
    if err := c.Set(ctx, ns, key, val, ttl); err != nil {
        // 缓存写失败不影响主流程
        log.Warn("cache set failed", "err", err)
    }
    return json.Unmarshal(mustJSON(val), dst)
}
```

### 4.4 分布式锁（防训练重入）

```go
// bff/lock/dist_lock.go
func (c *RedisCache) AcquireLock(ctx context.Context, key string, ttl time.Duration) (string, error) {
    token := uuid.NewString()
    ok, err := c.client.SetNX(ctx, c.prefix+":lock:"+key, token, ttl).Result()
    if err != nil {
        return "", err
    }
    if !ok {
        return "", ErrLockHeld
    }
    return token, nil
}

// Lua 脚本：保证只删自己持有的锁
var releaseScript = redis.NewScript(`
if redis.call("GET", KEYS[1]) == ARGV[1] then
    return redis.call("DEL", KEYS[1])
else
    return 0
end`)

func (c *RedisCache) ReleaseLock(ctx context.Context, key, token string) error {
    return releaseScript.Run(ctx, c.client, []string{c.prefix + ":lock:" + key}, token).Err()
}
```

### 4.5 限流

```go
// bff/ratelimit/limiter.go
func (c *RedisCache) Allow(ctx context.Context, key string, limit int, window time.Duration) (bool, error) {
    fullKey := c.prefix + ":ratelimit:" + key
    pipe := c.client.TxPipeline()
    incr := pipe.Incr(ctx, fullKey)
    pipe.Expire(ctx, fullKey, window)
    if _, err := pipe.Exec(ctx); err != nil {
        return false, err
    }
    return incr.Val() <= int64(limit), nil
}

// 使用：每用户每分钟 60 次买入请求
if ok, _ := redis.Allow(ctx, "user:"+uid+":buy", 60, time.Minute); !ok {
    return ErrTooManyRequests
}
```

---

## 5. 异常处理与降级

### 5.1 客户端降级（已实现）

```dart
// cache_manager.dart 已有 try-catch
try {
  await _secondaryCache!.set(key, value, ttl: ttl);
} catch (e) {
  // 静默失败，不影响主流程
}
```

**建议增强**：降级时**上报埋点**（失败次数、连续失败触发告警），方便服务端感知。

### 5.2 服务端降级（BFF）

```go
// 装饰器模式
func WithCache(loader Handler) Handler {
    return func(ctx *gin.Context) {
        // 1. 尝试从 Redis 取
        if val, err := cache.Get(...); err == nil && val != nil {
            ctx.JSON(200, val)
            return
        }
        // 2. Redis 错误或 miss → 直读 DB
        if err != nil {
            metrics.CacheErrors.Inc()
        }
        loader(ctx)
    }
}

// 熔断：连续 N 次失败 → 打开熔断器 30s
// 熔断期间所有请求跳过 Redis 直接走 DB
```

### 5.3 雪崩防护配置示例

```conf
# Redis (redis.conf)
maxmemory-policy allkeys-lru
maxmemory 4gb
timeout 300
tcp-keepalive 60

# 客户端
min-idle-conns: 10
max-active-conns: 100
dial-timeout: 500ms
read-timeout: 200ms
write-timeout: 200ms

# BFF 应用层
retry-max: 1          # 失败不重试，避免放大流量
circuit-breaker:
  failure-threshold: 10
  open-duration: 30s
  half-open-traffic: 10%
```

---

## 6. 运维监控

### 6.1 核心监控指标

| 指标 | 采集方式 | 告警阈值 |
|---|---|---|
| 命中率（hit / (hit+miss)） | 客户端埋点 | < 50% P2 |
| 平均延迟 | Redis `INFO commandstats` + 客户端 | > 50ms P1 |
| P99 延迟 | 客户端打点 | > 200ms P1 |
| QPS | Redis `INFO stats` | — |
| 内存使用 | `INFO memory` | > 80% P1 |
| 连接数 | `INFO clients` | > 80% maxclients P2 |
| 慢查询 | `slowlog get` | > 100ms P2 |
| 客户端超时/拒绝 | 业务日志 | > 1% P1 |
| 主从延迟 | `INFO replication` | > 5s P1 |
| 集群 slot 迁移 | `CLUSTER INFO` | 进行中 P3 |

### 6.2 Prometheus 指标示例

```go
var (
    cacheHits = prometheus.NewCounterVec(
        prometheus.CounterOpts{Name: "kline_cache_hits_total"},
        []string{"namespace", "level"}, // level: l1/l2
    )
    cacheMisses = prometheus.NewCounterVec(
        prometheus.CounterOpts{Name: "kline_cache_misses_total"},
        []string{"namespace", "level"},
    )
    cacheLatency = prometheus.NewHistogramVec(
        prometheus.HistogramOpts{
            Name:    "kline_cache_latency_seconds",
            Buckets: []float64{.001, .005, .01, .05, .1, .5, 1},
        },
        []string{"namespace", "op"}, // op: get/set/del
    )
)
```

### 6.3 Grafana 看板

```
┌──────────────────────────────────────────────────────┐
│  KLine Cache Overview                                │
├──────────────┬──────────────┬──────────────┬─────────┤
│ 命中率 (L1)  │ 命中率 (L2)  │  P99 延迟    │ QPS     │
│   87.3%      │   72.1%      │   42ms       │ 12.4K   │
├──────────────┴──────────────┴──────────────┴─────────┤
│  内存使用              慢查询趋势                     │
│  ▓▓▓▓▓▓▓▓▓░  78%      12 ↑ 23 (近 1h)              │
├──────────────────────────────────────────────────────┤
│  错误率            连接数              集群健康       │
│  0.02%           124/500            3 master, 3 repl│
└──────────────────────────────────────────────────────┘
```

### 6.4 告警规则

```yaml
groups:
  - name: kline_cache
    rules:
      - alert: CacheHitRateLow
        expr: sum(rate(kline_cache_hits_total[5m])) /
              sum(rate(kline_cache_hits_total[5m]) + rate(kline_cache_misses_total[5m])) < 0.5
        for: 10m
        labels: { severity: warning }
        annotations: { summary: "缓存命中率低于 50%" }

      - alert: RedisMemoryHigh
        expr: redis_memory_used_bytes / redis_memory_max_bytes > 0.8
        for: 5m
        labels: { severity: critical }

      - alert: RedisDown
        expr: redis_up == 0
        for: 1m
        labels: { severity: critical }
        annotations: { summary: "Redis 实例不可用，触发降级" }
```

### 6.5 容量规划

| 阶段 | 用户量 | QPS | 内存 | 实例规格 |
|---|---|---|---|---|
| MVP | < 1k | < 500 | 1GB | 1 master 1G + 1 replica |
| 成长期 | 1w-10w | 1k-5k | 4GB | 3 master 4G + 3 replica |
| 规模期 | > 10w | > 5k | 16GB+ | Cluster 6 master 16G + 6 replica |

---

## 7. 高并发场景

| 场景 | 措施 |
|---|---|
| **秒杀开盘**（09:30 集中请求） | 客户端预热 09:25 触发；BFF 用 Semaphore 限流；Redis 预加载 + Pipeline |
| **排行榜** | `ZSET` + `ZREVRANGE WITHSCORES LIMIT 0 100` |
| **分布式会话** | 登录写 `kl:prod:session:{token}` (24h)；BFF 网关校验 |
| **WebSocket 广播** | `PUB/SUB`（不可靠）或 `Stream`（可靠带位点） |
| **大 key 热 key** | 拆分（`kline:{symbol}:{period}:{date}` 单条 1KB）；或 `STRING` 拆成多个 |

---

## 8. 可扩展性

| 维度 | 设计 |
|---|---|
| **配置中心化** | 缓存 TTL、命名空间、灰度比例放 Apollo/Nacos，运行时调整 |
| **多机房** | Redis Cluster 双中心 + 跨机房复制 |
| **多租户** | Key 中加 `tenant_id` 段 |
| **多语言 SDK** | 服务端（Go/Node）封装标准接口，客户端（Flutter/Android/iOS）通过 BFF 间接访问 |
| **未来替代** | 若 QPS 突破 10w+ 单实例，考虑 **Pika**（磁盘 Redis 兼容）或 **Tendis**（腾讯） |

---

## 9. 现有功能影响评估（重要！）

| 现有功能 | 是否受影响 | 说明 |
|---|---|---|
| 首页/选股 | ❌ 不受影响 | 仅 L1 内存缓存 |
| 实战页面 | ❌ 不受影响 | 同上 |
| 复盘页面 | ❌ 不受影响 | 同上 |
| 记录/我的 | ❌ 不受影响 | 同上 |
| K线图表 | ❌ 不受影响 | fl_chart 本地渲染 |
| 数据库（Drift） | ❌ 不受影响 | SQLite 本地 |
| 网络层（Dio） | ❌ 不受影响 | 仅 HTTP 调用 |

**结论**：Phase 1 不接入 Redis = **零业务影响**。Phase 2 在 BFF 后端引入 = **客户端代码无需改动**（仅调整 HTTP 接口路径与超时）。

---

## 10. 决策与行动项

### 10.1 立即行动（本周）

1. **评审本文档**（项目经理 + 架构师）
2. **决策** `redis_cache_service.dart` 去留：
   - 选项 A：**直接移除**（推荐，Phase 1 不需要）
   - 选项 B：迁移到 `packages/kline_cache_client`（为未来 BFF SDK 预留）
3. **更新** `docs/project/技术栈.md` 与 `docs/project/数据库设计.md`，明确 Phase 1/2 边界

### 10.2 中期行动（Phase 2 启动时）

1. BFF 技术选型（推荐 **Go**：性能好、Redis 生态完善）
2. Redis 部署（推荐 **阿里云 Redis 社区版 6.x Cluster**）
3. 命名空间与 TTL 规范落地
4. 监控告警体系搭建
5. 灰度发布 + 回滚演练

### 10.3 不做的事

- ❌ 不在 Flutter 客户端直连 Redis
- ❌ 不为了"用 Redis 而用 Redis"（当前无此需求）
- ❌ 不在 Hive 已声明但未使用的情况下继续推进（建议清理）

---

## 11. 附录

### 11.1 关键文件清单

| 文件 | 状态 | 建议 |
|---|---|---|
| `pubspec.yaml` | 含 `redis: ^4.0.0` | 移除 |
| `pubspec.yaml` | 含 `hive: ^2.2.3`、`hive_flutter: ^1.1.0` | 移除（未使用） |
| `lib/data/services/cache/cache.dart` | 含 `MemoryCacheService` 抽象 | 保留 |
| `lib/data/services/cache/redis_cache_service.dart` | 含 `RedisCacheService`（未被调用） | 移除 |
| `lib/data/services/cache/cache_manager.dart` | 含双层缓存编排（仅走 L1） | 简化，移除 L2 分支 |
| `lib/data/cache/replay_cache.dart` | L1 业务缓存 | 保留 |
| `lib/data/repositories/kline_repository.dart` | 含 L2 仓储缓存 | 保留 |
| `lib/features/battle/services/indicator_cache_service.dart` | L3 指标缓存 | 保留 |
| `lib/data/services/time_range_service.dart` | 静态日期范围 | 保留 |
| `.env` | 无 Redis 配置 | 不需新增 |

### 11.2 关键文档引用

- [技术栈文档](../project/技术栈.md) §2.5 Phase 2 阿里云架构
- [数据库设计文档](../project/数据库设计.md) §3.3 Redis 缓存设计
- [性能优化与缓存方案](../实战模块/性能优化与缓存方案.md) L1/L2/L3 多层缓存
- [复盘缓存架构文档](复盘缓存架构文档.md) L1 ReplayCache 详解

### 11.3 参考资料

- Redis 官方文档：https://redis.io/documentation
- 阿里云 Redis：https://help.aliyun.com/product/26340.html
- Go Redis 客户端：https://github.com/redis/go-redis
- 《Redis 设计与实现》黄健宏
- 缓存三大问题：穿透/击穿/雪崩（业界最佳实践）

---

*文档版本: v1.0*
*最后更新: 2026-06-05*
*下次评审: 2026-06-12 或 Phase 2 启动时*
