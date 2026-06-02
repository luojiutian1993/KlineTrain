# 上证综指查询功能 Bug 修复文档

## 1. 问题概述

### 1.1 问题现象
在实战页面中，上证综指振幅字段始终显示为"--"占位符，无法正常显示数据。

### 1.2 问题定位时间
2026-06-02

### 1.3 问题影响范围
- 实战页面的上证综指振幅展示功能
- 所有依赖上证指数数据的计算逻辑

---

## 2. 问题根源分析

### 2.1 数据链路分析

```
数据库 (index_data)
    ↓
DatabaseService (查询字段不匹配)
    ↓
IndexDataCacheManager (Symbol格式不匹配)
    ↓
BattleProvider (shanghaiAmplitude: null)
    ↓
StockInfoBar (显示: "--")
```

### 2.2 核心问题点

| 问题类别 | 问题描述 | 严重程度 |
|---------|---------|---------|
| **表结构不匹配** | 代码定义的表结构与实际数据库表不一致 | 🔴 严重 |
| **字段映射错误** | `tradeDate` ≠ `trade_date` | 🔴 严重 |
| **Symbol格式不一致** | `000001.SH` ≠ `000001.XSHG` | 🔴 严重 |

---

## 3. 数据库模式对比分析

### 3.1 实际数据库表结构 (`index_data`)

```sql
CREATE TABLE index_data (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    symbol TEXT NOT NULL,
    market_code TEXT NOT NULL,
    index_type TEXT NOT NULL,
    period TEXT NOT NULL,
    trade_date TEXT NOT NULL,
    open REAL NOT NULL,
    close REAL NOT NULL,
    high REAL NOT NULL,
    low REAL NOT NULL,
    volume REAL,
    amount REAL,
    prev_close REAL,
    created_at TEXT DEFAULT CURRENT_TIMESTAMP
);
```

### 3.2 代码定义的表结构 (`IndexData`)

```dart
class IndexData extends Table {
  TextColumn get symbol => text()();
  TextColumn get period => text()();
  TextColumn get tradeDate => text()();  // ❌ 应为 trade_date
  RealColumn get open => real()();
  RealColumn get close => real()();
  RealColumn get high => real()();
  RealColumn get low => real()();
  RealColumn get volume => real()();
}
```

### 3.3 股票查询表结构 (`kline_data`) - 参考标准

```sql
CREATE TABLE kline_data (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    symbol TEXT NOT NULL,
    market_code TEXT NOT NULL,
    period TEXT NOT NULL DEFAULT 'day',
    trade_date TIMESTAMP NOT NULL,
    open REAL,
    close REAL,
    high REAL,
    low REAL,
    volume REAL,
    amount REAL,
    turnover_rate REAL,
    pe REAL,
    pb REAL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(symbol, period, trade_date)
);
```

### 3.4 字段映射对比表

| 实际数据库 (index_data) | 代码定义 (IndexData) | kline_data | 状态 |
|-----------------------|---------------------|------------|------|
| `id` | ❌ 缺少 | ✓ | ❌ |
| `symbol` | ✓ | ✓ | ✓ |
| `market_code` | ❌ 缺少 | ✓ | ❌ |
| `index_type` | ❌ 缺少 | - | ⚠️ |
| `period` | ✓ | ✓ | ✓ |
| `trade_date` | `tradeDate` ❌ | `tradeDate` | ❌ |
| `open` | ✓ | ✓ | ✓ |
| `close` | ✓ | ✓ | ✓ |
| `high` | ✓ | ✓ | ✓ |
| `low` | ✓ | ✓ | ✓ |
| `volume` | ✓ | ✓ | ✓ |
| `amount` | ❌ 缺少 | ✓ | ❌ |
| `prev_close` | ❌ 缺少 | - | ⚠️ |
| `created_at` | ❌ 缺少 | ✓ | ❌ |

---

## 4. Symbol格式标准化分析

### 4.1 当前状态

| 环节 | Symbol格式 | 说明 |
|------|-----------|------|
| CSV数据源 | `000001.XSHG` | 上海证券交易所 |
| 数据库存储 | `000001.XSHG` | 实际存储值 |
| 代码查询 | `000001.SH` | ❌ 格式错误 |

### 4.2 Symbol格式规范

参考股票查询功能的Symbol格式规范：
- **格式**: `{代码}.{市场代码}`
- **上海A股**: `60XXXX.XSHG` 或 `00XXXX.XSHG`
- **上证综指**: `000001.XSHG`

---

## 5. 修复方案

### 5.1 方案一：代码层适配（推荐）

**核心思路**：修改代码以匹配现有数据库结构

#### 5.1.1 修复表结构定义

**文件**: `lib/data/database/tables/index_data_table.dart`

```dart
import 'package:drift/drift.dart';

class IndexData extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get symbol => text()();
  TextColumn get marketCode => text()();
  TextColumn get indexType => text()();
  TextColumn get period => text()();
  TextColumn get tradeDate => text()();  // 保持代码字段名，Drift会自动映射为 trade_date
  RealColumn get open => real()();
  RealColumn get close => real()();
  RealColumn get high => real()();
  RealColumn get low => real()();
  RealColumn get volume => real().nullable()();
  RealColumn get amount => real().nullable()();
  RealColumn get prevClose => real().nullable()();
  TextColumn get createdAt => text().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
  
  @override
  List<Set<Column>> get uniqueKeys => [
    {symbol, period, tradeDate}
  ];
}
```

#### 5.1.2 修复数据模型

**文件**: `lib/data/models/index_model.dart`

```dart
class IndexModel {
  final String tradeDate;
  final double open;
  final double close;
  final double high;
  final double low;
  final double volume;
  final double? amount;
  final double? prevClose;
  final String symbol;
  final String period;
  final String marketCode;
  final String indexType;

  IndexModel({
    required this.tradeDate,
    required this.open,
    required this.close,
    required this.high,
    required this.low,
    required this.volume,
    this.amount,
    this.prevClose,
    required this.symbol,
    required this.period,
    required this.marketCode,
    required this.indexType,
  });

  factory IndexModel.fromJson(Map<String, dynamic> json) {
    return IndexModel(
      tradeDate: json['trade_date'] ?? '',
      open: (json['open'] ?? 0).toDouble(),
      close: (json['close'] ?? 0).toDouble(),
      high: (json['high'] ?? 0).toDouble(),
      low: (json['low'] ?? 0).toDouble(),
      volume: (json['volume'] ?? 0).toDouble(),
      amount: json['amount'] != null ? (json['amount'] as num).toDouble() : null,
      prevClose: json['prev_close'] != null ? (json['prev_close'] as num).toDouble() : null,
      symbol: json['symbol'] ?? '',
      period: json['period'] ?? 'day',
      marketCode: json['market_code'] ?? '',
      indexType: json['index_type'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'trade_date': tradeDate,
      'open': open,
      'close': close,
      'high': high,
      'low': low,
      'volume': volume,
      'amount': amount,
      'prev_close': prevClose,
      'symbol': symbol,
      'period': period,
      'market_code': marketCode,
      'index_type': indexType,
    };
  }
}
```

#### 5.1.3 修复数据库服务

**文件**: `lib/data/database/database_service.dart`

```dart
Future<IndexModel?> getIndexData(String symbol, String period, DateTime date) async {
  final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  
  final result = await (db.select(db.indexData)
        ..where((t) => 
            t.symbol.equals(symbol) & 
            t.period.equals(period) & 
            t.tradeDate.equals(dateStr)))
      .getSingleOrNull();
  
  if (result != null) {
    return IndexModel(
      symbol: result.symbol,
      period: result.period,
      tradeDate: result.tradeDate,
      open: result.open,
      close: result.close,
      high: result.high,
      low: result.low,
      volume: result.volume ?? 0,
      amount: result.amount,
      prevClose: result.prevClose,
      marketCode: result.marketCode,
      indexType: result.indexType,
    );
  }
  
  return null;
}
```

#### 5.1.4 修复Symbol格式

**文件**: `lib/data/repositories/index_data_cache_manager.dart`

```dart
Future<double?> getShanghaiIndexAmplitude(DateTime date, {String phase = 'closing'}) {
  return calculateAmplitude('000001.XSHG', date, phase: phase);
}
```

**文件**: `lib/features/battle/providers/battle_provider.dart`

```dart
final amplitude = await _indexCacheManager.calculateAmplitude(
  '000001.XSHG',  // 修改为正确格式
  currentDate,
  period: 'day',
  phase: phase == TrainingPhase.opening ? 'opening' : 'closing',
);
```

---

### 5.2 方案二：数据库层迁移

**核心思路**：修改数据库表结构以匹配代码定义

> ⚠️ **不推荐**：需要数据迁移，风险较高

```sql
ALTER TABLE index_data RENAME TO index_data_backup;

CREATE TABLE index_data (
    symbol TEXT NOT NULL,
    period TEXT NOT NULL,
    trade_date TEXT NOT NULL,
    open REAL NOT NULL,
    close REAL NOT NULL,
    high REAL NOT NULL,
    low REAL NOT NULL,
    volume REAL NOT NULL,
    PRIMARY KEY (symbol, period, trade_date)
);

INSERT INTO index_data (symbol, period, trade_date, open, close, high, low, volume)
SELECT symbol, period, trade_date, open, close, high, low, COALESCE(volume, 0) 
FROM index_data_backup;

DROP TABLE index_data_backup;
```

---

## 6. 实现验证方案

### 6.1 单元测试

```dart
void main() {
  group('IndexDataCacheManager', () {
    late IndexDataCacheManager manager;
    
    setUp(() {
      manager = IndexDataCacheManager();
    });
    
    test('calculateAmplitude should return correct value for Shanghai Index', () async {
      final date = DateTime(2025, 1, 10);
      final amplitude = await manager.calculateAmplitude(
        '000001.XSHG',
        date,
        phase: 'closing',
      );
      
      expect(amplitude, isNotNull);
      expect(amplitude, isNot(double.nan));
    });
    
    test('getShanghaiIndexAmplitude should use correct symbol format', () async {
      final date = DateTime(2025, 1, 10);
      final amplitude = await manager.getShanghaiIndexAmplitude(date);
      
      expect(amplitude, isNotNull);
    });
  });
}
```

### 6.2 集成测试

| 测试项 | 测试方法 | 预期结果 |
|-------|---------|---------|
| 数据库查询 | 查询特定日期的上证指数数据 | 返回非空结果 |
| Symbol格式 | 使用 `000001.XSHG` 查询 | 返回正确数据 |
| 字段映射 | 验证所有字段正确映射 | 所有字段非空 |
| UI展示 | 启动应用进入实战页面 | 上证综指振幅显示数值而非 "--" |

### 6.3 验证步骤

1. **数据库验证**
   ```bash
   sqlite3 stock_data.db "SELECT * FROM index_data WHERE symbol='000001.XSHG' LIMIT 1;"
   ```

2. **API验证**
   - 调用 `getIndexData('000001.XSHG', 'day', DateTime(2025, 1, 10))`
   - 验证返回值不为null

3. **UI验证**
   - 启动应用进入实战页面
   - 验证上证综指振幅字段显示具体数值

---

## 7. 文档更新

### 7.1 技术文档更新

需要更新以下文档：

1. **`docs/features/实战模块/上证综指历史数据支持_技术方案.md`**
   - 更新数据库表结构定义
   - 更新字段映射说明
   - 更新Symbol格式规范

2. **`docs/features/实战模块/上证综指历史数据支持_任务规划.md`**
   - 添加bug修复任务记录

### 7.2 Symbol格式规范文档

**新增**: `docs/specs/symbol_format_spec.md`

```markdown
# Symbol格式规范

## 1. 格式定义

```
{证券代码}.{市场代码}
```

## 2. 市场代码映射

| 市场 | 代码 | 示例 |
|------|------|------|
| 上海证券交易所 | XSHG | 000001.XSHG (上证综指) |
| 深圳证券交易所 | XSHE | 000001.XSHE (平安银行) |

## 3. 使用规范

### 3.1 数据库存储
- 必须存储完整格式：`{代码}.{市场代码}`
- 不允许存储缩写格式

### 3.2 代码查询
- 查询时必须使用完整格式
- 禁止使用缩写（如 `000001.SH`）

### 3.3 格式转换

提供统一的格式转换工具函数：

```dart
String normalizeSymbol(String symbol) {
  // 转换逻辑
}
```
```

---

## 8. 修复优先级

| 任务 | 优先级 | 说明 |
|------|-------|------|
| 修复Symbol格式 | 🔴 高 | 直接影响查询结果 |
| 修复字段映射 | 🔴 高 | 直接影响查询结果 |
| 完善表结构定义 | 🟡 中 | 影响代码健壮性 |
| 更新文档 | 🟢 低 | 技术债务 |

---

## 9. 风险评估

| 风险类型 | 风险描述 | 影响 | 缓解措施 |
|---------|---------|------|---------|
| 数据迁移风险 | 修改表结构可能导致数据丢失 | 高 | 推荐方案一（代码适配） |
| 缓存失效风险 | Symbol格式变更导致缓存失效 | 中 | 清空缓存或版本化缓存Key |
| 依赖影响风险 | 其他模块可能依赖旧格式 | 中 | 全局搜索检查依赖 |

---

## 10. 总结

上证综指字段显示为"--"的根本原因是：

1. **字段映射错误**：代码中使用 `tradeDate`，但数据库中实际字段名为 `trade_date`
2. **Symbol格式不一致**：代码使用 `000001.SH`，但数据库存储的是 `000001.XSHG`

**推荐修复方案**：采用方案一（代码层适配），修改代码以匹配现有数据库结构，避免数据迁移风险。

---

**文档版本**: v1.0  
**创建日期**: 2026-06-02  
**作者**: 开发团队