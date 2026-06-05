# Redis 集成测试与验收文档（V1.0）

> **文档版本**：v1.0
> **创建日期**：2026-06-05
> **文档类型**：测试方案 + 验收标准
> **关联文档**：[Redis集成评估与实施方案.md](./Redis集成评估与实施方案.md) ｜ [Redis部署与运维文档.md](./Redis部署与运维文档.md)
> **状态**：待评审

---

## 1. 文档目的

本文档定义 Redis 集成全生命周期的测试策略、验收标准、测试用例、缺陷分级与上线准入门槛。覆盖：

1. **客户端 L1 缓存**（当前阶段）
2. **服务端 L2 Redis 集成**（Phase 2）
3. **部署与运维**（灾备、扩缩容、监控）
4. **回滚与降级**（异常处理）

---

## 2. 测试策略总览

### 2.1 测试金字塔

```
              /\
             /  \         E2E（5%）
            /────\        关键业务链路
           /      \
          / 集成   \      集成测试（25%）
         /  测试    \     多组件协作
        /────────────\
       /              \
      /   单元测试     \   单元测试（70%）
     /     (Dart/Go)    \ 函数/方法
    /────────────────────\
```

### 2.2 测试分层

| 层级 | 范围 | 工具 | 覆盖率目标 |
|---|---|---|---|
| **单元** | CacheService / 序列化 / Key 拼接 | `flutter test`（Dart）<br>`go test`（服务端） | ≥ 80% |
| **集成** | BFF ↔ Redis、BFF ↔ DB | TestContainers（Redis）+ 真实 BFF | ≥ 60% |
| **E2E** | Flutter → BFF → Redis 全链路 | Appium / Patrol / k6 | 核心路径 100% |
| **性能** | QPS / 延迟 / 内存 | wrk / k6 / vegeta / redis-benchmark | 关键场景全过 |
| **灾备** | 节点宕机 / 网络分区 / 脑裂 | chaos-mesh / toxiproxy | 季度演练 |
| **安全** | 注入 / 未授权 / 加密 | sqlmap / 自研 / OpenVAS | 必过 |

---

## 3. 客户端 L1 缓存测试（当前阶段）

### 3.1 单元测试用例

#### 3.1.1 `MemoryCacheService`

| ID | 用例 | 预期 |
|---|---|---|
| UT-CACHE-001 | set + get（String） | 一致 |
| UT-CACHE-002 | set + get（int / double / bool） | 类型正确 |
| UT-CACHE-003 | set + get（Map / List JSON） | 反序列化正确 |
| UT-CACHE-004 | TTL 过期后 get | 返回 null |
| UT-CACHE-005 | remove 已存在 key | 成功 |
| UT-CACHE-006 | remove 不存在 key | 无异常 |
| UT-CACHE-007 | clear 后 get | 全部 null |
| UT-CACHE-008 | exists（存在/过期/不存在） | true/false/false |
| UT-CACHE-009 | namespace 隔离 | 互不影响 |
| UT-CACHE-010 | 10000 条读写压力 | P99 < 5ms |

#### 3.1.2 `CacheManager`（仅 L1 模式）

| ID | 用例 | 预期 |
|---|---|---|
| UT-CM-001 | 默认 L1 set/get | 命中 |
| UT-CM-002 | enableRedis=false 时 get | 走 L1 |
| UT-CM-003 | L1 失败时降级 | 不抛异常 |
| UT-CM-004 | clear 全部 | L1 全部清除 |

#### 3.1.3 `ReplayCache`

| ID | 用例 | 预期 |
|---|---|---|
| UT-RC-001 | 首次 getSession | 返回 DB 数据并缓存 |
| UT-RC-002 | 二次 getSession | 命中缓存 |
| UT-RC-003 | getTrades 未缓存 | 触发 DB 查询 |
| UT-CACHE-004 | addSession 后 getSession | 立即返回 |
| UT-CACHE-005 | removeSession | 缓存清空 |
| UT-CACHE-006 | clear | 全清 |

### 3.2 集成测试用例

| ID | 用例 | 验证点 |
|---|---|---|
| IT-L1-001 | 首页加载 → K线查询 | L1 命中，DB 1 次 |
| IT-L1-002 | 复盘页加载 → 第二次进入 | Session/Trade/K线全 L1 命中 |
| IT-L1-003 | 换股 → 旧 symbol 缓存清理 | 旧 key 数量下降 |
| IT-L1-004 | 训练完成 → 复盘 | 双写生效，零 DB 读 |

### 3.3 验收标准

| 项 | 标准 |
|---|---|
| 单元测试通过率 | 100% |
| 单元测试覆盖率 | ≥ 80% |
| 现有功能无回归 | 100% |
| 关键路径 P99 延迟 | < 500ms（不变） |

---

## 4. 服务端 L2 Redis 测试（Phase 2）

### 4.1 单元测试用例（Go BFF）

#### 4.1.1 Redis 客户端封装

| ID | 用例 | 预期 |
|---|---|---|
| UT-REDIS-001 | Set + Get | 一致 |
| UT-REDIS-002 | SetNX（key 存在） | 返回 false |
| UT-REDIS-003 | SetNX（key 不存在） | 返回 true，写入成功 |
| UT-REDIS-004 | Del 存在 key | 返回 1 |
| UT-REDIS-005 | Expire 设置 | 后续 TTL 正确 |
| UT-REDIS-006 | Pipeline 10 写 | 全部成功 |
| UT-REDIS-007 | TTL 抖动 | 落在 ±10% 范围 |
| UT-REDIS-008 | 连接超时（30ms） | 报错并降级 |
| UT-REDIS-009 | JSON 序列化错误 | 返回 err |
| UT-REDIS-010 | Lua 脚本执行 | 原子性生效 |

#### 4.1.2 业务方法

| ID | 用例 | 预期 |
|---|---|---|
| UT-BIZ-001 | GetOrLoad（命中） | 不调用 loader |
| UT-BIZ-002 | GetOrLoad（未命中） | 调用 loader 并写缓存 |
| UT-BIZ-003 | GetOrLoad（DB 错误） | 不写缓存，返回 err |
| UT-BIZ-004 | AcquireLock + Release | 互斥生效 |
| UT-BIZ-005 | AcquireLock（已持有） | 返回 ErrLockHeld |
| UT-BIZ-006 | Allow 在限流内 | true |
| UT-BIZ-007 | Allow 超限流 | false |
| UT-BIZ-008 | Publish + Subscribe | 消息可达 |

### 4.2 集成测试用例（TestContainers）

```go
// integration/cache_test.go
func TestRedisIntegration(t *testing.T) {
    // 启动 Redis 容器
    ctx := context.Background()
    redisC, _ := redis.RunContainer(ctx,
        testcontainers.WithImage("redis:7.2-alpine"),
    )
    defer redisC.Terminate(ctx)

    url, _ := redisC.ConnectionString(ctx)
    client := redis.NewClient(&redis.Options{Addr: url})
    defer client.Close()

    t.Run("GetOrLoad 完整流程", func(t *testing.T) {
        // 1. 首次加载
        // 2. 验证 Redis 中有 key
        // 3. 二次加载验证命中
    })

    t.Run("TTL 过期", func(t *testing.T) {
        // 设置短 TTL，验证过期
    })
}
```

| ID | 用例 | 验证点 |
|---|---|---|
| IT-REDIS-001 | Set + Get + Del 完整流程 | 数据正确 |
| IT-REDIS-002 | TTL 自然过期 | 自动清理 |
| IT-REDIS-003 | Pipeline 1000 keys | 100% 成功 |
| IT-REDIS-004 | Cluster 16384 slot | 全部 assigned |
| IT-REDIS-005 | 节点故障 failover | BFF 重连后正常 |
| IT-REDIS-006 | 大 key（1MB）读写 | 性能符合预期 |
| IT-REDIS-007 | Sentinel 自动切换 | < 30s 恢复 |

### 4.3 端到端测试用例

| ID | 场景 | 步骤 | 预期 |
|---|---|---|---|
| E2E-REDIS-001 | 用户登录 | 客户端登录 → 写 Session 到 Redis → 后续请求命中 | 第二次请求延迟 < 10ms |
| E2E-REDIS-002 | K线查询 | 客户端拉取 K 线 → BFF 读 Redis 命中 | P99 < 30ms |
| E2E-REDIS-003 | 训练完成 | 写入 DB + 双写 Redis | 复盘页立即可访问 |
| E2E-REDIS-004 | 限流生效 | 1min 内 100 次买入 | 第 61 次返回 429 |
| E2E-REDIS-005 | 排行榜 | 多次训练后查询 | ZSET 排名正确 |
| E2E-REDIS-006 | 分布式锁 | 两个客户端同时训练同一标的 | 第二个返回"训练进行中" |

### 4.4 性能测试用例

| ID | 场景 | 工具 | 指标 | 阈值 |
|---|---|---|---|---|
| PT-001 | 冷启动 P99 | k6 | 首次响应 | < 200ms |
| PT-002 | 稳态 1000 QPS | k6 持续 30min | P99 / 错误率 | < 50ms / < 0.1% |
| PT-003 | 突发 5000 QPS | k6 1min 峰值 | P99 / 错误率 | < 150ms / < 0.5% |
| PT-004 | 大 key 1MB | redis-benchmark | QPS | > 5,000 |
| PT-005 | 100w key 容量 | redis-benchmark | 内存 | < 8GB |
| PT-006 | Pipeline 100 批量 | redis-benchmark | QPS | > 50,000 |
| PT-007 | 命中率验证 | 自研脚本 | 命中率 | > 70% |

### 4.5 灾备测试用例（chaos-mesh / toxiproxy）

| ID | 场景 | 操作 | 验收 |
|---|---|---|---|
| DR-001 | 单节点宕机 | `kill -9 redis-server` | Sentinel < 30s 切换；BFF 零感知 |
| DR-002 | 主从切换 | `SENTINEL FAILOVER` | BFF 1s 内重连 |
| DR-003 | 网络分区（10s） | toxiproxy 阻断 | 客户端降级到 DB |
| DR-004 | Redis 内存满 | 灌满 + 写入 | 触发 LRU 淘汰，不影响 BFF |
| DR-005 | AOF 重写阻塞 | 持续高频写 | 不影响主线程 |
| DR-006 | 节点重启 | `systemctl restart` | < 10s 恢复 |
| DR-007 | 集群脑裂 | 模拟 split-brain | 启用 `cluster-require-full-coverage=no` 保护 |
| DR-008 | 数据误删 | `FLUSHDB` | 启用 rename-command 拦截，告警 |

### 4.6 安全测试用例

| ID | 项 | 验证点 | 工具 |
|---|---|---|---|
| SEC-001 | 未授权访问 | 无密码连接 | redis-cli |
| SEC-002 | 危险命令 | FLUSHDB/KEYS 已重命名 | redis-cli |
| SEC-003 | 注入 | Key 含特殊字符 | 自研 |
| SEC-004 | 网络隔离 | 外网不可访问 | telnet / nmap |
| SEC-005 | 传输加密 | TLS 连接 | openssl s_client |
| SEC-006 | ACL 权限 | 用户越权访问被拒 | redis-cli ACL |
| SEC-007 | 审计日志 | 命令可追溯 | 检查 audit.log |

---

## 5. 验收标准（完整上线准入）

### 5.1 功能验收

| 项 | 标准 | 验证方式 |
|---|---|---|
| 客户端 L1 全部用例 | 100% 通过 | `flutter test` |
| 服务端 L2 全部用例 | 100% 通过 | `go test ./...` |
| 集成测试 | 100% 通过 | TestContainers |
| E2E 核心路径 | 100% 通过 | Patrol / k6 |
| 现有业务无回归 | 100% 业务功能可用 | 手动 + 自动化 |

### 5.2 性能验收

| 指标 | 目标 | 实测 | 通过 |
|---|---|---|---|
| K线查询 P99 | < 50ms | ___ms | ☐ |
| Session 查询 P99 | < 10ms | ___ms | ☐ |
| 命中率 | > 70% | __% | ☐ |
| 错误率 | < 0.1% | __% | ☐ |
| BFF QPS | > 20,000 | ___ | ☐ |

### 5.3 可用性验收

| 项 | 标准 | 验证 |
|---|---|---|
| Redis 故障 → 降级 | < 1s | chaos-mesh |
| Sentinel 切换 | < 30s | DR-001 |
| 数据持久化 | AOF + RDB 正常 | `INFO persistence` |
| 备份恢复 | RPO < 6h / RTO < 30min | 演练 |
| 监控告警 | 关键指标全覆盖 | Grafana |

### 5.4 质量验收

| 项 | 标准 | 验证 |
|---|---|---|
| 单元测试覆盖率 | ≥ 80% | `flutter test --coverage` / `go test -cover` |
| 代码 Lint | 0 错误 | `flutter analyze` / `golangci-lint` |
| 代码风格 | 100% 符合 | `dart format` / `gofmt` |
| 文档 | 完整 | 本文档 + 关联文档 |
| 变更评审 | 已通过 | CR 记录 |

### 5.5 流程验收

| 项 | 标准 |
|---|---|
| 灰度发布 | dev → stg 100% → pre 10/50/100% → prod 10/50/100% |
| 回滚演练 | 已完成 1 次 |
| Runbook | 完整，oncall 培训完成 |
| 监控告警 | 已配，触发验证通过 |
| 容量规划 | 未来 6 个月容量确认 |

---

## 6. 缺陷分级

| 等级 | 描述 | 修复 SLA | 上线阻塞 |
|---|---|---|---|
| **P0 致命** | 数据丢失、Redis 不可用、命中率 < 30% | 4h | 阻塞 |
| **P1 严重** | 性能严重不达标、监控失效 | 24h | 阻塞 |
| **P2 一般** | 非核心功能异常、UI 提示问题 | 1 周 | 不阻塞（带已知问题上线） |
| **P3 轻微** | 文档错误、日志不完整 | 1 月 | 不阻塞 |

---

## 7. 上线准入清单（Go-Live Checklist）

### 7.1 代码

- [ ] 单元测试 100% 通过
- [ ] 集成测试 100% 通过
- [ ] E2E 核心路径 100% 通过
- [ ] Code Review 通过
- [ ] Lint / Format 0 错误
- [ ] 配置中心已配

### 7.2 部署

- [ ] dev / staging / pre / prod 环境 Redis 已就绪
- [ ] BFF 已部署并连接 Redis
- [ ] 命名空间 / TTL / 灰度配置已配
- [ ] DNS / 负载均衡 / 安全组 OK

### 7.3 监控

- [ ] Prometheus exporter 部署
- [ ] Grafana 看板配置
- [ ] 告警规则配置 + 通知渠道（飞书/钉钉）测试通过
- [ ] 日志采集到 ELK / Loki
- [ ] 业务埋点接入

### 7.4 运维

- [ ] 备份脚本部署 + 验证
- [ ] 恢复演练完成
- [ ] 故障 Runbook 编写
- [ ] oncall 培训完成
- [ ] 灾备切换演练通过

### 7.5 业务

- [ ] 灰度计划（10% → 50% → 100%）制定
- [ ] 回滚脚本准备
- [ ] 用户公告（如果涉及行为变化）
- [ ] 客服 / FAQ 准备
- [ ] 业务监控指标基线建立

### 7.6 文档

- [ ] 评估与实施文档（本文档集）
- [ ] API 文档更新
- [ ] 故障 Runbook
- [ ] 变更日志（CHANGELOG）

---

## 8. 回归测试（每次发版必跑）

### 8.1 客户端冒烟

```bash
flutter test test/cache/ -v
flutter drive --target=test_driver/app.dart
```

### 8.2 服务端冒烟

```bash
go test ./cache/... -v
go test ./integration/... -v
k6 run scripts/loadtest.js
```

### 8.3 手动验证清单

- [ ] 首页加载正常
- [ ] 选股查询正常
- [ ] 实战页 K线显示
- [ ] 复盘页进入 < 500ms
- [ ] 训练完成可立即复盘
- [ ] 记录页列表正常
- [ ] 个人中心正常

---

## 9. 监控验证清单

| 指标 | 预期值 | 实测值 | 通过 |
|---|---|---|---|
| Redis 进程 | running | ___ | ☐ |
| 内存使用 | < 80% | __% | ☐ |
| 连接数 | < 80% | __ | ☐ |
| 命中率 | > 70% | __% | ☐ |
| P99 延迟 | < 50ms | __ms | ☐ |
| 慢查询 | 0 | __ | ☐ |
| 主从同步 | OK | ___ | ☐ |
| 集群状态 | ok | ___ | ☐ |
| BFF 错误率 | < 0.1% | __% | ☐ |
| 告警测试 | 触发可达 | ___ | ☐ |

---

## 10. 附录

### 10.1 测试环境

| 环境 | Redis 部署 | 数据 | 用途 |
|---|---|---|---|
| dev (单机) | Docker | 测试数据 | 开发 |
| ci（CI/CD） | TestContainers | 空 | 自动化 |
| staging | Sentinel 1M2R | 仿真 | 集成测试 |
| pre | Cluster 3M3R | 生产脱敏副本 | 预发 |
| prod | Cluster 6M6R | 真实 | 生产 |

### 10.2 关键命令速查

```bash
# 查看命中率
redis-cli INFO stats | grep keyspace

# 查看大 key
redis-cli --bigkeys

# 查看慢查询
redis-cli SLOWLOG GET 10

# 查看连接
redis-cli CLIENT LIST

# 监控实时
redis-cli MONITOR

# 性能基线
redis-benchmark -h host -p 6379 -a pass -t set,get -n 100000 -c 50
```

### 10.3 工具清单

| 工具 | 用途 |
|---|---|
| TestContainers（Go/Python） | 集成测试 |
| k6 / wrk | 性能测试 |
| chaos-mesh / toxiproxy | 灾备演练 |
| redis-benchmark | 原生性能 |
| redis-cli | 调试 |
| Prometheus + Grafana | 监控 |
| redis_exporter | 指标导出 |

### 10.4 参考

- [Redis 集成评估与实施方案](./Redis集成评估与实施方案.md)
- [Redis 部署与运维文档](./Redis部署与运维文档.md)
- [项目测试策略](../test/测试说明文档.md)
- [Flutter 移动端架构规范](../project/Flutter移动端架构规范.md)

---

*文档版本: v1.0*
*最后更新: 2026-06-05*
