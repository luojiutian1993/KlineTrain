# Flutter移动端架构规范

> **文档版本**: v2.1
> **创建日期**: 2026-05-28
> **最后更新**: 2026-06-14
> **适用范围**: K线训练营App所有页面（首页、实战、我的、记录等）
> **状态**: 正式版，已在项目中验证

---

## 1. 背景与目的

### 1.1 为什么需要架构规范

**现状问题**：
- 不同页面代码风格不一致，维护困难
- 状态管理分散在各个Screen文件中，难以追踪
- 业务逻辑与UI代码混杂，单元测试困难
- 数据格式处理不统一，容易出错

**规范目标**：
- 统一代码组织方式，降低学习成本
- 明确职责划分，提升代码可维护性
- 建立可复用的开发模式，提高开发效率
- 提升代码质量，便于团队协作

### 1.2 架构演进历程

| 阶段 | 架构模式 | 代表页面 | 问题 | 解决方案 |
|------|---------|---------|------|---------|
| 初期 | StatefulWidget内聚 | 首页、老版实战页面 | 文件过大（4500+行），状态分散 | - |
| 当前 | Provider重构 | v7.0实战页面 | 最佳实践已验证 | 分层架构 + 不可变状态 |
| 未来 | 统一规范 | 所有页面 | 需要推广最佳实践 | 规范执行 + 合规检查 |

### 1.3 规范演进来源

本规范基于以下项目实践总结：

1. **BattleScreen重构实践**：从4500+行重构到400行，验证了分层架构的有效性
2. **性能优化实践**：串行改并行，30秒→5秒（6x提升）
3. **Bug修复实践**：日期格式、状态同步、空值处理等问题的系统性解决
4. **代码清理实践**：删除1500+行废弃代码，优化代码库

### 1.4 规范的适用范围

**必须遵循的页面**：
- ✅ 首页模块（HomeScreen）
- ✅ 实战模块（BattleScreen）— 已完成重构
- ✅ 我的模块（MineScreen）
- ✅ 记录页面（RecordScreen）
- ✅ 复盘页面（ReplayScreen）
- ✅ 任何新增页面

**本次不重构但需遵循规范**：
- 首页、我的、记录等现有页面保持现状
- 新功能开发时必须遵循本规范
- 后续迭代时逐步规范化现有页面

---

## 2. 分层架构

### 2.1 整体架构图

```
┌─────────────────────────────────────────────────────────────────────┐
│                         UI Layer (视图层)                            │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐      │
│  │ Screen 文件     │  │ Widget 文件    │  │ Dialog 文件    │      │
│  │ (主视图容器)    │  │ (可复用组件)   │  │ (弹窗组件)     │      │
│  │ ~400行         │  │ ~100行        │  │               │      │
│  └────────────────┘  └────────────────┘  └────────────────┘      │
├─────────────────────────────────────────────────────────────────────┤
│                      Provider Layer (状态管理层)                     │
│  ┌──────────────────────────────────────────────────────────────┐   │
│  │ BattleProvider (~300行)                                       │   │
│  │ - 状态定义 (BattleState)                                     │   │
│  │ - 业务协调 (初始化、导航、交易)                                │   │
│  │ - 事件分发                                                    │   │
│  └──────────────────────────────────────────────────────────────┘   │
├─────────────────────────────────────────────────────────────────────┤
│                       Service Layer (业务逻辑层)                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐           │
│  │TrainingService│ │StockService  │  │IndicatorCache│           │
│  │ ~200行      │  │ ~150行      │  │ Service       │           │
│  └──────────────┘  └──────────────┘  └──────────────┘           │
├─────────────────────────────────────────────────────────────────────┤
│                        Data Layer (数据层)                          │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐           │
│  │ Repository   │  │ DAO          │  │ API Client   │           │
│  └──────────────┘  └──────────────┘  └──────────────┘           │
├─────────────────────────────────────────────────────────────────────┤
│                       Model Layer (数据模型层)                       │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐           │
│  │ *State      │  │ *Config      │  │ *DTO         │           │
│  └──────────────┘  └──────────────┘  └──────────────┘           │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.2 各层职责定义

| 层级 | 职责 | 包含内容 | 不应该包含 |
|------|------|---------|-----------|
| **UI Layer** | 视图渲染、用户交互 | Widget构建、布局、动画 | 业务逻辑、状态管理 |
| **Provider Layer** | 状态管理、事件分发 | State定义、Notifier实现、状态更新 | 直接的数据访问 |
| **Service Layer** | 业务逻辑、数据转换 | 业务规则、数据组装 | UI渲染、状态管理 |
| **Data Layer** | 数据访问、持久化 | CRUD操作、网络请求 | 业务规则 |
| **Model Layer** | 数据结构定义 | 数据类、转换方法 | 业务逻辑 |

### 2.3 依赖方向

```
UI Layer → Provider Layer → Service Layer → Data Layer
     ↓           ↓             ↓
  Widget文件   状态对象      数据模型
```

**规则**：
- 上层可以依赖下层，下层不能依赖上层
- 跨层依赖通过依赖注入（Provider）实现
- 同层之间禁止直接依赖

---

## 3. 文件组织规范

### 3.1 Feature模块结构

每个功能模块应遵循以下目录结构：

```
lib/features/
└── [模块名]/
    ├── screens/
    │   └── [feature_name]_screen.dart          # 主视图文件 (~400行)
    │
    ├── providers/
    │   ├── [feature_name]_provider.dart        # 状态管理 (~300行)
    │   └── [feature_name]_provider.g.dart      # Riverpod生成
    │
    ├── services/
    │   ├── [feature_name]_service.dart         # 业务逻辑 (~200行)
    │   └── [sub_feature]_service.dart          # 子业务逻辑
    │
    ├── models/
    │   ├── [feature_name]_state.dart           # 状态模型 (~200行)
    │   └── [feature_name]_config.dart          # 配置模型 (~100行)
    │
    ├── widgets/
    │   ├── [component]_widget.dart            # 组件文件 (~150行)
    │   └── [component]_widget.dart
    │
    ├── utils/
    │   ├── [feature_name]_converter.dart       # 格式转换工具
    │   └── [feature_name]_validator.dart       # 验证工具
    │
    ├── exceptions/
    │   └── [feature_name]_exception.dart       # 异常定义
    │
    └── [feature_name].dart                     # 模块导出文件
```

### 3.2 文件命名规范

| 文件类型 | 命名格式 | 示例 |
|---------|---------|------|
| Screen文件 | `*_screen.dart` | `home_screen.dart` |
| Provider文件 | `*_provider.dart` | `battle_provider.dart` |
| Service文件 | `*_service.dart` | `stock_service.dart` |
| State文件 | `*_state.dart` | `battle_state.dart` |
| Widget文件 | `*_widget.dart` | `stock_info_bar.dart` |
| 配置文件 | `*_config.dart` | `battle_config.dart` |
| 工具类 | `*_util.dart` | `date_converter.dart` |
| 异常类 | `*_exception.dart` | `battle_exception.dart` |
| DAO文件 | `*_dao.dart` | `kline_dao.dart` |
| Repository文件 | `*_repository.dart` | `kline_repository.dart` |

### 3.3 文件行数限制

| 文件类型 | 最大行数 | 说明 |
|---------|---------|------|
| Screen文件 | 400行 | 包含build()和简单回调 |
| Provider文件 | 300行 | 包含Notifier实现 |
| Service文件 | 300行 | 业务逻辑 |
| State文件 | 200行 | 不可变状态类 |
| Widget文件 | 150行 | 单一职责组件 |
| Config文件 | 100行 | 常量定义 |
| DAO文件 | 500行 | 数据访问对象（可超限） |

**超限处理**：
1. 检查是否违反单一职责原则
2. 拆分过大的Widget或Service
3. 抽取可复用的工具方法

### 3.4 重构后废弃文件清理规范 ⚠️

**重要**：每次重构后必须立即清理废弃文件，避免死代码积累。

```
重构前检查清单：
□ 确认废弃文件无任何导入引用（使用 grep 验证）
□ 创建Git备份分支
□ 删除废弃文件
□ 清理导出文件（export 语句）
□ 运行 flutter analyze 验证
□ 运行功能测试验证
```

---

## 4. 状态管理规范

### 4.1 状态管理模式

**选择 Riverpod 的理由**（已验证）：
- 与项目现有架构一致（实战页面已验证）
- 状态集中管理，便于调试
- 支持依赖注入
- 编译时安全性（riverpod_annotation）
- 避免Provider职责重叠导致的状态不同步

### 4.2 状态模型设计

```dart
// models/[feature]_state.dart

class [Feature]State {
  // 配置数据（初始化后不变）
  final String configValue;
  final int maxRetries;

  // 业务数据（会变化）
  final List<Item> items;
  final int currentIndex;

  // UI状态
  final bool isLoading;
  final String? errorMessage;
  final bool isSuccess;

  // 计算属性
  bool get hasData => items.isNotEmpty;
  Item? get currentItem => hasData ? items[currentIndex] : null;

  const [Feature]State({
    this.configValue = 'default',
    this.maxRetries = 3,
    this.items = const [],
    this.currentIndex = 0,
    this.isLoading = false,
    this.errorMessage,
    this.isSuccess = false,
  });

  // 不可变更新：使用copyWith
  [Feature]State copyWith({
    String? configValue,
    int? maxRetries,
    List<Item>? items,
    int? currentIndex,
    bool? isLoading,
    String? errorMessage,
    bool? isSuccess,
  }) {
    return [Feature]State(
      configValue: configValue ?? this.configValue,
      maxRetries: maxRetries ?? this.maxRetries,
      items: items ?? this.items,
      currentIndex: currentIndex ?? this.currentIndex,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isSuccess: isSuccess ?? this.isSuccess,
    );
  }
}
```

### 4.3 Provider实现模式

```dart
// providers/[feature]_provider.dart

part '[feature]_provider.g.dart';

@riverpod
class [Feature] extends _$<[Feature]> {
  @override
  [Feature]State build() {
    return const [Feature]State();
  }

  // 异步初始化
  Future<void> initialize() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    try {
      final data = await _fetchData();
      state = state.copyWith(
        items: data,
        isLoading: false,
        isSuccess: true,
      );
    } catch (e, stackTrace) {
      _handleError(e, stackTrace);
    }
  }

  // 同步操作
  void updateItem(int index, Item newItem) {
    final newItems = List<Item>.from(state.items);
    newItems[index] = newItem;
    state = state.copyWith(items: newItems);
  }

  // 错误处理
  void _handleError(dynamic error, StackTrace stackTrace) {
    _logger.e('[$runtimeType] Error: $error', error, stackTrace);

    state = state.copyWith(
      isLoading: false,
      errorMessage: _getErrorMessage(error),
    );
  }

  String _getErrorMessage(dynamic error) {
    if (error is NetworkException) return '网络连接失败';
    if (error is ServerException) return '服务器错误';
    return '操作失败，请重试';
  }
}
```

### 4.4 状态更新的黄金法则

**✅ 正确做法**：
```dart
// 使用copyWith进行不可变更新
state = state.copyWith(
  items: newItems,
  currentIndex: newIndex,
);
```

**❌ 错误做法**：
```dart
// 直接修改状态（禁止）
state.items.add(newItem);
state.currentIndex = newIndex;
```

### 4.5 状态持久化策略

| 状态类型 | 存储方式 | 生命周期 | 示例 |
|---------|---------|---------|------|
| 会话状态 | Provider内存 | 当前会话 | 当前选中的Tab |
| 应用状态 | Provider + SharedPreferences | 跨会话 | 用户偏好设置 |
| 重要数据 | Provider + 数据库 | 永久 | 训练记录、用户信息 |
| 临时缓存 | Provider内存 | 页面生命周期 | 表单输入 |

### 4.6 状态管理反模式 ⚠️

**问题场景**：多个Provider处理同一业务逻辑的不同方面

**问题表现**：
```
selectionProvider  →  管理市场选择
stockFilterProvider → 管理筛选逻辑

MarketSelector 更新 selectionProvider
但筛选使用 stockFilterProvider
→ 两者不同步，导致选股结果为空
```

**解决方案**：
- 一个业务功能只对应一个Provider
- Provider之间通过共享State或事件进行协调
- 避免职责重叠

---

## 5. Widget组件规范

### 5.1 Widget分类

| 类型 | 特征 | 示例 |
|------|------|------|
| **页面级Widget** | Screen的子组件，复杂度高 | StockInfoBar, TradingPanel |
| **复用级Widget** | 可跨页面使用 | AppButton, LoadingIndicator |
| **原子级Widget** | 最小UI单元 | PriceText, TrendArrow |

### 5.2 Widget通信模式

```
Screen (ConsumerWidget)
  │
  ├── Listens to: Provider.state
  │
  ├── Consumer<Provider> (stateless wrappers)
  │   │
  │   ├── WidgetA
  │   │   └── Listens to: state.propertyA
  │   │
  │   ├── WidgetB
  │   │   └── Listens to: state.propertyB
  │   │
  │   └── WidgetC
  │       ├── onTap: notifier.action()
  │       └── Listens to: state.propertyC
  │
  └── Callback handlers (delegates to notifier)
```

### 5.3 Widget实现模板

```dart
// widgets/[component]_widget.dart

class [Component]Widget extends ConsumerWidget {
  const [Component]Widget({
    super.key,
    // 必要参数
    required this.data,
    // 可选参数
    this.onAction,
  });

  final DataType data;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 读取状态（如果需要）
    // final globalState = ref.watch(someProvider);

    // 读取Provider（如果需要修改全局状态）
    // final notifier = ref.read(someProvider.notifier);

    return Container(
      child: Column(
        children: [
          // 构建UI
          _buildHeader(),
          _buildContent(),
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Text(data.title);
  }

  Widget _buildContent() {
    return Text(data.content);
  }

  Widget _buildActions() {
    return ElevatedButton(
      onPressed: onAction,
      child: const Text('Action'),
    );
  }
}
```

### 5.4 溢出处理规范

| 场景 | 处理方案 | 代码示例 |
|------|---------|---------|
| 文字过长 | `Flexible` + `ellipsis` | `Flexible(child: Text(name, overflow: TextOverflow.ellipsis))` |
| 价格数字 | 固定宽度 + 缩放 | `FittedBox(fit: BoxFit.scaleDown, child: Text(price))` |
| 按钮文字 | `Flexible` + `FittedBox` | `Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text))))` |
| 列表项 | `Expanded` | `Expanded(child: Text(content))` |

---

## 6. Service层规范

### 6.1 Service职责

- 封装业务逻辑
- 数据格式转换
- 调用DAO/Repository
- 异常处理和日志记录

### 6.2 Service实现模板

```dart
// services/[feature]_service.dart

class [Feature]Service {
  // 依赖注入
  final DatabaseService _db;
  final [Other]Service _otherService;
  final Logger _logger = Logger();

  [Feature]Service({
    DatabaseService? db,
    [Other]Service? otherService,
  })  : _db = db ?? DatabaseService.instance,
        _otherService = otherService ?? [Other]Service();

  /// 业务方法1
  Future<Result> doSomething(param) async {
    try {
      // 1. 参数验证
      _validate(param);

      // 2. 数据准备
      final preparedData = _prepareData(param);

      // 3. 调用数据层
      final result = await _db.dao.doSomething(preparedData);

      // 4. 数据转换
      return _convertToResult(result);
    } on SpecificException catch (e) {
      // 特定异常处理
      throw [Feature]SpecificException(e.message);
    } catch (e, stackTrace) {
      // 通用异常处理
      _logger.e('[$runtimeType] doSomething failed', e, stackTrace);
      throw [Feature]ServiceException('操作失败');
    }
  }

  void _validate(Param param) {
    if (param.value == null) {
      throw ValidationException('参数不能为空');
    }
  }

  PreparedData _prepareData(Param param) {
    // 数据转换逻辑
    return PreparedData(...);
  }

  Result _convertToResult(Data data) {
    // 转换为业务结果
    return Result(...);
  }
}
```

### 6.3 日志记录规范

| 日志级别 | 使用场景 | 示例 |
|---------|---------|------|
| `d()` (Debug) | 开发调试信息 | 方法入口、变量值 |
| `i()` (Info) | 重要业务流程节点 | 初始化完成、数据加载成功 |
| `w()` (Warning) | 可恢复的异常 | 网络超时重试、数据格式异常 |
| `e()` (Error) | 需要关注的错误 | 操作失败、异常捕获 |

---

## 7. 数据格式规范

### 7.1 格式统一原则

**核心原则**：以数据库存储格式为准，前端和后端需要做好格式转换

```
数据库（数据源） → Repository/DAO → Provider/Service → UI
                     ↑ 转换        ↑ 转换
                   数据库格式    数据库格式
```

### 7.2 ORM与数据库格式一致性 ⚠️

**问题场景**：Drift ORM期望的类型与数据库实际存储格式不一致

**问题表现**：
```
Drift定义: DateTimeColumn (期望整数时间戳)
数据库存储: "2005-01-04" (字符串格式)

→ FormatException: Invalid radix-10 number (at character 1) 2005-01-04
```

**解决方案**：

```dart
// 方案1: 自定义SQL查询 + 手动转换（推荐）
class KlineDao {
  Future<List<KlineData>> getKlineDataRange(...) async {
    final results = await customSelect(
      'SELECT * FROM kline_data WHERE trade_date BETWEEN ? AND ?',
      variables: [
        Variable.withString(_dateToString(start)),
        Variable.withString(_dateToString(end)),
      ],
    ).get();

    return results.map(_buildKlineDataFromRow).toList();
  }

  String _dateToString(DateTime date) =>
      "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

  KlineData _buildKlineDataFromRow(QueryRow row) {
    return KlineData(
      date: DateTime.parse(row.read<String>('trade_date')),
      open: row.read<double>('open'),
      // ...
    );
  }
}

// 方案2: 自定义TypeConverter
// 适用于格式统一且需要大量使用的场景
class DateStringConverter extends TypeConverter<DateTime, String> {
  // ...
}
```

### 7.3 股票代码格式

```dart
// utils/symbol_converter.dart

class SymbolConverter {
  /// 数据库格式 → 前端显示格式
  static String toDisplay(String dbSymbol, String marketCode) {
    if (dbSymbol.startsWith('SH') || dbSymbol.startsWith('SZ')) {
      return dbSymbol;  // 已经是显示格式
    }
    final prefix = marketCode == 'XSHE' ? 'SZ' : 'SH';
    return '$prefix$dbSymbol';
  }

  /// 前端输入 → 数据库查询格式
  static String toDbQuery(String displaySymbol) {
    String normalized = displaySymbol;

    // 移除市场前缀 (SH, SZ)
    if (normalized.startsWith('SH') && normalized.length > 2) {
      normalized = normalized.substring(2);
    } else if (normalized.startsWith('SZ') && normalized.length > 2) {
      normalized = normalized.substring(2);
    }

    // 移除后缀 (.XSHE, .XSHG)
    if (normalized.contains('.')) {
      normalized = normalized.split('.')[0];
    }

    return normalized;
  }
}
```

### 7.4 日期时间格式

```dart
// utils/date_converter.dart

class DateConverter {
  /// 存储格式：ISO8601 (用于数据库和路由)
  static const String storageFormat = "yyyy-MM-dd'T'HH:mm:ss";

  /// 显示格式：中文年月日
  static const String displayFormat = 'yyyy-MM-dd';

  /// 短显示格式：月日
  static const String shortDisplayFormat = 'MM-dd';

  /// DateTime → 存储格式
  static String toStorage(DateTime date) {
    return date.toIso8601String();
  }

  /// 存储格式 → DateTime
  static DateTime fromStorage(String storage) {
    return DateTime.parse(storage);
  }

  /// DateTime → 显示格式
  static String toDisplay(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
```

---

## 8. 性能优化规范

### 8.1 性能问题场景与解决方案

#### 问题1: 串行遍历性能瓶颈

**问题场景**：对大量数据（如1000+标的）进行串行处理

**问题表现**：
```
处理1000个标的 → 耗时30秒 → 系统卡死
```

**解决方案**：
```dart
// ❌ 错误：串行处理
for (final symbol in allSymbols) {
  if (await check(symbol)) {
    results.add(symbol);
  }
}

// ✅ 正确：并行处理
final futures = allSymbols.map((symbol) async {
  if (await check(symbol)) return symbol;
  return null;
}).toList();

final results = await Future.wait(futures);
final validResults = results.where((s) => s != null).toList();

// 性能提升：30秒 → 5秒 (6x)
```

#### 问题2: N+1查询问题

**问题场景**：循环中重复查询相同数据

**解决方案**：
```dart
// ❌ 错误：循环中重复查询
for (final code in symbols) {
  final details = await getStockDetails(code); // N次查询
}

// ✅ 正确：预加载Map
final allDetails = await getAllStockDetails(); // 1次查询
final detailsMap = {for (var d in allDetails) d.symbol: d};

// 循环中O(1)查找
for (final code in symbols) {
  final details = detailsMap[code]; // O(1)
}
```

### 8.2 缓存策略

#### LRU缓存

```dart
class IndicatorCacheService {
  final Map<String, IndicatorData> _cache = {};
  final int maxSize = 100;

  void put(String key, IndicatorData data) {
    if (_cache.length >= maxSize) {
      // 删除最久未使用的条目
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = data;
  }

  IndicatorData? get(String key) {
    final data = _cache.remove(key);
    if (data != null) {
      _cache[key] = data; // 重新插入表示最近使用
    }
    return data;
  }
}
```

#### 预加载策略

```dart
class DataPreloader {
  /// 预加载可见区域前后的数据
  Future<void> preload(BattleState state) async {
    // 预加载左侧数据（用于左滑）
    if (state.visibleStartIndex > 10) {
      _preloadLeft(state.visibleStartIndex - 10);
    }

    // 预加载右侧数据（用于右滑）
    if (state.visibleEndIndex < state.allKlineData.length - 10) {
      _preloadRight(state.visibleEndIndex + 10);
    }
  }
}
```

### 8.3 性能基准

| 操作 | 目标时间 | 超时处理 |
|------|---------|---------|
| 页面初始化 | < 1秒 | 显示骨架屏 |
| 数据查询（<1000条） | < 2秒 | 显示加载指示器 |
| 并行处理（1000个标的） | < 10秒 | 显示进度条 |
| 指标计算 | < 500ms | 使用缓存 |

---

## 9. 错误处理规范

### 9.1 异常分类

| 异常类型 | 异常类 | 父类 | 使用场景 |
|---------|-------|------|---------|
| 验证异常 | `ValidationException` | `Exception` | 参数校验失败 |
| 网络异常 | `NetworkException` | `Exception` | 网络请求失败 |
| 服务器异常 | `ServerException` | `Exception` | 服务器返回错误 |
| 业务异常 | `*[Feature]Exception` | `Exception` | 业务规则违反 |
| 系统异常 | `SystemException` | `Exception` | 系统级错误 |

### 9.2 异常定义模板

```dart
// exceptions/[feature]_exception.dart

sealed class [Feature]Exception implements Exception {
  final String userMessage;
  final String code;
  final dynamic originalError;

  const [Feature]Exception({
    required this.userMessage,
    required this.code,
    this.originalError,
  });

  @override
  String toString() => '[Feature]Exception: $code - $userMessage';
}

class DataLoadException extends [Feature]Exception {
  const DataLoadException({super.originalError})
      : super(
          userMessage: '数据加载失败，请检查网络后重试',
          code: 'DATA_LOAD_ERROR',
        );
}
```

### 9.3 错误处理层级

```
UI 层（Widget）
    ↓ 捕获用户交互异常
Provider 层（Notifier）
    ↓ 捕获业务逻辑异常
Service 层
    ↓ 捕获数据访问异常
Repository / DAO 层
    ↓ 捕获基础设施异常
```

### 9.4 错误展示规范

| 错误类型 | 展示方式 | 持续时间 | 用户操作 |
|---------|---------|---------|---------|
| 网络错误 | Toast提示 | 3秒 | 自动消失 |
| 表单验证 | 输入框下方红色文字 | 直到修正 | 实时显示 |
| 操作失败 | Dialog弹窗 | 确认关闭 | 用户确认 |
| 严重错误 | 全屏错误页 | 直到重试 | 可重试 |

---

## 10. 代码审查清单

### 10.1 架构合规检查 ✅

- [ ] **分层架构**：是否遵循 UI → Provider → Service → Data 依赖方向
- [ ] **文件组织**：是否遵循 Feature 模块目录结构
- [ ] **文件命名**：是否符合命名规范（`*_screen.dart`、`*_provider.dart`等）
- [ ] **文件行数**：是否超过行数限制（Screen 400行、Provider 300行等）
- [ ] **职责单一**：每个文件/类是否只负责一个功能
- [ ] **跨层依赖**：是否存在违规的跨层依赖

### 10.2 状态管理合规检查 ✅

- [ ] **不可变状态**：State是否为不可变对象（final字段）
- [ ] **copyWith更新**：是否使用copyWith方法进行状态更新
- [ ] **Provider职责**：一个业务功能是否只对应一个Provider
- [ ] **状态同步**：多个Provider之间状态是否保持同步
- [ ] **异步处理**：异步操作是否正确处理Loading/Error状态
- [ ] **错误处理**：是否捕获并正确处理异常

### 10.3 数据处理合规检查 ✅

- [ ] **格式统一**：数据格式是否使用统一的Converter
- [ ] **数据库格式**：ORM与数据库格式是否一致（若不一致是否已处理）
- [ ] **空值处理**：是否为nullable字段正确处理空值
- [ ] **类型安全**：是否避免强制解包（`!`操作符）

### 10.4 性能合规检查 ✅

- [ ] **并行处理**：大量数据遍历是否使用并行处理（Future.wait）
- [ ] **查询优化**：是否存在N+1查询问题（应使用Map预加载）
- [ ] **缓存机制**：重复计算是否使用缓存
- [ ] **预加载**：是否实现了必要的预加载策略

### 10.5 代码质量合规检查 ✅

- [ ] **魔法值**：是否存在未使用常量的魔法值
- [ ] **方法长度**：方法长度是否适中（建议 < 50行）
- [ ] **异常处理**：是否处理了异常情况
- [ ] **日志记录**：是否包含必要的日志记录

### 10.6 UI规范合规检查 ✅

- [ ] **溢出处理**：文本、数字、按钮是否处理溢出
- [ ] **间距统一**：间距是否遵循规范
- [ ] **颜色使用**：涨跌颜色是否正确（红涨绿跌）
- [ ] **加载状态**：是否有适当的加载状态提示
- [ ] **错误展示**：是否有友好的错误提示

### 10.7 重构合规检查 ✅

- [ ] **废弃文件清理**：重构后是否立即删除废弃文件
- [ ] **导入检查**：删除文件前是否确认无导入引用
- [ ] **导出清理**：是否清理了导出文件中的废弃引用
- [ ] **功能验证**：重构后是否进行功能测试

---

## 11. 新功能开发流程

### 11.1 开发前准备

1. **需求分析**：明确功能需求和验收标准
2. **架构设计**：确定模块划分和文件组织
3. **技术方案**：选择技术方案和依赖库
4. **合规预检**：检查是否符合现有规范

### 11.2 开发步骤

```
1. 创建目录结构
   lib/features/[模块名]/
   ├── screens/
   ├── providers/
   ├── services/
   ├── models/
   ├── widgets/
   └── utils/

2. 实现数据模型
   models/*_state.dart
   models/*_config.dart

3. 实现Provider
   providers/*_provider.dart

4. 实现Service
   services/*_service.dart

5. 实现Widget组件
   widgets/*_widget.dart

6. 实现Screen
   screens/*_screen.dart

7. 单元测试
   测试Provider、Service逻辑

8. 集成测试
   端到端功能测试
```

### 11.3 文档输出

每个新功能应输出以下文档：
- **需求文档**：`docs/features/[模块]/[模块]需求.md`
- **技术方案**：`docs/features/[模块]/[模块]技术方案.md`
- **开发记录**：`docs/开发记录/[模块]开发记录.md`

---

## 12. 经验教训与最佳实践

### 12.1 架构演进经验

#### 经验1: 及时清理废弃代码 ⚠️

**问题**：重构过程中产生废弃代码但未及时清理

**教训**：
- 重构后应立即删除废弃文件
- 延后清理导致代码库混乱
- 后续清理需要额外验证成本

**最佳实践**：
```
重构流程：
1. 创建备份分支
2. 实施重构
3. 立即删除废弃文件 ← 重要！
4. 清理导出引用
5. 运行测试验证
```

#### 经验2: 统一Provider职责 ⚠️

**问题**：多个Provider处理同一业务逻辑导致状态不同步

**教训**：
- 一个业务功能对应一个Provider
- 避免职责重叠
- 状态变化需要明确的通知链

**最佳实践**：
```
// ❌ 错误：职责重叠
selectionProvider → 管理市场选择
stockFilterProvider → 管理筛选逻辑（但内部也有市场选择状态）

// ✅ 正确：单一职责
stockFilterProvider → 统一管理选股相关状态
selectionProvider → 只管理UI选择状态（不参与业务逻辑）
```

#### 经验3: ORM与数据库格式一致性 ⚠️

**问题**：Drift ORM期望的类型与数据库实际格式不一致

**教训**：
- 数据库字段格式应在设计阶段明确约定
- ORM模型应与数据库实际存储格式匹配
- 不一致时使用自定义查询更灵活

**最佳实践**：
```
方案1（推荐）：自定义SQL查询 + 手动转换
方案2：自定义TypeConverter
方案3：统一约定ORM与数据库格式
```

### 12.2 性能优化经验

#### 经验4: 串行改并行 ⚠️

**问题**：串行处理大量数据导致系统卡死

**教训**：
- 大数据量场景应优先考虑并行处理
- Future.wait 可以显著提升性能
- 需要注意异常处理和超时控制

**性能数据**：
```
场景：处理1000个标的
串行：30秒
并行：5秒
提升：6x
```

#### 经验5: 避免N+1查询 ⚠️

**问题**：循环中重复查询相同数据

**教训**：
- 预加载 + Map查找是常见优化模式
- 减少数据库查询次数
- 需要权衡内存占用

**最佳实践**：
```
// 预加载 + Map查找
final allData = await fetchAllData();
final dataMap = {for (var d in allData) d.id: d};

// O(1)查找
for (final id in ids) {
  process(dataMap[id]);
}
```

#### 经验6: 缓存策略 ⚠️

**问题**：重复计算导致性能下降

**教训**：
- 热点数据应使用缓存
- LRU策略可以控制内存使用
- 缓存失效需要明确策略

**最佳实践**：
```
IndicatorCacheService:
- LRU缓存（最大100个标的）
- 预加载策略
- 显式失效接口
```

### 12.3 代码质量经验

#### 经验7: 不可变状态模式 ⚠️

**问题**：可变状态导致难以追踪变化

**教训**：
- 使用final + copyWith模式
- 状态变化可追踪
- 避免副作用

**最佳实践**：
```
// 不可变State
class BattleState {
  final int dayIndex;
  final double balance;
  
  BattleState copyWith({int? dayIndex, double? balance}) {
    return BattleState(
      dayIndex: dayIndex ?? this.dayIndex,
      balance: balance ?? this.balance,
    );
  }
}
```

#### 经验8: 日志与错误处理 ⚠️

**问题**：系统卡死无日志，难以定位问题

**教训**：
- 关键路径必须有日志记录
- 异常必须被捕获并记录
- 错误信息应包含上下文

**最佳实践**：
```
try {
  await performOperation();
  _logger.i('[$runtimeType] 操作成功');
} catch (e, stackTrace) {
  _logger.e('[$runtimeType] 操作失败: $e', e, stackTrace);
  rethrow;
}
```

#### 经验9: 高频路径日志优化 ⚠️ (2026-06-14)

**问题**：日志输出影响滑动性能（实测卡顿明显）

**教训**：
- 高频路径（滑动、缩放等）禁止日志输出
- DEBUG日志仅用于开发调试
- 生产环境INFO+级别才输出

**最佳实践**：
```
// ❌ 禁止：高频路径日志
void onPanUpdate() {
  logService.debug('pan update: $dx, $dy'); // 每次滑动都输出
}

// ✅ 正确：移除高频路径日志
void onPanUpdate() {
  _updatePosition(dx, dy); // 无日志
}
```

#### 经验10: 统一缓存管理 ⚠️ (2026-06-14)

**问题**：多个缓存实现分散，策略不一致

**教训**：
- 使用UnifiedCacheManager统一管理
- 配置化设置TTL和容量
- 提供兼容层保持向后兼容

**最佳实践**：
```dart
// ✅ 推荐：使用统一缓存管理器
final cache = UnifiedCacheManager().getRegion('index_data');
await cache.set('key', data, ttl: Duration(hours: 1));

// ❌ 禁止：自行实现缓存
class MyCache {
  final Map<String, dynamic> _cache = {};
}
```

#### 经验11: 数据库查询优化 ⚠️ (2026-06-14)

**问题**：单次筛选调用getActiveSymbols多次，导致N×M次查询

**教训**：
- 批量操作使用批量查询接口
- 相同数据短期不重复查询
- 添加内存缓存减少数据库压力

**最佳实践**：
```dart
// ✅ 推荐：批量查询
final dataMap = await dao.getBatchKlineDataForDate(symbols, 'day', date);

// ❌ 禁止：循环单条查询
for (final symbol in symbols) {
  final data = await dao.getKlineDataForDate(symbol, 'day', date);
}
```

#### 经验12: 回滚机制 ⚠️ (2026-06-14)

**问题**：优化后出现问题无法快速恢复

**教训**：
- 每个优化功能添加开关控制
- 提供紧急回滚方法
- 文档和代码同步更新

**最佳实践**：
```dart
// 功能开关
StockFilterDao.enableMemoryCache(true);
StockFilterDao.enableBatchQuery(true);

// 紧急回滚
StockFilterDao.emergencyRollback();
```

---

## 13. 规范执行与合规检查

### 13.1 开发各阶段合规检查

| 阶段 | 合规检查项 | 检查方式 |
|------|-----------|---------|
| **需求分析** | 验收标准是否明确 | 文档审查 |
| **架构设计** | 是否遵循分层架构 | 代码审查 |
| **编码实现** | 是否符合规范（10.1-10.7） | 自检 + 工具检查 |
| **测试验证** | 功能是否完整、性能是否达标 | 测试报告 |
| **代码提交** | 是否通过flutter analyze | CI检查 |

### 13.2 合规检查流程

```
┌─────────────────┐
│   需求分析阶段    │
│  验收标准制定     │
└────────┬────────┘
         ↓
┌─────────────────┐
│   架构设计阶段    │
│  遵循分层架构     │
└────────┬────────┘
         ↓
┌─────────────────┐
│   编码实现阶段    │◄─────────────────┐
│  遵循代码规范     │                  │
└────────┬────────┘                  │
         ↓                           │
┌─────────────────┐                  │
│   代码自检       │                  │
│  对照检查清单     │                  │
└────────┬────────┘                  │
         ↓                           │
    ┌────┴────┐                      │
    │ 通过?   │                      │
    └────┬────┘                      │
    Yes  │  No                       │
    ↓    ↓                           │
┌────────┐  ┌─────────────────┐      │
│ 提交代码 │  │ 修复问题        │─────┘
└────────┘  └─────────────────┘
         ↓
┌─────────────────┐
│   CI检查         │
│ flutter analyze │
└────────┬────────┘
         ↓
┌─────────────────┐
│   功能测试       │
└────────┬────────┘
         ↓
┌─────────────────┐
│   合并到主分支   │
└─────────────────┘
```

### 13.3 规范更新流程

| 场景 | 更新流程 |
|------|---------|
| 新增规范 | 提出 → 评审 → 文档更新 → 执行 |
| 修改规范 | 提出 → 影响分析 → 评审 → 文档更新 → 执行 |
| 紧急修复 | 口头确认 → 临时方案 → 文档更新 |

---

## 14. 现有页面规范化计划

### 14.1 优先级排序

| 优先级 | 页面 | 原因 | 计划时间 |
|--------|------|------|---------|
| P0 | 实战页面 | 已完成重构，可作为标杆 | ✅ 已完成 |
| P1 | 首页 | 核心入口，逻辑较简单 | 待定 |
| P1 | 我的页面 | 用户中心，逻辑较简单 | 待定 |
| P2 | 记录页面 | 功能独立，便于拆分 | 待定 |
| P2 | 选股模块 | 涉及多个页面 | 待定 |

### 14.2 规范化策略

**原则**：
- 不破坏现有功能
- 逐步演进，而非一次性重构
- 每次迭代只做一件事

**策略**：
1. 新代码必须遵循本规范
2. 修改现有代码时顺手规范化
3. 定期进行代码审查和优化

---

## 附录：最佳实践示例

### A.1 实战页面（已完成重构）

```
lib/features/battle/
├── battle_screen.dart                    # ~400行
├── models/
│   ├── battle_state.dart                # ~180行
│   └── battle_config.dart               # ~50行
├── providers/
│   ├── battle_provider.dart             # ~300行
│   └── battle_provider.g.dart          # 自动生成
├── services/
│   ├── training_service.dart            # ~200行
│   ├── stock_service.dart              # ~150行
│   ├── training_config_service.dart    # 配置服务
│   └── indicator_cache_service.dart    # 指标缓存
├── widgets/
│   ├── stock_info_bar.dart             # ~100行
│   ├── trading_panel.dart              # ~100行
│   ├── kline_chart_container.dart      # 图表容器
│   ├── unified_indicator_chart.dart     # 统一指标图表
│   └── indicator_panel.dart           # 指标面板
└── exceptions/
    └── battle_exception.dart           # 异常定义
```

### A.2 性能优化示例

```dart
// 并行处理示例
Future<List<Stock>> filterStocks(List<String> symbols) async {
  final futures = symbols.map((symbol) => checkSymbol(symbol));
  final results = await Future.wait(futures);
  return results.whereType<Stock>().toList();
}

// 预加载示例
Future<Map<String, StockDetail>> preloadStockDetails() async {
  final allStocks = await stockDao.getAllStocks();
  return {for (var s in allStocks) s.symbol: s};
}
```

---

## 文档变更记录

| 日期 | 版本 | 变更内容 | 作者 |
|------|------|---------|------|
| 2026-05-28 | v1.0 | 初始版本，基于实战页面重构最佳实践 | AI助手 |
| 2026-06-01 | v2.0 | 增加经验教训章节，完善性能优化规范，更新合规检查清单 | AI助手 |

---

**文档版本**: v2.0
**创建日期**: 2026-05-28
**最后更新**: 2026-06-01
**下次审查**: 建议每月进行一次规范复审
