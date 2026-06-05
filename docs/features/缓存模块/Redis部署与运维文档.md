# Redis 部署与运维文档（V1.0）

> **文档版本**：v1.0
> **创建日期**：2026-06-05
> **文档类型**：运维部署手册
> **关联文档**：[Redis集成评估与实施方案.md](./Redis集成评估与实施方案.md)
> **状态**：待评审（Phase 2 启动时实施）

---

## 1. 文档目的

本文档面向**运维 / DBA / 后端工程师**，提供 Redis 服务的完整部署、配置、监控、灾备、扩缩容操作手册。配合 [Redis集成评估与实施方案](./Redis集成评估与实施方案.md) 一起使用。

---

## 2. 部署选型

### 2.1 部署模式

| 模式 | 适用阶段 | 优点 | 缺点 |
|---|---|---|---|
| **单机** | 仅 dev / 个人测试 | 极简 | 无 HA |
| **主从（一主一从）** | 内部 staging | 读扩展、基础 HA | 写单点 |
| **Sentinel（哨兵）** | 中小规模 | 自动故障切换 | 写入仍单点 |
| **Cluster（集群）** | 生产 / 大规模 | 水平扩展、自动分片 | 运维复杂、事务受限 |

**项目推荐**：
- dev：单机
- staging：Sentinel 1 主 2 从 3 Sentinel
- prod：Cluster 6 主 6 从（最小生产单位）

### 2.2 部署方式

| 方式 | 适用 | 备注 |
|---|---|---|
| **自建（VM）** | 已有 K8s 集群 | 灵活、成本低、运维重 |
| **托管（阿里云 / AWS ElastiCache）** | 推荐 | 自动备份、监控、扩缩容 |
| **容器化（K8s Operator）** | 云原生 | 需 Redis Operator（如 Spotahome） |

**推荐**：项目使用**阿里云 Redis 社区版 / Tair**（与项目 Phase 2 阿里云架构一致）。

### 2.3 版本选型

| 版本 | 推荐度 | 说明 |
|---|---|---|
| Redis 6.2 LTS | ⭐⭐⭐⭐ | 稳定、功能完整 |
| Redis 7.0 | ⭐⭐⭐ | 较新，多线程 IO 改进 |
| Redis 7.2 | ⭐⭐⭐⭐⭐ | 最新稳定版，推荐生产 |
| Tair（阿里云定制） | ⭐⭐⭐⭐⭐ | 持久内存版、混合内存 |

**推荐**：Redis 7.2 或阿里云 Tair 持久内存型。

---

## 3. 环境部署

### 3.1 dev 环境（单机 Docker）

```bash
# docker-compose.yml
version: '3.8'
services:
  redis-dev:
    image: redis:7.2-alpine
    container_name: kline-redis-dev
    ports:
      - "6379:6379"
    command: >
      redis-server
        --requirepass devpass123
        --maxmemory 256mb
        --maxmemory-policy allkeys-lru
        --appendonly yes
    volumes:
      - ./data:/data
      - ./conf/redis.conf:/usr/local/etc/redis/redis.conf
    restart: unless-stopped
```

```bash
# 启动
docker-compose up -d

# 验证
redis-cli -h localhost -p 6379 -a devpass123 PING
# 预期: PONG
```

### 3.2 staging 环境（Sentinel）

```yaml
# docker-compose-sentinel.yml
version: '3.8'
services:
  redis-master:
    image: redis:7.2-alpine
    command: redis-server /usr/local/etc/redis/redis.conf
    volumes:
      - ./conf/redis.conf:/usr/local/etc/redis/redis.conf
    ports: ["6379"]

  redis-replica-1:
    image: redis:7.2-alpine
    command: redis-server /usr/local/etc/redis/redis.conf --replicaof redis-master 6379
    depends_on: [redis-master]
    ports: ["6380"]

  redis-replica-2:
    image: redis:7.2-alpine
    command: redis-server /usr/local/etc/redis/redis.conf --replicaof redis-master 6379
    depends_on: [redis-master]
    ports: ["6381"]

  sentinel-1:
    image: redis:7.2-alpine
    command: redis-sentinel /usr/local/etc/redis/sentinel.conf
    volumes:
      - ./conf/sentinel.conf:/usr/local/etc/redis/sentinel.conf
    ports: ["26379"]
  # sentinel-2 / sentinel-3 同理
```

### 3.3 prod 环境（Cluster 6 主 6 从）

```bash
# 准备 6 台机器 / 或 K8s pod
# 每台机器创建 redis 配置文件（端口不同）

# 启动 6 个实例
for port in 7000 7001 7002 7003 7004 7005; do
  redis-server /etc/redis/redis-$port.conf --daemonize yes
done

# 创建集群（3 主 3 从 起步）
redis-cli --cluster create \
  10.0.1.1:7000 10.0.1.2:7001 10.0.1.3:7002 \
  10.0.1.4:7003 10.0.1.5:7004 10.0.1.6:7005 \
  --cluster-replicas 1 \
  --cluster-yes \
  -a $REDIS_PASSWORD

# 验证
redis-cli -c -h 10.0.1.1 -p 7000 -a $REDIS_PASSWORD CLUSTER INFO
# cluster_state:ok
```

### 3.4 阿里云 Redis 快速部署

```bash
# Terraform 示例
resource "alicloud_kvstore_instance" "kline_prod" {
  instance_class = "redis.amber.4xlarge.8"  # 8G 集群版
  instance_name  = "kline-prod-redis"
  password       = var.redis_password
  vpc_id         = alicloud_vpc.kline.id
  vswitch_id     = alicloud_vswitch.kline_redis.id
  security_ips   = ["10.0.0.0/8"]
  engine_version = "7.0"
  shard_count    = 6
  # ...
}
```

---

## 4. 关键配置

### 4.1 redis.conf（生产推荐）

```conf
# === 网络 ===
bind 0.0.0.0
protected-mode yes
port 6379
timeout 300
tcp-keepalive 60
tcp-backlog 511

# === 安全 ===
requirepass ${REDIS_PASSWORD}
rename-command FLUSHDB ""
rename-command FLUSHALL ""
rename-command KEYS ""
rename-command CONFIG "CONFIG_b9f3a2"
# 禁用 / 重命名危险命令

# === 内存 ===
maxmemory 6gb
maxmemory-policy allkeys-lru
maxmemory-samples 5

# === 持久化 ===
appendonly yes
appendfilename "appendonly.aof"
appendfsync everysec
no-appendfsync-on-rewrite yes
auto-aof-rewrite-min-size 64mb
auto-aof-rewrite-percentage 100

# === 慢查询 ===
slowlog-log-slower-than 10000   # 10ms
slowlog-max-len 128

# === 客户端 ===
maxclients 10000

# === 集群（仅 cluster 模式）===
cluster-enabled yes
cluster-config-file nodes.conf
cluster-node-timeout 15000
cluster-require-full-coverage no  # 部分 slot 不可用时仍提供服务

# === 延迟监控（Redis 7+）===
latency-tracking yes
latency-tracking-info-percentiles 50 95 99
```

### 4.2 客户端配置（BFF）

```yaml
# config/redis.yaml
redis:
  dev:
    host: 127.0.0.1
    port: 6379
    password: devpass123
    db: 0
    pool:
      min_idle: 2
      max_active: 10
      max_idle: 5
      idle_timeout: 5m
    timeout:
      dial: 500ms
      read: 200ms
      write: 200ms
    retry: 1
    circuit_breaker:
      failure_threshold: 10
      open_duration: 30s
      half_open_traffic: 0.1
  prod:
    sentinel:
      master_name: kline-master
      nodes:
        - sentinel-1.kline.internal:26379
        - sentinel-2.kline.internal:26379
        - sentinel-3.kline.internal:26379
    password: ${REDIS_PASSWORD}
    db: 0
    pool:
      min_idle: 10
      max_active: 200
      max_idle: 50
```

### 4.3 命名空间配置

```yaml
# config/cache_namespace.yaml
namespaces:
  session:
    key_pattern: "session:{user_id}:state"
    ttl: 24h
    preload: false
  kline:
    key_pattern: "kline:{symbol}:{period}:{start}:{end}"
    ttl: 1h
    preload: true
    preload_schedule: "0 25 9 * * 1-5"  # 工作日 09:25 预热
  user:
    key_pattern: "user:{user_id}:profile"
    ttl: 1h
    preload: false
  market:
    key_pattern: "market:hot"
    ttl: 5m
    preload: true
  config:
    key_pattern: "config:{key}"
    ttl: 12h
    preload: false
  ratelimit:
    key_pattern: "ratelimit:{user_id}:{action}"
    ttl: 1m
  lock:
    key_pattern: "lock:{resource}"
    ttl: 30s
```

---

## 5. 监控告警

### 5.1 监控架构

```
Redis Cluster
    │
    ├── redis_exporter (Prometheus) ──▶ Prometheus ──▶ Grafana
    ├── slowlog              ──▶ 日志收集 ──▶ ELK/Loki
    ├── INFO commandstats    ──▶ 自研采集
    └── 业务埋点            ──▶ 应用监控 (APM)
```

### 5.2 关键指标

| 类别 | 指标 | 采集方式 | 阈值 |
|---|---|---|---|
| **基础** | `redis_up` | exporter | == 0 → 严重 |
| **内存** | `used_memory` | INFO memory | > 80% 警告 |
| **内存** | `used_memory_rss` | INFO memory | > maxmemory 危险 |
| **连接** | `connected_clients` | INFO clients | > 80% maxclients |
| **连接** | `blocked_clients` | INFO clients | > 0 警告 |
| **QPS** | `instantaneous_ops_per_sec` | INFO stats | 监控基线 |
| **命中率** | `keyspace_hits / (hits+misses)` | 计算 | < 50% 警告 |
| **延迟** | `latency_percentiles_usec` | latency tracking | P99 > 5ms 警告 |
| **持久化** | `rdb_last_bgsave_status` | INFO persistence | err 严重 |
| **持久化** | `aof_last_rewrite_time_sec` | INFO persistence | > 60 警告 |
| **复制** | `master_repl_offset` 差 | INFO replication | > 1MB 警告 |
| **集群** | `cluster_state` | CLUSTER INFO | != ok 严重 |
| **集群** | `cluster_slots_assigned` | CLUSTER INFO | < 16384 严重 |
| **慢查询** | `slowlog_len` | SLOWLOG LEN | > 100 警告 |
| **网络** | `instantaneous_input/output_kbps` | INFO stats | 监控 |

### 5.3 Prometheus + Alertmanager 告警规则

```yaml
# prometheus/rules/redis.yml
groups:
  - name: redis_alerts
    rules:
      - alert: RedisInstanceDown
        expr: redis_up == 0
        for: 1m
        labels: { severity: critical, team: backend }
        annotations:
          summary: "Redis 实例 {{ $labels.instance }} 不可用"
          runbook: "https://wiki.kline.internal/runbook/redis-down"

      - alert: RedisMemoryHigh
        expr: redis_memory_used_bytes / redis_memory_max_bytes > 0.8
        for: 5m
        labels: { severity: warning }
        annotations: { summary: "Redis 内存使用 {{ $value | humanizePercentage }}" }

      - alert: RedisConnectionsHigh
        expr: redis_connected_clients > 8000
        for: 5m
        labels: { severity: warning }
        annotations: { summary: "Redis 连接数过高: {{ $value }}" }

      - alert: RedisHitRateLow
        expr: |
          sum(rate(redis_keyspace_hits_total[5m])) /
          (sum(rate(redis_keyspace_hits_total[5m])) + sum(rate(redis_keyspace_misses_total[5m]))) < 0.5
        for: 10m
        labels: { severity: warning }
        annotations: { summary: "Redis 命中率 {{ $value | humanizePercentage }} < 50%" }

      - alert: RedisSlowQueries
        expr: rate(redis_slowlog_length[5m]) > 0.1
        for: 5m
        labels: { severity: warning }
        annotations: { summary: "Redis 出现慢查询: {{ $value }} 条/秒" }

      - alert: RedisReplicationBroken
        expr: redis_master_link_down > 0
        for: 1m
        labels: { severity: critical }
        annotations: { summary: "Redis 主从复制断开" }

      - alert: RedisClusterDegraded
        expr: redis_cluster_state != 0
        for: 1m
        labels: { severity: critical }
        annotations: { summary: "Redis 集群状态异常" }
```

### 5.4 Grafana 看板布局

```
Row 1: 核心健康
  [Redis Up] [Memory Used %] [Connected Clients] [Hit Rate] [P99 Latency]

Row 2: 流量
  [QPS by command]  [Network IO]  [Key Evictions Rate]

Row 3: 慢查询与复制
  [Slowlog Count]   [Replication Offset Diff]   [AOF Rewrite Time]

Row 4: 集群
  [Cluster Slots OK]   [Master-Replica Sync]   [Slot Migration]
```

### 5.5 业务侧告警（与 Redis 联动）

| 触发 | 来源 | 通知 | 处理人 |
|---|---|---|---|
| 命中率 < 50% 持续 10min | BFF metrics | 飞书/钉钉 | 后端 + DBA |
| Redis 错误率 > 1% | BFF metrics | 飞书/钉钉（@oncall） | 后端 oncall |
| 业务 P99 延迟翻倍 | APM | 飞书/钉钉 | 后端 oncall |
| 节点 OOM | Redis 自身 | 短信 | DBA |

---

## 6. 备份与恢复

### 6.1 备份策略

| 方式 | 频率 | 保留 | RPO | RTO |
|---|---|---|---|---|
| **RDB 快照** | 每 6h | 7 天 | ≤ 6h | ≤ 30min |
| **AOF** | 实时（everysec） | 24h | ≤ 1s | 需重建 |
| **混合（推荐）** | RDB 6h + AOF 持续 | 7d + 24h | ≤ 1s | ≤ 30min |

```conf
# redis.conf 持久化策略
save 3600 1       # 1h 内至少 1 个 key 变化则保存
save 300 100      # 5min 内至少 100 个 key 变化则保存
save 60 10000     # 1min 内至少 10000 个 key 变化则保存
appendonly yes
appendfsync everysec
```

### 6.2 自动化备份脚本

```bash
#!/bin/bash
# scripts/backup_redis.sh
set -euo pipefail

REDIS_HOST=${REDIS_HOST:-127.0.0.1}
REDIS_PORT=${REDIS_PORT:-6379}
REDIS_PASS=${REDIS_PASSWORD}
BACKUP_DIR=/data/backup/redis/$(date +%Y%m%d)
S3_BUCKET=s3://kline-backup/redis

mkdir -p $BACKUP_DIR

# 1. 触发 RDB
redis-cli -h $REDIS_HOST -p $REDIS_PORT -a $REDIS_PASS BGSAVE

# 2. 等待 RDB 完成
while [ "$(redis-cli -h $REDIS_HOST -p $REDIS_PORT -a $REDIS_PASS LASTSAVE)" == "$(redis-cli -h $REDIS_HOST -p $REDIS_PORT -a $REDIS_PASS LASTSAVE)" ]; do
    sleep 1
done

# 3. 复制 RDB + AOF
redis-cli -h $REDIS_HOST -p $REDIS_PORT -a $REDIS_PASS CONFIG GET dir
cp /var/lib/redis/dump.rdb $BACKUP_DIR/
cp /var/lib/redis/appendonly.aof $BACKUP_DIR/ 2>/dev/null || true

# 4. 上传 OSS
aws s3 cp $BACKUP_DIR/dump.rdb $S3_BUCKET/$(date +%Y%m%d)/dump.rdb

# 5. 清理本地 7 天前
find /data/backup/redis -mtime +7 -delete

echo "✅ Redis backup completed: $BACKUP_DIR"
```

```bash
# crontab
0 */6 * * * /opt/kline/scripts/backup_redis.sh >> /var/log/kline/redis-backup.log 2>&1
```

### 6.3 恢复流程

```bash
#!/bin/bash
# scripts/restore_redis.sh
REDIS_BACKUP=$1   # 备份路径

# 1. 停 Redis
systemctl stop redis

# 2. 清空数据目录
rm -rf /var/lib/redis/dump.rdb /var/lib/redis/appendonly.aof

# 3. 还原
cp $REDIS_BACKUP/dump.rdb /var/lib/redis/
cp $REDIS_BACKUP/appendonly.aof /var/lib/redis/ 2>/dev/null || true
chown redis:redis /var/lib/redis/*

# 4. 启动
systemctl start redis

# 5. 验证
redis-cli -h 127.0.0.1 -p 6379 PING
redis-cli -h 127.0.0.1 -p 6379 DBSIZE

echo "✅ Redis restored from: $REDIS_BACKUP"
```

---

## 7. 灾备与高可用

### 7.1 同城双活

```
                Load Balancer
                     │
        ┌────────────┼────────────┐
        ▼            ▼            ▼
    BFF-A (主)   BFF-B (主)    BFF-C (备)
        │            │            │
        └────────────┼────────────┘
                     ▼
        ┌────────────────────────────┐
        │   Redis Cluster (同城)     │
        │   AZ-1: 3 主 3 从          │
        │   AZ-2: 3 主 3 从（备用）  │
        └────────────────────────────┘
```

### 7.2 异地容灾

- 阿里云 Redis 跨地域复制 DTS
- RPO < 1min（准实时）
- RTO < 30min（人工切换）

### 7.3 故障演练

| 故障 | 演练频率 | 操作 | 验收 |
|---|---|---|---|
| 单节点宕机 | 季度 | `kill -9 redis-server` | Sentinel < 30s 切换 |
| 主从切换 | 季度 | `redis-cli -p 26379 SENTINEL failover kline-master` | BFF 自动重连 |
| 网络分区 | 半年 | iptables 阻断 5min | 客户端降级到 DB |
| 集群脑裂 | 半年 | 制造 split-brain | 启用 `cluster-require-full-coverage=no` 保护 |

---

## 8. 容量规划

### 8.1 数据量估算

| 数据 | 单条大小 | 数量 | 总量 | TTL | 稳态内存 |
|---|---|---|---|---|---|
| Session | 2KB | 10w 用户 | 200MB | 24h | 200MB |
| K线缓存 | 50KB | 5000 标的 × 1 周期 | 250MB | 1h | 250MB |
| 用户 Profile | 1KB | 10w | 100MB | 1h | 100MB |
| 标的信息 | 2KB | 5000 | 10MB | 1d | 10MB |
| 限流计数 | 100B | 1w QPS × 60s | 60MB | 1min | 60MB（峰值） |
| 排行榜 | 200B | 1w | 2MB | 实时 | 2MB |
| **合计** | | | | | **~620MB** |

### 8.2 容量推荐

| 阶段 | 用户量 | 内存 | 规格 |
|---|---|---|---|
| MVP（dev） | < 100 | 256MB | 1× 1G |
| 内测 | < 1k | 1GB | 1× 1G + 1 replica |
| 公测 | 1w | 4GB | 3× 4G cluster |
| 商用 | 10w | 16GB | 6× 16G cluster |
| 大规模 | 100w | 64GB | 12× 32G cluster |

---

## 9. 性能调优

### 9.1 慢查询优化清单

| 现象 | 原因 | 解决方案 |
|---|---|---|
| `KEYS *` 卡死 | O(N) 阻塞 | 改用 `SCAN` |
| 大 Value 频繁 GET | 网络瓶颈 | 拆分 + 压缩 (Snappy/LZ4) |
| 频繁失效 | TTL 过短 | 延长 TTL + 异步刷新 |
| 频繁序列化 | 协议开销 | 用 `MSET/MGET` Pipeline |
| Lua 脚本长 | 阻塞主线程 | 拆成多个小脚本 |
| 大量 `EXPIRE` | 单 key 操作 | 改用 hash 字段 TTL（Redis 7.4+） |

### 9.2 内存优化

```bash
# 1. 开启 lazy free
config set lazyfree-lazy-eviction yes
config set lazyfree-lazy-expire yes
config set lazyfree-lazy-server-del yes

# 2. 启用内存碎片整理
config set activedefrag yes
config set active-defrag-enabled yes
config set active-defrag-threshold-lower 10
config set active-defrag-threshold-upper 100

# 3. 检查大 key
redis-cli --bigkeys

# 4. 检查内存分布
redis-cli MEMORY DOCTOR
```

### 9.3 Pipeline 与事务

```go
// 批量写（10x 性能提升）
pipe := client.Pipeline()
for _, kline := range klines {
    pipe.Set(ctx, key(kline), kline, ttl)
}
_, err := pipe.Exec(ctx)

// 批量读
pipe := client.Pipeline()
for _, key := range keys {
    pipe.Get(ctx, key)
}
cmds, _ := pipe.Exec(ctx)
```

---

## 10. 扩缩容

### 10.1 垂直扩缩容（升级规格）

```bash
# 阿里云：直接通过控制台变更实例规格
# 自建：调整 maxmemory，重启服务
```

### 10.2 水平扩缩容（Cluster Reshard）

```bash
# 1. 准备新节点
redis-server /etc/redis/redis-7006.conf
redis-server /etc/redis/redis-7007.conf

# 2. 加入集群
redis-cli --cluster add-node 10.0.1.7:7006 10.0.1.1:7000

# 3. Reshard（从其他节点迁移 slot 到新节点）
redis-cli --cluster reshard 10.0.1.1:7000 \
  --cluster-from all \
  --cluster-to <new_node_id> \
  --cluster-slots 1024

# 4. 验证
redis-cli --cluster check 10.0.1.1:7000
```

### 10.3 在线扩缩容检查表

- [ ] 新节点性能基线达标
- [ ] 网络延迟 < 1ms（同机房）
- [ ] 容量足够（CPU/内存/磁盘）
- [ ] 配置与旧节点一致
- [ ] 监控/告警覆盖
- [ ] 业务低峰期执行
- [ ] 灰度迁移 slot（先 1/12，再 1/6 …）

---

## 11. 安全管理

### 11.1 访问控制

```bash
# 1. 启用 ACL（Redis 6+）
ACL SETUSER kline_app on '>${APP_PASSWORD}' '~kl:*' '+get' '+set' '+del' '+expire' '+ttl' '+scan'

# 2. 限制可写 key
ACL SETUSER kline_admin on '>${ADMIN_PASSWORD}' '~*' '+@all'

# 3. 禁用危险命令（已 rename）
# FLUSHDB, FLUSHALL, KEYS, CONFIG 已重命名
```

### 11.2 网络隔离

```
┌────────────────────────┐
│  VPC 10.0.0.0/16        │
│                         │
│  Subnet: app 10.0.1.0/24│
│  Subnet: redis 10.0.2.0/24│  ← 安全组只允许 app 访问
│  Subnet: db 10.0.3.0/24  │
└────────────────────────┘
```

- Redis 安全组：仅允许 BFF 子网（10.0.1.0/24）的 6379 端口
- 禁止公网访问（`bind` 内网 IP）

### 11.3 审计日志

```bash
# 1. 启用 audit log
config set audit-log-enabled yes
config set audit-log-path /var/log/redis/audit.log
config set audit-log-format text

# 2. 采集到 ELK
filebeat.inputs:
  - type: log
    paths: /var/log/redis/audit.log
    fields: { service: redis }
```

### 11.4 数据加密

| 场景 | 方案 |
|---|---|
| 静态加密 | 阿里云 Redis 透明数据加密（TDE） |
| 传输加密 | TLS（`tls-port 6380`） |
| 敏感字段 | 应用层加密后存入 Redis |

---

## 12. 日常运维手册

### 12.1 健康检查（每日）

```bash
#!/bin/bash
# scripts/daily_check.sh
REDIS_HOST=$1

echo "=== 基础信息 ==="
redis-cli -h $REDIS_HOST INFO server | grep -E "redis_version|uptime_in_days|os"

echo "=== 内存 ==="
redis-cli -h $REDIS_HOST INFO memory | grep -E "used_memory_human|used_memory_peak_human|maxmemory_human"

echo "=== 连接 ==="
redis-cli -h $REDIS_HOST INFO clients | grep -E "connected_clients|blocked_clients"

echo "=== 慢查询（最近 10 条）==="
redis-cli -h $REDIS_HOST SLOWLOG GET 10

echo "=== 大 Key（Top 10）==="
redis-cli -h $REDIS_HOST --bigkeys | head -20

echo "=== 命中率 ==="
redis-cli -h $REDIS_HOST INFO stats | grep -E "keyspace_hits|keyspace_misses"
```

### 12.2 应急响应 Runbook

| 故障 | 现象 | 第一步 | 后续 |
|---|---|---|---|
| 实例宕机 | 应用报 connection refused | 检查进程 / Sentinel 状态 | 拉起或等 Sentinel 切换 |
| 内存满 | 大量 `OOM command not allowed` | 检查 `maxmemory-policy` + `INFO memory` | 扩容 / 清理 / 调 TTL |
| 慢查询 | 业务 P99 飙升 | `SLOWLOG GET` 查 top | 优化命令 / 拆分 key |
| 主从断开 | `master_link_down:1` | 检查网络 | 重启 replica / repl backlog |
| 集群脑裂 | 部分 slot 报错 | `CLUSTER INFO` | 强制 `cluster forget` / 修网络 |
| 误操作 `FLUSHDB` | 数据全清 | 立即停止写入 | 从 RDB 恢复（见 §6.3） |

### 12.3 变更流程

```
1. 提交变更单（CR）
   ↓
2. DBA 审核（架构/容量/风险）
   ↓
3. staging 环境演练
   ↓
4. 制定回滚方案
   ↓
5. 业务低峰期执行（建议 02:00-06:00）
   ↓
6. 监控 1h 无异常 → 关闭变更
   ↓
7. 输出变更报告
```

---

## 13. 附录

### 13.1 端口规划

| 用途 | 端口 |
|---|---|
| Redis 服务 | 6379 |
| Redis TLS | 6380 |
| Sentinel | 26379 |
| Cluster bus | 16379 |
| redis_exporter | 9121 |
| 监控/Prometheus 抓取 | — |

### 13.2 常用命令速查

```bash
# 连接
redis-cli -h host -p 6379 -a password

# 监控
redis-cli MONITOR                # 实时命令
redis-cli --stat                 # 实时统计
redis-cli --latency              # 延迟
redis-cli --latency-history      # 延迟历史

# 调试
redis-cli DEBUG OBJECT key
redis-cli DEBUG SLEEP 5
redis-cli MEMORY USAGE key
redis-cli OBJECT ENCODING key

# 备份
redis-cli BGSAVE
redis-cli BGREWRITEAOF
redis-cli LASTSAVE

# 恢复
redis-cli SHUTDOWN NOSAVE       # 危险

# 集群
redis-cli CLUSTER INFO
redis-cli CLUSTER NODES
redis-cli CLUSTER SLOTS
redis-cli --cluster check host:port
```

### 13.3 关键参考

- [Redis 官方文档](https://redis.io/docs/)
- [阿里云 Redis](https://help.aliyun.com/product/26340.html)
- [Redis 7.0 Release Notes](https://github.com/redis/redis/releases/tag/7.0.0)
- [Redis 集群规范](https://redis.io/docs/reference/cluster-spec/)
- 内部关联：[Redis集成评估与实施方案](./Redis集成评估与实施方案.md)

---

*文档版本: v1.0*
*最后更新: 2026-06-05*
*下次评审: Phase 2 启动时（建议 2026 Q3）*
