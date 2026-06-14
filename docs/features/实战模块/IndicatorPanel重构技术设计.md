# IndicatorPanel 重构技术设计方案

> **版本**: v2.0（统一渲染方案）
> **创建日期**: 2026-06-14
> **目标文件**: [indicator_panel.dart](file:///Users/lin/dev/KlineTrain/lib/features/battle/widgets/indicator_panel.dart)
> **当前行数**: 933行
> **目标行数**: <250行
> **状态**: 设计阶段

---

## 一、现状分析

### 1.1 核心问题：两套渲染方案并存

| 方案 | 实现方式 | 使用指标 | 文件位置 |
|------|---------|---------|---------|
| **方案A** | fl_chart库 (LineChart/BarChart) | DMI、CCI、WR、OBV、DMA、BBI | indicator_panel.dart 内部方法 |
| **方案B** | CustomPaint 自定义绘制 | 成交量、MACD、KDJ、RSI、BOLL | unified_indicator_chart.dart |

### 1.2 问题清单

| 问题类型 | 严重程度 | 问题描述 |
|---------|---------|---------|
| **渲染不一致** | 🔴 高 | 两套渲染方案导致视觉效果不一致 |
| **代码重复** | 🔴 高 | 8个指标图表构建方法结构高度相似 |
| **方法过长** | 🟡 中 | `_getIndicatorInfo` 方法约150行 |
| **性能差异** | 🟡 中 | fl_chart性能低于CustomPaint |

### 1.3 当前代码结构

```
indicator_panel.dart (933行)
├── import (11行)
├── IndicatorPanel类
│   ├── build (21行)
│   ├── _buildIndicatorSection (18行)
│   ├── _buildIndicatorHeader (37行)
│   ├── _buildIndicatorInfo (18行)
│   ├── _getIndicatorInfo (158行)           ← 需要抽离
│   ├── _buildIndicatorContent (75行)
│   ├── _buildVolumeChart (89行)            ← 重复代码
│   ├── _buildMacdChart (85行)              ← 重复代码
│   ├── _buildKdjChart (57行)               ← 重复代码
│   ├── _buildRsiChart (29行)               ← 重复代码
│   ├── _buildBollChart (67行)              ← 重复代码
│   ├── _buildDmiChart (60行)               ← 使用fl_chart
│   ├── _buildWrChart (38行)                ← 使用fl_chart
│   ├── _buildCciChart (38行)               ← 使用fl_chart
│   ├── _buildObvChart (38行)               ← 使用fl_chart
│   ├── _buildDmaChart (48行)               ← 使用fl_chart
│   └── _buildBbiChart (38行)               ← 使用fl_chart
└── _IndicatorInfoItem (数据类，8行)
```

---

## 二、重构方案

### 2.1 架构设计

```
┌─────────────────────────────────────────────────────────────────────────┐
│                      重构后架构（统一CustomPaint）                     │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                       │
│  BattleProvider (数据源，指标计算)                                     │
│         ↓                                                              │
│  IndicatorPanel (UI组件，ConsumerWidget)                               │
│         ↓                                                              │
│  unified_indicator_chart.dart (统一CustomPaint渲染)                    │
│    ├── VolumeIndicatorChart (成交量)                                  │
│    ├── MacdIndicatorChart (MACD)                                      │
│    ├── KdjIndicatorChart (KDJ)                                        │
│    ├── RsiIndicatorChart (RSI)                                        │
│    ├── BollIndicatorChart (BOLL)                                      │
│    └── LineIndicatorChart (通用折线图：DMI/CCI/WR/OBV/DMA/BBI)        │
│                                                                       │
└─────────────────────────────────────────────────────────────────────────┘
```

### 2.2 文件拆分方案

| 文件 | 职责 | 目标行数 | 状态 |
|------|------|---------|------|
| `indicator_panel.dart` | 精简后UI组件 | ~200行 | 修改 |
| `indicator_info_builder.dart` | 指标信息格式化逻辑 | ~120行 | 新增 |
| `unified_indicator_chart.dart` | 统一图表渲染组件 | 不变 | 复用 |

### 2.3 渲染方案统一策略

**核心原则**：所有指标图表统一使用 `unified_indicator_chart.dart` 中的 CustomPaint 实现。

| 指标 | 原有方案 | 重构后方案 | 组件 |
|------|---------|----------|------|
| 成交量 | 方案B | 方案B | `VolumeIndicatorChart` |
| MACD | 方案B | 方案B | `MacdIndicatorChart` |
| KDJ | 方案B | 方案B | `KdjIndicatorChart` |
| RSI | 方案B | 方案B | `RsiIndicatorChart` |
| BOLL | 方案B | 方案B | `BollIndicatorChart` |
| **DMI** | **方案A** | **方案B** | **`LineIndicatorChart`** |
| **CCI** | **方案A** | **方案B** | **`LineIndicatorChart`** |
| **WR** | **方案A** | **方案B** | **`LineIndicatorChart`** |
| **OBV** | **方案A** | **方案B** | **`LineIndicatorChart`** |
| **DMA** | **方案A** | **方案B** | **`LineIndicatorChart`** |
| **BBI** | **方案A** | **方案B** | **`LineIndicatorChart`** |

### 2.4 数据流向保障

```
state.klineTimeframe (当前周期: day/week/month/quarter/year)
        ↓
_getPeriodDisplayData() (根据周期过滤数据)
        ↓
displayKlineState (周期K线数据)
        ↓
displayMacdData / displayKdjData / displayRsiData / ...
        ↓
unified_indicator_chart 组件渲染
```

**保障机制**：重构仅涉及UI层，不改动 BattleProvider 中的指标计算逻辑，确保日周月季年数据一致性。

---

## 三、代码实现

### 3.1 精简后的 indicator_panel.dart

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/features/battle/widgets/unified_indicator_chart.dart';

class IndicatorPanel extends ConsumerWidget {
  const IndicatorPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);
    final notifier = ref.read(battleProvider.notifier);

    return Column(
      children: [
        Expanded(
          child: _IndicatorSection(
            selectedIndicator: state.selectedTopIndicator,
            onChanged: (v) => notifier.updateTopIndicator(v),
          ),
        ),
        Expanded(
          child: _IndicatorSection(
            selectedIndicator: state.selectedBottomIndicator,
            onChanged: (v) => notifier.updateBottomIndicator(v),
          ),
        ),
      ],
    );
  }
}

class _IndicatorSection extends ConsumerWidget {
  final String selectedIndicator;
  final Function(String) onChanged;

  const _IndicatorSection({
    required this.selectedIndicator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: Column(
        children: [
          _IndicatorHeader(
            indicator: selectedIndicator,
            onChanged: onChanged,
          ),
          Expanded(
            child: _IndicatorChart(indicatorType: selectedIndicator),
          ),
        ],
      ),
    );
  }
}

class _IndicatorHeader extends ConsumerWidget {
  final String indicator;
  final Function(String) onChanged;

  const _IndicatorHeader({
    required this.indicator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(battleProvider.notifier);
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          DropdownButton<String>(
            value: indicator,
            isDense: true,
            underline: const SizedBox(),
            style: BattleTypography.indicator.copyWith(color: AppTheme.fgStrong),
            items: BattleConfig.indicators.map((i) {
              return DropdownMenuItem(
                value: i,
                child: Text(i, style: BattleTypography.indicator),
              );
            }).toList(),
            onChanged: (value) => value != null ? onChanged(value) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _IndicatorInfoRow(indicatorType: indicator),
          ),
        ],
      ),
    );
  }
}

class _IndicatorInfoRow extends ConsumerWidget {
  final String indicatorType;

  const _IndicatorInfoRow({required this.indicatorType});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(battleProvider.notifier);
    final info = IndicatorInfoBuilder.build(indicatorType, notifier);
    
    return Row(
      children: info.map((item) {
        return Row(
          children: [
            Text(item.label, style: BattleTypography.indicatorInfo.copyWith(color: item.color)),
            Text(item.value, style: BattleTypography.indicatorInfo.copyWith(color: item.color)),
          ],
        );
      }).toList(),
    );
  }
}

class _IndicatorChart extends ConsumerWidget {
  final String indicatorType;

  const _IndicatorChart({required this.indicatorType});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(battleProvider.notifier);
    
    return switch (indicatorType) {
      '成交量' => VolumeIndicatorChart(volumes: notifier.displayVolumes),
      'MACD' => MacdIndicatorChart(macdData: notifier.displayMacdData),
      'KDJ' => KdjIndicatorChart(kdjData: notifier.displayKdjData),
      'RSI' => RsiIndicatorChart(rsiData: notifier.displayRsiData),
      'BOLL' => BollIndicatorChart(bollData: notifier.displayBollData),
      'DMI' => LineIndicatorChart(
          lineDataList: [
            notifier.displayDmiData.map((d) => d.plusDi).toList(),
            notifier.displayDmiData.map((d) => d.minusDi).toList(),
            notifier.displayDmiData.map((d) => d.adx).toList(),
          ],
          colors: [Colors.blue, Colors.red, Colors.green],
          minY: 0,
          maxY: 100,
        ),
      'CCI' => LineIndicatorChart(
          lineDataList: [notifier.displayCciData],
          colors: [Colors.blue],
        ),
      'WR' => LineIndicatorChart(
          lineDataList: [notifier.displayWrData],
          colors: [Colors.blue],
          minY: -100,
          maxY: 0,
        ),
      'OBV' => LineIndicatorChart(
          lineDataList: [notifier.displayObvData],
          colors: [Colors.blue],
        ),
      'DMA' => LineIndicatorChart(
          lineDataList: [
            notifier.displayDmaData.map((d) => d.dma).toList(),
            notifier.displayDmaData.map((d) => d.ama).toList(),
          ],
          colors: [Colors.blue, Colors.red],
        ),
      'BBI' => LineIndicatorChart(
          lineDataList: [notifier.displayBbiData],
          colors: [Colors.blue],
        ),
      _ => const Center(child: Text('暂无数据', style: TextStyle(fontSize: 10))),
    };
  }
}
```

### 3.2 新增 indicator_info_builder.dart

```dart
import 'package:flutter/material.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';

class IndicatorInfoItem {
  final String label;
  final String value;
  final Color color;

  IndicatorInfoItem({
    required this.label,
    this.value = '',
    this.color = Colors.black,
  });
}

class IndicatorInfoBuilder {
  static List<IndicatorInfoItem> build(String indicatorType, Battle notifier) {
    return switch (indicatorType) {
      '成交量' => _buildVolumeInfo(notifier),
      'MACD' => _buildMacdInfo(notifier),
      'KDJ' => _buildKdjInfo(notifier),
      'RSI' => _buildRsiInfo(notifier),
      'BOLL' => _buildBollInfo(notifier),
      'DMI' => _buildDmiInfo(notifier),
      'CCI' => _buildCciInfo(notifier),
      'WR' => _buildWrInfo(notifier),
      'OBV' => _buildObvInfo(notifier),
      'DMA' => _buildDmaInfo(notifier),
      'BBI' => _buildBbiInfo(notifier),
      _ => [],
    };
  }

  static List<IndicatorInfoItem> _buildVolumeInfo(Battle notifier) {
    final volumes = notifier.displayVolumes;
    final lastVolume = volumes.isNotEmpty ? volumes.last.volume.toStringAsFixed(0) : '--';
    return [IndicatorInfoItem(label: '量:', value: lastVolume)];
  }

  static List<IndicatorInfoItem> _buildMacdInfo(Battle notifier) {
    final data = notifier.displayMacdData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(12,26,9) '),
        IndicatorInfoItem(label: 'MACD:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' DIFF:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' DEA:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(12,26,9) '),
      IndicatorInfoItem(label: 'MACD:', value: last.macd.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: ' DIFF:', value: last.diff.toStringAsFixed(2), color: Colors.red),
      IndicatorInfoItem(label: ' DEA:', value: last.dea.toStringAsFixed(2), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildKdjInfo(Battle notifier) {
    final data = notifier.displayKdjData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(9,3,3) '),
        IndicatorInfoItem(label: 'K:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' D:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' J:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(9,3,3) '),
      IndicatorInfoItem(label: 'K:', value: last.k.toStringAsFixed(1), color: Colors.blue),
      IndicatorInfoItem(label: ' D:', value: last.d.toStringAsFixed(1), color: Colors.red),
      IndicatorInfoItem(label: ' J:', value: last.j.toStringAsFixed(1), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildRsiInfo(Battle notifier) {
    final data = notifier.displayRsiData;
    final lastRsi = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'RSI:', value: lastRsi, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildBollInfo(Battle notifier) {
    final data = notifier.displayBollData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(20) '),
        IndicatorInfoItem(label: '上:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: '中:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: '下:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(20) '),
      IndicatorInfoItem(label: '上:', value: last.up.toStringAsFixed(2), color: Colors.red),
      IndicatorInfoItem(label: '中:', value: last.mb.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: '下:', value: last.dn.toStringAsFixed(2), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildDmiInfo(Battle notifier) {
    final data = notifier.displayDmiData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(14) '),
        IndicatorInfoItem(label: '+DI:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' -DI:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' ADX:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: '+DI:', value: last.plusDi.toStringAsFixed(1), color: Colors.blue),
      IndicatorInfoItem(label: ' -DI:', value: last.minusDi.toStringAsFixed(1), color: Colors.red),
      IndicatorInfoItem(label: ' ADX:', value: last.adx.toStringAsFixed(1), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildCciInfo(Battle notifier) {
    final data = notifier.displayCciData;
    final lastCci = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'CCI:', value: lastCci, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildWrInfo(Battle notifier) {
    final data = notifier.displayWrData;
    final lastWr = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'WR:', value: lastWr, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildObvInfo(Battle notifier) {
    final data = notifier.displayObvData;
    final lastObv = data.isNotEmpty ? data.last.toStringAsFixed(0) : '--';
    return [IndicatorInfoItem(label: 'OBV:', value: lastObv, color: Colors.blue)];
  }

  static List<IndicatorInfoItem> _buildDmaInfo(Battle notifier) {
    final data = notifier.displayDmaData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(10,50,10) '),
        IndicatorInfoItem(label: 'DMA:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' AMA:', value: '--', color: Colors.red),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(10,50,10) '),
      IndicatorInfoItem(label: 'DMA:', value: last.dma.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: ' AMA:', value: last.ama.toStringAsFixed(2), color: Colors.red),
    ];
  }

  static List<IndicatorInfoItem> _buildBbiInfo(Battle notifier) {
    final data = notifier.displayBbiData;
    final lastBbi = data.isNotEmpty ? data.last.toStringAsFixed(2) : '--';
    return [IndicatorInfoItem(label: 'BBI:', value: lastBbi, color: Colors.blue)];
  }
}
```

---

## 四、实施步骤

| 阶段 | 任务 | 时间 | 验证方式 |
|------|------|------|---------|
| **阶段1** | 创建 indicator_info_builder.dart | 0.5天 | 代码编译检查 |
| **阶段2** | 精简 indicator_panel.dart | 0.5天 | 代码编译检查 |
| **阶段3** | 删除 fl_chart 相关内部方法 | 0.5天 | 编译+静态分析 |
| **阶段4** | 测试所有指标显示 | 0.5天 | 手动测试+截图对比 |
| **阶段5** | 性能测试与回归验证 | 0.5天 | 滑动流畅度测试 |

---

## 五、测试验证计划

### 5.1 功能测试

| 测试项 | 验证内容 | 方法 |
|--------|---------|------|
| 指标切换 | 11种指标正常切换显示 | 手动测试每个指标 |
| 多周期支持 | 日/周/月/季/年数据正确 | 切换周期验证数值 |
| 空数据处理 | 无数据时显示"暂无数据" | 模拟空数据场景 |

### 5.2 视觉一致性测试

| 指标 | 渲染组件 | 预期效果 |
|------|---------|---------|
| 成交量 | VolumeIndicatorChart | 柱状图，红涨绿跌 |
| MACD | MacdIndicatorChart | 柱状图+双线 |
| KDJ | KdjIndicatorChart | 三线（蓝/橙/紫） |
| RSI | RsiIndicatorChart | 单线，范围0-100 |
| BOLL | BollIndicatorChart | 三线（红/蓝/绿） |
| DMI | LineIndicatorChart | 三线（蓝/红/绿） |
| CCI | LineIndicatorChart | 单线，动态范围 |
| WR | LineIndicatorChart | 单线，范围-100-0 |
| OBV | LineIndicatorChart | 单线，动态范围 |
| DMA | LineIndicatorChart | 双线（蓝/红） |
| BBI | LineIndicatorChart | 单线，动态范围 |

### 5.3 性能测试

| 测试项 | 预期结果 |
|--------|---------|
| 指标切换耗时 | <100ms |
| 滑动帧率 | ≥60fps |
| 内存占用 | 无明显增长 |

---

## 六、预期收益

| 指标 | 当前 | 重构后 | 变化 |
|------|------|--------|------|
| **文件行数** | 933行 | ~200行 | -78% |
| **重复代码** | ~400行 | 0行 | -100% |
| **渲染方案** | 2套 | 1套 | 统一 |
| **可维护性** | 低 | 高 | 显著提升 |
| **性能** | 不一致 | 统一高效 | 提升 |

---

## 七、风险评估与缓解

| 风险 | 概率 | 影响 | 缓解措施 |
|------|------|------|----------|
| 功能回归 | 低 | 高 | 完整测试用例 |
| 视觉差异 | 中 | 中 | 截图对比验证 |
| 性能下降 | 低 | 中 | 使用const构造函数 |
| 新指标添加 | 低 | 低 | LineIndicatorChart易于扩展 |

---

## 八、版本历史

| 版本 | 日期 | 变更内容 | 作者 |
|------|------|---------|------|
| v1.0 | 2026-06-14 | 初始版本 | 架构师 |
| v2.0 | 2026-06-14 | **统一渲染方案到CustomPaint** | 架构师 |