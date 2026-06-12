# K线训练营App - Docker 部署方案

**文档版本**: v1.0  
**创建日期**: 2026-06-12  
**最后更新**: 2026-06-12  
**文档类型**: 技术方案文档  

---

## 1. 概述

本文档描述 K线训练营App 的 Docker 统一管理方案，涵盖当前开发环境 Docker 化以及未来云服务器部署的完整架构设计。

### 1.1 适用范围

| 阶段 | 适用场景 | 状态 |
|------|----------|------|
| **Phase 1** | 开发环境统一、本地测试 | 当前阶段 |
| **Phase 2** | 阿里云 ECS 生产部署 | 规划中 |

### 1.2 技术选型

| 组件 | 技术选择 | 选型理由 |
|------|----------|----------|
| 云平台 | 阿里云 | 国内主流云平台，访问速度快，生态完善 |
| BFF 层 | Dart (Aqueduct) | 与 Flutter 同语言，团队技术栈统一 |
| 缓存层 | 阿里云 Redis Cluster | 热点数据缓存、会话管理 |
| 数据库 | 阿里云 RDS MySQL 8.0 | 高可用关系型数据库 |
| 时序数据 | 阿里云 OTS | 海量 K 线数据优化存储 |

---

## 2. Phase 1：开发环境 Docker 化

### 2.1 目标

- 统一团队开发环境，确保所有开发者使用相同的 Flutter/Dart 版本
- 本地 Redis 测试环境，验证缓存功能
- 简化环境配置，降低新人上手成本

### 2.2 架构图

```
┌─────────────────────────────────────────────────────────────┐
│                    本地开发环境                              │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │              Docker Compose                          │   │
│  │                                                     │   │
│  │  ┌─────────────────┐    ┌─────────────────┐       │   │
│  │  │  Flutter Dev    │    │     Redis       │       │   │
│  │  │  (cirrusci)     │    │   (7.2-alpine)  │       │   │
│  │  │                 │    │                 │       │   │
│  │  │  Port: 8080     │    │   Port: 6379    │       │   │
│  │  │                 │    │                 │       │   │
│  │  │  Volume:        │    │   Volume:       │       │   │
│  │  │  - ./app        │    │   redis-data    │       │   │
│  │  │  - flutter-cache│    │                 │       │   │
│  │  └─────────────────┘    └─────────────────┘       │   │
│  │                                                     │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

### 2.3 Dockerfile.dev

```dockerfile
# 基于官方 Flutter 镜像
FROM cirrusci/flutter:3.41.9

# 设置工作目录
WORKDIR /app

# 安装依赖
RUN flutter pub get

# 暴露端口（用于 Hot Reload）
EXPOSE 8080

# 设置环境变量（解决 macOS GPU 着色器问题）
ENV FLUTTER_DISABLE_GPU_SHADERS=true

# 默认命令
CMD ["flutter", "run", "--web-hostname", "0.0.0.0", "--web-port", "8080"]
```

### 2.4 docker-compose.dev.yml

```yaml
version: '3.8'

services:
  flutter-dev:
    build:
      context: .
      dockerfile: Dockerfile.dev
    container_name: kline-flutter-dev
    volumes:
      - .:/app
      - flutter-cache:/root/.pub-cache
    ports:
      - "8080:8080"
    environment:
      - FLUTTER_DISABLE_GPU_SHADERS=true
    command: flutter run --web-hostname 0.0.0.0 --web-port 8080

  redis:
    image: redis:7.2-alpine
    container_name: kline-redis-dev
    ports:
      - "6379:6379"
    volumes:
      - redis-data:/data
    command: redis-server --appendonly yes
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  flutter-cache:
    name: kline-flutter-cache
  redis-data:
    name: kline-redis-data
```

### 2.5 使用命令

```bash
# 启动开发环境
docker-compose -f docker-compose.dev.yml up -d

# 查看日志
docker-compose -f docker-compose.dev.yml logs -f flutter-dev

# 进入 Flutter 容器
docker exec -it kline-flutter-dev bash

# 停止服务
docker-compose -f docker-compose.dev.yml down

# 清理缓存
docker-compose -f docker-compose.dev.yml down -v
```

---

## 3. Phase 2：阿里云生产部署

### 3.1 目标

- 高可用 BFF 服务部署
- 分布式缓存层接入
- 数据库云端迁移
- 容器化弹性伸缩

### 3.2 整体架构

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          阿里云整体架构                                  │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                      用户访问层                                  │   │
│  │                                                                 │   │
│  │  ┌─────────────┐                                                │   │
│  │  │   CDN       │  静态资源加速                                  │   │
│  │  │  (全站加速)  │                                                │   │
│  │  └──────┬──────┘                                                │   │
│  │         │                                                       │   │
│  │  ┌──────▼──────┐                                                │   │
│  │  │    SLB      │  公网负载均衡                                  │   │
│  │  │  (负载均衡)  │                                                │   │
│  │  └──────┬──────┘                                                │   │
│  │         │                                                       │   │
│  └─────────┼───────────────────────────────────────────────────────┘   │
│            │                                                            │
│  ┌─────────▼───────────────────────────────────────────────────────┐   │
│  │                      ECS 集群                                   │   │
│  │                                                                 │   │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐            │   │
│  │  │   Nginx     │  │   Nginx     │  │   Nginx     │            │   │
│  │  │  (反向代理)  │  │  (反向代理)  │  │  (反向代理)  │            │   │
│  │  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘            │   │
│  │         │                │                │                    │   │
│  │  ┌──────▼──────┐  ┌──────▼──────┐  ┌──────▼──────┐            │   │
│  │  │  Dart BFF   │  │  Dart BFF   │  │  Dart BFF   │            │   │
│  │  │ (Aqueduct)  │  │ (Aqueduct)  │  │ (Aqueduct)  │            │   │
│  │  │             │  │             │  │             │            │   │
│  │  │  Port:8080  │  │  Port:8080  │  │  Port:8080  │            │   │
│  │  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘            │   │
│  │         │                │                │                    │   │
│  │         └────────────────┼────────────────┘                    │   │
│  │                          │                                     │   │
│  └──────────────────────────┼─────────────────────────────────────┘   │
│                             │                                          │
│  ┌──────────────────────────▼─────────────────────────────────────┐   │
│  │                      数据层                                     │   │
│  │                                                                 │   │
│  │  ┌─────────────────────────────────────────────────────────┐   │   │
│  │  │              阿里云 Redis Cluster                       │   │   │
│  │  │            (热点缓存 / 会话管理)                         │   │   │
│  │  │                                                         │   │   │
│  │  │  ┌─────────┐  ┌─────────┐  ┌─────────┐                │   │   │
│  │  │  │ Master  │  │ Master  │  │ Master  │                │   │   │
│  │  │  │  Node1  │  │  Node2  │  │  Node3  │                │   │   │
│  │  │  └────┬────┘  └────┬────┘  └────┬────┘                │   │   │
│  │  │       │            │            │                      │   │   │
│  │  │  ┌────▼────┐  ┌────▼────┐  ┌────▼────┐                │   │   │
│  │  │  │ Replica │  │ Replica │  │ Replica │                │   │   │
│  │  │  │  Node1  │  │  Node2  │  │  Node3  │                │   │   │
│  │  │  └─────────┘  └─────────┘  └─────────┘                │   │   │
│  │  └─────────────────────────────────────────────────────────┘   │   │
│  │                          │                                     │   │
│  │  ┌────────────────────────▼─────────────────────────────────┐   │   │
│  │  │              阿里云 RDS MySQL 8.0                        │   │   │
│  │  │         (用户数据 / 交易记录 / 训练数据)                  │   │   │
│  │  │                                                         │   │   │
│  │  │  ┌─────────────┐        ┌─────────────┐                │   │   │
│  │  │  │   Primary   │  ───▶  │   Replica   │                │   │   │
│  │  │  │   Instance  │        │   Instance  │                │   │   │
│  │  │  └─────────────┘        └─────────────┘                │   │   │
│  │  └─────────────────────────────────────────────────────────┘   │   │
│  │                          │                                     │   │
│  │  ┌────────────────────────▼─────────────────────────────────┐   │   │
│  │  │              阿里云 OTS                                  │   │   │
│  │  │         (海量 K 线时序数据)                               │   │   │
│  │  │                                                         │   │   │
│  │  │  ┌─────────────────────────────────────────────────┐    │   │   │
│  │  │  │              高性能实例                          │    │   │   │
│  │  │  │  (按时间范围高效查询 K 线数据)                    │    │   │   │
│  │  │  └─────────────────────────────────────────────────┘    │   │   │
│  │  └─────────────────────────────────────────────────────────┘   │   │
│  │                                                                 │   │
│  └─────────────────────────────────────────────────────────────────┘   │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

### 3.3 Dart BFF Dockerfile.prod

```dockerfile
# 多阶段构建 - Dart BFF 服务
FROM google/dart:3.2 AS builder

WORKDIR /app

# 复制依赖文件
COPY pubspec.* ./
RUN dart pub get

# 复制源代码
COPY . .

# 编译为可执行文件
RUN dart compile exe bin/server.dart -o bin/server

# 生产镜像 - 最小化
FROM scratch

WORKDIR /app

# 复制编译产物
COPY --from=builder /app/bin/server .

# 复制 CA 证书（用于 HTTPS 连接）
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

# 暴露端口
EXPOSE 8080

# 运行服务
CMD ["./server"]
```

### 3.4 docker-compose.prod.yml

```yaml
version: '3.8'

services:
  bff:
    build:
      context: ./backend
      dockerfile: Dockerfile.prod
    image: registry.cn-hangzhou.aliyuncs.com/kline-trainer/bff-service:latest
    container_name: kline-bff
    ports:
      - "8080:8080"
    environment:
      - REDIS_HOST=${REDIS_HOST}
      - REDIS_PORT=6379
      - REDIS_PASSWORD=${REDIS_PASSWORD}
      - MYSQL_HOST=${MYSQL_HOST}
      - MYSQL_PORT=3306
      - MYSQL_USER=${MYSQL_USER}
      - MYSQL_PASSWORD=${MYSQL_PASSWORD}
      - MYSQL_DATABASE=kline_trainer
      - OTS_ENDPOINT=${OTS_ENDPOINT}
      - OTS_ACCESS_KEY=${OTS_ACCESS_KEY}
      - OTS_ACCESS_SECRET=${OTS_ACCESS_SECRET}
      - OTS_INSTANCE_NAME=kline-timeseries
    deploy:
      replicas: 3
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  nginx:
    image: nginx:1.25-alpine
    container_name: kline-nginx
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/conf.d:/etc/nginx/conf.d
      - ./nginx/cert:/etc/nginx/cert
      - nginx-logs:/var/log/nginx
    depends_on:
      - bff
    deploy:
      replicas: 1
      restart_policy:
        condition: on-failure

volumes:
  nginx-logs:
    name: kline-nginx-logs
```

### 3.5 Nginx 配置

**nginx/conf.d/default.conf**：

```nginx
upstream bff_backend {
    least_conn;
    server bff:8080 weight=5;
    keepalive 32;
}

server {
    listen 80;
    server_name api.kline-trainer.com;
    
    # 强制 HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name api.kline-trainer.com;
    
    # SSL 配置
    ssl_certificate /etc/nginx/cert/api.kline-trainer.com.pem;
    ssl_certificate_key /etc/nginx/cert/api.kline-trainer.com.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256;
    ssl_prefer_server_ciphers off;
    
    # 安全头
    add_header X-Frame-Options DENY;
    add_header X-Content-Type-Options nosniff;
    add_header X-XSS-Protection "1; mode=block";
    
    # API 路由
    location /api/ {
        proxy_pass http://bff_backend;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Connection "";
        
        # 超时配置
        proxy_connect_timeout 10s;
        proxy_send_timeout 30s;
        proxy_read_timeout 30s;
        
        # 缓冲配置
        proxy_buffering on;
        proxy_buffer_size 4k;
        proxy_buffers 8 32k;
    }
    
    # 健康检查
    location /health {
        proxy_pass http://bff_backend/health;
        access_log off;
    }
}
```

---

## 4. CI/CD 流程

### 4.1 GitHub Actions 工作流

**.github/workflows/docker-ci.yml**：

```yaml
name: Docker CI/CD Pipeline

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

env:
  REGISTRY: registry.cn-hangzhou.aliyuncs.com
  IMAGE_NAME: kline-trainer/bff-service

jobs:
  build-and-test:
    runs-on: ubuntu-latest
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3
      
      - name: Cache Docker layers
        uses: actions/cache@v4
        with:
          path: /tmp/.buildx-cache
          key: ${{ runner.os }}-buildx-${{ github.sha }}
          restore-keys: |
            ${{ runner.os }}-buildx-
      
      - name: Build BFF image
        uses: docker/build-push-action@v5
        with:
          context: ./backend
          file: ./backend/Dockerfile.prod
          push: false
          load: true
          tags: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
          cache-from: type=local,src=/tmp/.buildx-cache
          cache-to: type=local,dest=/tmp/.buildx-cache-new,mode=max
      
      - name: Run tests
        run: |
          docker run --rm \
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }} \
            dart test
      
      - name: Move cache
        run: |
          rm -rf /tmp/.buildx-cache
          mv /tmp/.buildx-cache-new /tmp/.buildx-cache

  push-and-deploy:
    needs: build-and-test
    runs-on: ubuntu-latest
    if: github.ref == 'refs/heads/main'
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Login to Alibaba Cloud Container Registry
        uses: docker/login-action@v3
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ secrets.ACR_USERNAME }}
          password: ${{ secrets.ACR_PASSWORD }}
      
      - name: Build and push image
        uses: docker/build-push-action@v5
        with:
          context: ./backend
          file: ./backend/Dockerfile.prod
          push: true
          tags: |
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
      
      - name: Deploy to ECS
        uses: appleboy/ssh-action@v1.0.3
        with:
          host: ${{ secrets.ECS_HOST }}
          username: ${{ secrets.ECS_USER }}
          key: ${{ secrets.ECS_SSH_KEY }}
          script: |
            # 拉取最新镜像
            docker pull ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
            
            # 停止旧容器
            docker-compose -f docker-compose.prod.yml down
            
            # 启动新容器
            docker-compose -f docker-compose.prod.yml up -d
            
            # 健康检查
            sleep 10
            curl -f http://localhost:8080/health || exit 1
            
            # 清理旧镜像
            docker image prune -f
```

### 4.2 部署流程图

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        CI/CD 部署流程                                    │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  ┌─────────────┐                                                        │
│  │  代码提交   │                                                        │
│  │  git push   │                                                        │
│  └──────┬──────┘                                                        │
│         │                                                               │
│  ┌──────▼──────┐                                                        │
│  │ GitHub      │                                                        │
│  │ Actions     │                                                        │
│  │ 触发构建    │                                                        │
│  └──────┬──────┘                                                        │
│         │                                                               │
│  ┌──────▼──────┐    ┌─────────────────────────────────────────────┐    │
│  │  构建镜像   │──▶ │  1. Checkout 代码                            │    │
│  │             │    │  2. Setup Docker Buildx                      │    │
│  │             │    │  3. Build Docker Image                       │    │
│  │             │    │  4. Run Tests                                │    │
│  └──────┬──────┘    └─────────────────────────────────────────────┘    │
│         │                                                               │
│  ┌──────▼──────┐                                                        │
│  │  测试验证   │                                                        │
│  │             │                                                        │
│  │  dart test  │                                                        │
│  └──────┬──────┘                                                        │
│         │                                                               │
│         ├─────────────── 测试失败 ───────────────▶ 通知开发者           │
│         │                                                               │
│  ┌──────▼──────┐    ┌─────────────────────────────────────────────┐    │
│  │  推送镜像   │──▶ │  1. Login ACR                                │    │
│  │  (ACR)      │    │  2. Push Image                               │    │
│  │             │    │  3. Tag latest                               │    │
│  └──────┬──────┘    └─────────────────────────────────────────────┘    │
│         │                                                               │
│  ┌──────▼──────┐    ┌─────────────────────────────────────────────┐    │
│  │  部署到 ECS │──▶ │  1. SSH 连接 ECS                             │    │
│  │             │    │  2. Pull latest image                        │    │
│  │             │    │  3. docker-compose down                      │    │
│  │             │    │  4. docker-compose up -d                     │    │
│  │             │    │  5. Health check                             │    │
│  │             │    │  6. Clean old images                         │    │
│  └──────┬──────┘    └─────────────────────────────────────────────┘    │
│         │                                                               │
│  ┌──────▼──────┐                                                        │
│  │  健康检查   │                                                        │
│  │             │                                                        │
│  │  curl /health│                                                       │
│  └──────┬──────┘                                                        │
│         │                                                               │
│         ├─────────────── 检查失败 ───────────────▶ 回滚部署             │
│         │                                                               │
│  ┌──────▼──────┐                                                        │
│  │  部署成功   │                                                        │
│  │             │                                                        │
│  │  服务上线   │                                                        │
│  └─────────────┘                                                        │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 5. 阿里云资源配置

### 5.1 资源清单

| 资源类型 | 推荐配置 | 数量 | 用途 | 月费用估算 |
|----------|----------|------|------|------------|
| **ECS** | 4核8GB，CentOS 7.9 | 3台 | Dart BFF 服务 | ¥600-900 |
| **RDS MySQL** | 8.0版本，4核8GB，100GB存储 | 1主1备 | 主数据库 | ¥800-1200 |
| **Redis Cluster** | 社区版 6.x，4GB × 3节点 | 3主3备 | 缓存层 | ¥400-600 |
| **OTS** | 高性能实例，按量付费 | 1实例 | K线时序数据 | ¥200-500 |
| **SLB** | 公网负载均衡，按量付费 | 1实例 | 流量分发 | ¥100-200 |
| **CDN** | 全站加速，按流量付费 | 1实例 | 静态资源加速 | ¥100-300 |
| **OSS** | 标准存储，100GB | 1实例 | 文件存储 | ¥50-100 |
| **合计** | - | - | - | **¥2250-3800** |

### 5.2 ECS 实例配置详情

```yaml
# ECS 实例规格
InstanceType: ecs.c6.xlarge  # 4核8GB
ImageId: centos_7_9_x64_20G_alibase
SystemDisk:
  Category: cloud_ssd
  Size: 40
DataDisk:
  Category: cloud_ssd
  Size: 100

# 安全组规则
SecurityGroupRules:
  - Port: 22
    Source: 0.0.0.0/0  # SSH（建议限制IP）
  - Port: 80
    Source: 0.0.0.0/0
  - Port: 443
    Source: 0.0.0.0/0
  - Port: 8080
    Source: 10.0.0.0/8  # 仅内网访问
```

### 5.3 RDS MySQL 配置详情

```yaml
# RDS 实例规格
Engine: MySQL
EngineVersion: 8.0
InstanceType: rds.mysql.s3.large  # 4核8GB
Storage: 100GB
StorageType: cloud_ssd

# 高可用配置
AvailabilityMode: HA  # 主备高可用
BackupRetentionPeriod: 7  # 备份保留7天
BackupTime: 03:00-04:00  # 备份时间窗口

# 参数配置
Parameters:
  max_connections: 1000
  innodb_buffer_pool_size: 6G
  slow_query_log: ON
  long_query_time: 2
```

### 5.4 Redis Cluster 配置详情

```yaml
# Redis 实例规格
Engine: Redis
EngineVersion: 6.0
InstanceType: redis.master.small.default  # 4GB
ArchitectureType: cluster  # 集群架构
ShardCount: 3  # 3个分片
ReplicaCount: 1  # 每分片1个副本

# 网络配置
VpcId: vpc-xxx
VSwitchId: vsw-xxx
SecurityGroupId: sg-xxx

# 参数配置
Parameters:
  maxmemory-policy: allkeys-lru
  timeout: 300
  tcp-keepalive: 60
```

---

## 6. 监控与运维

### 6.1 监控指标

| 监控维度 | 关键指标 | 告警阈值 |
|----------|----------|----------|
| **BFF 服务** | CPU使用率 > 80% | P1告警 |
| | 内存使用率 > 85% | P1告警 |
| | 请求响应时间 P99 > 500ms | P2告警 |
| | 错误率 > 1% | P1告警 |
| **Redis** | 内存使用率 > 80% | P1告警 |
| | 连接数 > 80% maxclients | P2告警 |
| | 命中率 < 50% | P2告警 |
| **MySQL** | CPU使用率 > 80% | P1告警 |
| | 连接数 > 80% max_connections | P2告警 |
| | 慢查询数 > 100/分钟 | P2告警 |
| **OTS** | 请求延迟 > 100ms | P2告警 |
| | 请求错误率 > 1% | P1告警 |

### 6.2 日志收集

```yaml
# 日志收集架构
LogCollection:
  - Source: /var/log/nginx/*.log
    Destination: 阿里云 SLS
    Parser: nginx
  
  - Source: /app/logs/*.log
    Destination: 阿里云 SLS
    Parser: json
  
  - Source: docker logs
    Destination: 阿里云 SLS
    Parser: docker
```

### 6.3 告警通知

```yaml
# 告警通知配置
AlertNotification:
  Channels:
    - Type: 阿里云短信
      Severity: [P1]
      Recipients: [运维团队]
    
    - Type: 阿里云邮件
      Severity: [P1, P2]
      Recipients: [运维团队, 开发团队]
    
    - Type: 钉钉机器人
      Severity: [P1, P2, P3]
      Webhook: https://oapi.dingtalk.com/robot/send?access_token=xxx
```

---

## 7. 安全配置

### 7.1 网络安全

```yaml
# VPC 网络架构
VPC:
  CIDR: 10.0.0.0/16
  
  Subnets:
    Public:
      CIDR: 10.0.1.0/24
      Resources: [SLB, NAT Gateway]
    
    Private-App:
      CIDR: 10.0.2.0/24
      Resources: [ECS (BFF)]
    
    Private-Data:
      CIDR: 10.0.3.0/24
      Resources: [RDS, Redis, OTS]

# 安全组规则
SecurityGroups:
  Public-SG:
    Inbound:
      - Port: 80, 443
        Source: 0.0.0.0/0
      - Port: 22
        Source: 办公网IP
    
  App-SG:
    Inbound:
      - Port: 8080
        Source: Public-SG
      - Port: 22
        Source: 办公网IP
    
  Data-SG:
    Inbound:
      - Port: 3306  # MySQL
        Source: App-SG
      - Port: 6379  # Redis
        Source: App-SG
```

### 7.2 数据安全

| 安全措施 | 实施方式 |
|----------|----------|
| **数据库加密** | RDS TDE（透明数据加密） |
| **连接加密** | SSL/TLS 连接 MySQL/Redis |
| **敏感数据加密** | AES-256 加密存储 |
| **访问控制** | RAM 角色权限管理 |
| **备份加密** | 自动备份加密存储 |

---

## 8. 实施路线图

### 8.1 Phase 1 实施计划

| 周次 | 任务 | 验收标准 |
|------|------|----------|
| W1 | 创建 Dockerfile.dev | 本地构建成功 |
| W1 | 创建 docker-compose.dev.yml | 服务启动成功 |
| W2 | 团队环境测试 | 所有成员能正常使用 |
| W2 | 文档更新 | 部署指南更新完成 |

### 8.2 Phase 2 实施计划

| 周次 | 任务 | 验收标准 |
|------|------|----------|
| W1-W2 | Dart BFF 框架搭建 | 基础 API 可用 |
| W2-W3 | 阿里云资源采购 | 资源创建完成 |
| W3-W4 | Docker 镜像构建 | CI/CD 流程打通 |
| W4-W5 | 灰度发布 | 内测环境稳定运行 |
| W5-W6 | 性能测试 | P99 < 500ms |
| W6-W7 | 监控配置 | 告警体系完善 |
| W7+ | 全量上线 | 生产环境稳定 |

---

## 9. 回滚机制

### 9.1 回滚策略

| 场景 | 回滚方式 | RTO |
|------|----------|-----|
| **BFF 服务故障** | Docker 镜像回滚到上一版本 | < 5分钟 |
| **数据库故障** | RDS 主备切换（自动） | < 30秒 |
| **Redis 故障** | Cluster 节点切换（自动） | < 30秒 |
| **配置错误** | Git revert + 重新部署 | < 10分钟 |
| **全量回滚** | 恢复到本地 SQLite 模式 | < 30分钟 |

### 9.2 回滚脚本

```bash
#!/bin/bash
# rollback.sh - BFF 服务回滚脚本

PREVIOUS_VERSION=${1:-"previous"}
REGISTRY="registry.cn-hangzhou.aliyuncs.com"
IMAGE_NAME="kline-trainer/bff-service"

echo "开始回滚到版本: $PREVIOUS_VERSION"

# 拉取指定版本镜像
docker pull $REGISTRY/$IMAGE_NAME:$PREVIOUS_VERSION

# 停止当前服务
docker-compose -f docker-compose.prod.yml down

# 修改镜像版本
sed -i "s/:latest/:$PREVIOUS_VERSION/g" docker-compose.prod.yml

# 启动服务
docker-compose -f docker-compose.prod.yml up -d

# 健康检查
sleep 10
curl -f http://localhost:8080/health

if [ $? -eq 0 ]; then
    echo "回滚成功！"
else
    echo "回滚失败，请检查日志！"
    docker-compose -f docker-compose.prod.yml logs
fi
```

---

## 10. 成本优化建议

### 10.1 资源优化

| 优化项 | 当前方案 | 优化方案 | 预估节省 |
|--------|----------|----------|----------|
| ECS 实例 | 按量付费 | 包年包月 | 30-40% |
| RDS 存储 | 100GB SSD | 按实际使用调整 | 10-20% |
| Redis 内存 | 4GB × 3 | 根据命中率调整 | 15-25% |
| CDN 流量 | 按流量付费 | 按带宽峰值付费（流量稳定后） | 20-30% |

### 10.2 弹性伸缩

```yaml
# 弹性伸缩配置
AutoScaling:
  MinSize: 2
  MaxSize: 10
  DefaultSize: 3
  
  ScalingRules:
    - Name: cpu-scale-up
      Metric: CPU使用率 > 70%
      Action: 增加 1 台 ECS
      CoolDown: 300s
    
    - Name: cpu-scale-down
      Metric: CPU使用率 < 30% 持续 10分钟
      Action: 减少 1 台 ECS
      CoolDown: 300s
```

---

## 11. 附录

### 11.1 Docker 常用命令速查

```bash
# 构建镜像
docker build -t kline-bff:latest .

# 运行容器
docker run -d -p 8080:8080 --name bff kline-bff:latest

# 查看日志
docker logs -f bff

# 进入容器
docker exec -it bff bash

# 停止容器
docker stop bff

# 删除容器
docker rm bff

# 清理镜像
docker image prune -f

# 推送镜像
docker push registry.cn-hangzhou.aliyuncs.com/kline-trainer/bff-service:latest

# Docker Compose
docker-compose up -d
docker-compose down
docker-compose logs -f
docker-compose ps
```

### 11.2 阿里云 CLI 常用命令

```bash
# 安装阿里云 CLI
pip install aliyun-python-sdk-core aliyun-python-sdk-ecs

# 配置凭证
aliyun configure

# 创建 ECS 实例
aliyun ecs CreateInstance --InstanceType ecs.c6.xlarge --ImageId centos_7_9_x64

# 查询实例状态
aliyun ecs DescribeInstances --InstanceIds '["i-xxx"]'

# 创建 RDS 实例
aliyun rds CreateDBInstance --Engine MySQL --EngineVersion 8.0 --InstanceType rds.mysql.s3.large

# 创建 Redis 实例
aliyun r-kvstore CreateInstance --InstanceClass redis.master.small.default --InstanceType Redis
```

### 11.3 相关文档链接

- [部署指南](./部署指南.md)
- [技术栈文档](./技术栈.md)
- [数据库设计](./数据库设计.md)
- [Redis集成评估与实施方案](../features/缓存模块/Redis集成评估与实施方案.md)
- [阿里云容器服务文档](https://help.aliyun.com/product/26340.html)
- [Docker 官方文档](https://docs.docker.com/)
- [Aqueduct 框架文档](https://aqueduct.io/docs/)

---

**文档版本**: v1.0  
**创建日期**: 2026-06-12  
**最后更新**: 2026-06-12  
**维护者**: 开发团队  
**下次评审**: Phase 2 启动前