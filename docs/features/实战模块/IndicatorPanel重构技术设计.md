# IndicatorPanel 重构技术设计方案

> **版本**: v1.0
> **创建日期**: 2026-06-14
> **目标文件**: [indicator_panel.dart](file:///Users/lin/dev/KlineTrain/lib/features/battle/widgets/indicator_panel.dart)
> **当前行数**: 933行
> **目标行数**: <400行
> **状态**: 设计阶段

---

## 一、现状分析

### 1.1 问题清单

| 问题类型 | 严重程度 | 问题描述 |
|---------|---------|---------|
| **职责混乱** | 🔴 高 | UI渲染、数据获取、数据处理混在一起 |
| **重复代码** | 🔴 高 | 8个指标图表构建方法结构高度相似 |
| **方法过长** | 🟡 中 | `_getIndicatorInfo` 方法约150行 |
| **Switch语句重复** | 🟡 中 | 多处switch-case处理不同指标类型 |
| **依赖混乱** | 🟡 中 | 直接依赖BattleProvider |

### 1.2 代码结构分析

```
indicator_panel.dart (933行)
├── import (11行)
├── IndicatorPanel类
│   ├── build (21行)
│   ├── _buildIndicatorSection (18行)         ← 可复用
│   ├── _buildIndicatorHeader (37行)        ← 可复用
│   ├── _buildIndicatorInfo (18行)
│   ├── _getIndicatorInfo (158行)           ← 过长，需拆分
│   ├── _buildIndicatorContent (75行)
│   ├── _buildVolumeChart (89行)
│   ├── _buildMacdChart (85行)            ← 重复模式
│   ├── _buildKdjChart (57行)             ← 重复模式
│   ├── _buildRsiChart (29行)             ← 重复模式
│   ├── _buildBollChart (67行)            ← 重复模式
│   ├── _buildDmiChart (??行)            ← 重复模式
│   ├── _buildWrChart (??行)              ← 重复模式
│   ├── _buildCciChart (??行)            ← 重复模式
│   └── _buildVrChart (??行)              ← 重复模式
├── _IndicatorInfoItem (数据类，8行)
└── 空行和注释
```

### 1.3 重复代码模式

| 图表类型 | 代码行数 | 重复模式 |
|---------|---------|---------|
| `_buildMacdChart` | 85行 | 柱状图+折线图 |
| `_buildKdjChart` | 57行 | 3条折线 |
| `_buildRsiChart` | 29行 | 1条折线 |
| `_buildBollChart` | 67行 | 3条折线 |
| `_buildDmiChart` | ~50行 | 4条折线 |
| `_buildWrChart` | ~40行 | 1条折线 |
| `_buildCciChart` | ~40行 | 1条折线 |
| `_buildVrChart` | ~40行 | 1条折线 |

**共同模式**：
1. 数据空检查
2. 计算 minY/maxY
3. 构建 LineChart/BarChart
4. 配置图表样式

---

## 二、重构方案

### 2.1 架构设计

```
┌─────────────────────────────────────────────────────────────────────────┐
│                      重构后架构                                      │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │              IndicatorPanelViewModel                       │    │
│  │  ├── 状态管理（selectedTop/BottomIndicator）            │    │
│  │  ├── 数据获取（从Provider获取数据）                      │    │
│  │  └── 格式化（生成展示数据）                            │    │
│  └─────────────────────────────────────────────────────────┘    │
│                              ↓                                    │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │                   IndicatorPanel                           │    │
│  │  ├── 上部指标区域                                      │    │
│  │  └── 下部指标区域                                      │    │
│  └─────────────────────────────────────────────────────────┘    │
│                              ↓                                    │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │               IndicatorChartFactory                      │    │
│  │  ├── createChart(indicatorType, data)                   │    │
│  │  ├── LineChartBuilder (策略模式)                        │    │
│  │  ├── BarChartBuilder (策略模式)                        │    │
│  │  └── MixedChartBuilder (策略模式)                      │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
└─────────────────────────────────────────────────────────────────────────┘
```

### 2.2 文件拆分方案

| 新文件 | 职责 | 目标行数 |
|--------|------|---------|
| `indicator_panel.dart` | 主面板（精简后） | ~250行 |
| `indicator_view_model.dart` | ViewModel状态管理 | ~150行 |
| `indicator_chart_factory.dart` | 图表工厂 | ~200行 |
| `chart_builders.dart` | 各指标图表构建器 | ~200行 |

### 2.3 策略模式设计

```dart
// 图表构建器接口
abstract class IndicatorChartBuilder {
  Widget build(IndicatorData data);
  bool canHandle(String indicatorType);
}

// 具体构建器
class MacdChartBuilder implements IndicatorChartBuilder {
  @override
  Widget build(IndicatorData data) {
    // MACD专用图表构建逻辑
  }

  @override
  bool canHandle(String indicatorType) => indicatorType == 'MACD';
}

class LineChartBuilder implements IndicatorChartBuilder {
  // 通用折线图构建器（适用于KDJ/RSI/BOLL等）
}

// 图表工厂
class IndicatorChartFactory {
  final List<IndicatorChartBuilder> _builders;

  Widget createChart(String indicatorType, IndicatorData data) {
    for (final builder in _builders) {
      if (builder.canHandle(indicatorType)) {
        return builder.build(data);
      }
    }
    return _buildDefaultChart(data);
  }
}
```

---

## 三、实施步骤

### 3.1 阶段一：创建 ViewModel（0.5天）

**目标**：将数据获取和格式化逻辑从 Widget 分离

**创建文件**：`indicator_view_model.dart`

```dart
// indicator_view_model.dart

class IndicatorInfoItem {
  final String label;
  final String value;
  final Color color;

  IndicatorInfoItem({
    required this.label,
    required this.value,
    required this.color,
  });
}

class IndicatorPanelViewModel {
  final Battle notifier;

  IndicatorPanelViewModel(this.notifier);

  // 获取指标信息
  List<IndicatorInfoItem> getIndicatorInfo(String indicatorType) {
    switch (indicatorType) {
      case 'MACD':
        return _getMacdInfo();
      case 'KDJ':
        return _getKdjInfo();
      // ... 其他指标
    }
  }

  // 获取指标数据
  IndicatorData getIndicatorData(String indicatorType) {
    switch (indicatorType) {
      case 'MACD':
        return IndicatorData(
          type: 'MACD',
          values: notifier.displayMacdData,
        );
      // ... 其他指标
    }
  }

  // 获取支持的指标列表
  List<String> get availableIndicators => BattleConfig.indicators;
}
```

### 3.2 阶段二：创建图表工厂（0.5天）

**目标**：统一图表构建逻辑，消除重复代码

**创建文件**：`indicator_chart_factory.dart`

```dart
// indicator_chart_factory.dart

abstract class IndicatorChartBuilder {
  bool canHandle(String indicatorType);
  Widget build(IndicatorData data);
}

class LineChartBuilder implements IndicatorChartBuilder {
  final String indicatorType;
  final Color lineColor;
  final double? minY;
  final double? maxY;

  LineChartBuilder({
    required this.indicatorType,
    required this.lineColor,
    this.minY,
    this.maxY,
  });

  @override
  bool canHandle(String type) => type == indicatorType;

  @override
  Widget build(IndicatorData data) {
    return LineChart(
      LineChartData(
        // 通用折线图配置
        lineBarsData: [
          LineChartBarData(
            spots: _toSpots(data.values),
            color: lineColor,
            // ...
          ),
        ],
        minY: minY,
        maxY: maxY,
      ),
    );
  }

  List<FlSpot> _toSpots(List<double> values) {
    return values.asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();
  }
}

class IndicatorChartFactory {
  final List<IndicatorChartBuilder> _builders;

  IndicatorChartFactory()
      : _builders = [
        // MACD (柱状图+折线图)
        MacdChartBuilder(),
        // BOLL (3条线)
        LineChartBuilder(indicatorType: 'BOLL', lineColor: Colors.blue),
        LineChartBuilder(indicatorType: 'BOLL', lineColor: Colors.red),
        LineChartBuilder(indicatorType: 'BOLL', lineColor: Colors.green),
        // KDJ (3条线)
        LineChartBuilder(indicatorType: 'KDJ', lineColor: Colors.blue),
        // RSI (1条线)
        LineChartBuilder(indicatorType: 'RSI', lineColor: Colors.blue),
        // ...
      ];

  Widget createChart(String indicatorType, IndicatorData data) {
    for (final builder in _builders) {
      if (builder.canHandle(indicatorType)) {
        return builder.build(data);
      }
    }
    return _buildDefaultChart();
  }
}
```

### 3.3 阶段三：精简 IndicatorPanel（0.5天）

**目标**：将 Widget 精简为纯 UI 组件

**重构后的 IndicatorPanel**：

```dart
// indicator_panel.dart

class IndicatorPanel extends ConsumerWidget {
  const IndicatorPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);
    final viewModel = IndicatorPanelViewModel(ref.read(battleProvider.notifier));
    final chartFactory = IndicatorChartFactory();

    return Column(
      children: [
        // 上部指标区域
        _IndicatorSection(
          selectedIndicator: state.selectedTopIndicator,
          onChanged: (value) =>
              ref.read(battleProvider.notifier).updateTopIndicator(value),
          viewModel: viewModel,
          chartFactory: chartFactory,
        ),
        // 下部指标区域
        _IndicatorSection(
          selectedIndicator: state.selectedBottomIndicator,
          onChanged: (value) =>
              ref.read(battleProvider.notifier).updateBottomIndicator(value),
          viewModel: viewModel,
          chartFactory: chartFactory,
        ),
      ],
    );
  }
}

class _IndicatorSection extends StatelessWidget {
  final String selectedIndicator;
  final Function(String) onChanged;
  final IndicatorPanelViewModel viewModel;
  final IndicatorChartFactory chartFactory;

  const _IndicatorSection({
    required this.selectedIndicator,
    required this.onChanged,
    required this.viewModel,
    required this.chartFactory,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 指标选择器
        Row(
          children: [
            DropdownButton<String>(
              value: selectedIndicator,
              items: viewModel.availableIndicators.map((i) =>
                DropdownMenuItem(value: i, child: Text(i))
              ).toList(),
              onChanged: (value) => onChanged(value),
            ),
            // 指标数值信息
            Expanded(
              child: _IndicatorInfoRow(
                items: viewModel.getIndicatorInfo(selectedIndicator),
              ),
            ),
          ],
        ),
        // 指标图表
        Expanded(
          child: chartFactory.createChart(
            selectedIndicator,
            viewModel.getIndicatorData(selectedIndicator),
          ),
        ),
      ],
    );
  }
}
```

---

## 四、预期收益

| 指标 | 当前 | 重构后 | 变化 |
|------|------|--------|------|
| **文件行数** | 933行 | ~250行 | -73% |
| **图表构建重复代码** | ~400行 | 0行 | -100% |
| **可测试性** | 低 | 高 | ⬆️⬆️⬆️ |
| **可维护性** | 低 | 高 | ⬆️⬆️⬆️ |

---

## 五、风险评估

| 风险 | 概率 | 影响 | 缓解措施 |
|------|------|------|----------|
| 功能回归 | 低 | 高 | 完整测试用例 |
| 性能下降 | 低 | 中 | 使用 const 构造函数 |
| 新图表类型添加 | 中 | 低 | 策略模式易于扩展 |

---

## 六、测试计划

| 测试类型 | 测试内容 | 验证方法 |
|---------|---------|---------|
| 单元测试 | ViewModel格式化逻辑 | 对比原方法输出 |
| 单元测试 | 图表构建器 | 对比原图表样式 |
| 集成测试 | 面板完整功能 | 手动测试各指标切换 |
| 回归测试 | 所有指标显示 | 逐一验证 |

---

## 七、版本历史

| 版本 | 日期 | 变更内容 | 作者 |
|------|------|---------|------|
| v1.0 | 2026-06-14 | 初始版本 | 架构师 |
