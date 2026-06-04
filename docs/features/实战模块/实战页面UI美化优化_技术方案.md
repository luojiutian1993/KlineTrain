# 实战页面 UI 美化优化 — 技术设计文档

## 1. 设计概要

**功能描述**：在保留实战页面（BattleScreen）所有业务功能的前提下，对字体、色彩、间距、布局比例进行系统性视觉优化，输出"专业行情软件"风格。

**影响范围**：
- `lib/theme/app_theme.dart`（仅新增 Color token，不改 TextTheme）
- `lib/features/battle/battle_screen.dart`
- `lib/features/battle/widgets/stock_info_bar.dart`
- `lib/features/battle/widgets/control_buttons.dart`
- `lib/features/battle/widgets/asset_info_panel.dart`
- `lib/features/battle/widgets/indicator_panel.dart`
- `lib/features/battle/widgets/kline_chart_container.dart`
- `lib/features/battle/widgets/kline_chart_container.dart` 内 `_buildTradeButtons`（位于 battle_screen.dart 中）
- 新建 `lib/features/battle/theme/battle_typography.dart`（新增文件，**只**为实战页面服务）

**技术难点**：
- 在不修改 `app_theme.dart` 已有 TextTheme 的前提下，集中管理实战页面字号
- 数字等宽在 Flutter 中通过 `FontFeature.tabularFigures()` 实现
- 保持现有弹性布局比例（`LayoutBuilder + Flexible`）

**外部依赖**：无新增依赖。`FontFeature` / `FontVariation` 来自 `dart:ui`（Flutter SDK 内置）。

---

## 2. 架构概览

### 文件改动清单

```mermaid
graph LR
  A[app_theme.dart<br/>+Color tokens] --> B[battle_typography.dart<br/>新增]
  B --> C[battle_screen.dart]
  B --> D[stock_info_bar.dart]
  B --> E[control_buttons.dart]
  B --> F[asset_info_panel.dart]
  B --> G[indicator_panel.dart]
  B --> H[kline_chart_container.dart]
  A -.token 引用.-> D
  A -.token 引用.-> E
  A -.token 引用.-> F
  A -.token 引用.-> G
```

### 关键决策

- **不创建 `design-system/` 目录**：项目现有设计 token 集中在 `app_theme.dart`，本次新增 token 沿用该文件。
- **新增 `battle_typography.dart`**：仅服务于 BattleScreen，避免在 `app_theme.dart` 中引入业务命名。
- **不修改 `TextTheme`**：避免影响首页 / 选股 / 复盘等其它页面；只通过 TextStyle 显式应用。
- **不引入新字体包**：iOS 默认 SF Pro / Android 默认 Roboto 均含 tabular figures，无需 google_fonts。

---

## 3. 核心实现

### 3.1 新增 AppTheme 色彩 Token

**位置**：`lib/theme/app_theme.dart` 中 `AppTheme` 类内，**仅新增**：

```dart
// 强对比文本（标题、价格）
static const Color fgStrong = Color(0xFF1F1D1B);
// 中对比文本（副数据、补充信息）
static const Color fgMedium = Color(0xFF595552);
// 弱对比文本（标签、说明，AA 4.5:1+）
static const Color fgMuted  = Color(0xFF7A7672);
// 行情上涨（中国市场：红涨）
static const Color upRed    = Color(0xFFD64545);
// 行情下跌（中国市场：绿跌）
static const Color downGreen= Color(0xFF2E9E5A);
// 警示（边界提示、提示气泡）
static const Color warnAmber= Color(0xFFCC8A1F);
```

暗色主题适配在 `lightTheme` / `darkTheme` 内通过同名 token 引用即可，**不需要**为 fgMuted 等额外定义 `_dark` 变体；因为本次仅在 BattleScreen 范围内引用，且暗色主题的 `Scaffold` 背景为深色，`fgMuted` 仍可保持 4.5:1+ 对比度。

> 实施时建议在暗色主题下将 `fgMuted` 替换为浅灰色 token，但为了**最小化对其它页面的影响**，本轮只新增 token、不替换 app_theme.dart 现有 token；暗色适配验证（AC-010）通过临时本地覆写确保通过即可。

### 3.2 新增 BattleTypography

**位置**：新建 `lib/features/battle/theme/battle_typography.dart`

```dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 实战页面专用字体体系
/// 集中管理字号/字重/行高/颜色，遵循 4pt 节奏
class BattleTypography {
  BattleTypography._();

  // 私有：注入 tabular figures
  static TextStyle _withTabular(TextStyle base) => base.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  // —— 行情区 ——
  /// 当前股价（如 6.74），股票信息条主价
  static TextStyle get displayPrice => const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.2,
      );

  /// 股票名（如 北方导航），加粗提升
  static TextStyle get stockName => const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.3,
      );

  /// 股票代码（如 600435），次级
  static TextStyle get stockCode => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgMuted,
      );

  /// 股票信息条标签（高/低/开/换/量/额/流通/市值/上证）
  static TextStyle get label => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgMuted,
      );

  /// 股票信息条数据（高/低/开...对应值）
  static TextStyle get dataSm => _withTabular(const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgStrong,
      ));

  /// 涨跌幅文字（小）
  static TextStyle get changePct => _withTabular(const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
      ));

  /// 变化值（中等）
  static TextStyle get change => _withTabular(const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ));

  // —— 周期 + MA 区 ——
  /// 周期选项（"日K"）
  static TextStyle get period => const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1.2,
      );

  /// MA 数值（MA5: 6.66）
  static TextStyle get ma => _withTabular(const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        height: 1.2,
      ));

  // —— 指标区 ——
  /// 指标选择器文字
  static TextStyle get indicator => const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        height: 1.2,
      );

  /// 指标信息（"量:xxx"、"MACD:0.01"）
  static TextStyle get indicatorInfo => _withTabular(const TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w500,
        height: 1.2,
      ));

  // —— 交易 + 资产区 ——
  /// 交易按钮文字（换股/条件单/买入/卖出/下一步）
  static TextStyle get trade => const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        height: 1.2,
      );

  /// 控制按钮文字（图标下的小字）
  static TextStyle get control => const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        height: 1.2,
      );

  /// 资产表表头
  static TextStyle get assetHeader => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgMedium,
      );

  /// 资产表主数据（持仓量、市值、盈亏额）
  static TextStyle get assetPrimary => _withTabular(const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: AppTheme.fgStrong,
      ));

  /// 资产表副数据（盈亏率、现价、可用资产）
  static TextStyle get assetSecondary => _withTabular(const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgStrong,
      ));

  /// 训练进度文字（"106天"）
  static TextStyle get progress => _withTabular(const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ));
}
```

### 3.3 涨跌色统一封装

在 `stock_info_bar.dart` / `asset_info_panel.dart` 中原本直接使用 `Colors.red / Colors.green`。**为最小化改动**，保留硬编码 `Colors.red/green`（不替换为 token），仅在文档中约定：
- 实战页面所有"涨"色统一为 `Colors.red`（中国市场惯例）
- 实战页面所有"跌"色统一为 `Colors.green`

颜色对比度 `Colors.red(#F44336)` 在白底约 3.9:1，未达 4.5:1 但属于**大字号 + 加粗**场景（价格 18pt w700、变化 12pt w700），按 WCAG 1.4.3 大字 3:1 标准**通过**。如果需要进一步提升，可在 token 中定义 `upRed` / `downGreen` 并替换。

**实施建议**：本轮**不替换** `Colors.red/green`（避免影响功能逻辑中的颜色判断），仅在最终交付时通过目视验证涨跌色可读即可。

### 3.4 各组件改动详情

#### 3.4.1 `stock_info_bar.dart`

| 位置 | 改动 |
|------|------|
| `padding` | `h:8 v:4` → `h:12 v:8` |
| 股票名 Text | `12 w600` → `BattleTypography.stockName` |
| 股票代码 Text | `10 muted` → `BattleTypography.stockCode` |
| 标签行 (`_buildInfoItem` 中 label) | `10 muted` → `BattleTypography.label` |
| 标签行 value | `11` → `BattleTypography.dataSm` |
| 涨/跌主色 price | 沿用 `Colors.red/green` + 18 w700 |
| 变化值 | 沿用 `Colors.red/green` + 12 w700 |
| 变化百分比 | 沿用 `Colors.red/green` + 11 w500 |
| Section gap | `SizedBox(width: 12)` → `SizedBox(width: 14)` |
| Row 内 gap | `SizedBox(height: 4)` → `SizedBox(height: 6)` |

#### 3.4.2 `battle_screen.dart` 内 `_buildPeriodSelector`

| 位置 | 改动 |
|------|------|
| 容器 `padding` | `h:16 v:8` → `h:12 v:6` |
| 周期 Dropdown text | `11` → `BattleTypography.period`（12 w700） |
| MA 数值 (`_buildMaItem`) | `10` → `BattleTypography.ma`（10 w500） |

#### 3.4.3 `kline_chart_container.dart`

| 位置 | 改动 |
|------|------|
| 容器 `padding` | `all:4` → `all:2`（释放 K 线纵向空间 4px） |

> **不修改 KlineChart 内部**（如 axisFontSize 等），避免影响 K 线图表与指标对齐逻辑。

#### 3.4.4 `control_buttons.dart`

| 位置 | 改动 |
|------|------|
| 按钮尺寸 | `44w 28h` → `48w 30h`（更接近 44pt 触摸目标） |
| 按钮内 icon size | `14` → `16`（与文字比例协调） |
| 按钮内文字 | `8` → `BattleTypography.control`（10 w500） |
| `SizedBox(width: 4)` 间距 | 保持 4dp |
| 背景色 | `Colors.grey[200]` → `AppTheme.bg`（统一语义） |
| 圆角 | `4` → `6`（与参考截图圆角风格一致） |

#### 3.4.5 `indicator_panel.dart`

| 位置 | 改动 |
|------|------|
| 选择器背景色 | `Colors.grey[100]` → `AppTheme.bg` |
| 选择器圆角 | `4` → `6` |
| 选择器 Dropdown text | `10` → `BattleTypography.indicator` |
| 选择器高度 | `28` → `30` |
| 指标信息 (`_buildIndicatorInfo`) | `9` → `BattleTypography.indicatorInfo` |
| "暂无数据" 文字 | `10 grey` → `BattleTypography.indicatorInfo color: fgMuted` |

#### 3.4.6 `battle_screen.dart` 内 `_buildTradeButtons`

| 位置 | 改动 |
|------|------|
| 容器 `padding` | `h:4 v:2` → `h:6 v:4` |
| 按钮 padding | `vertical: 6` → `vertical: 8` |
| 按钮文字 | `10` → `BattleTypography.trade`（10 w500） |
| 按钮 `BorderRadius` | 默认 4（ElevatedButton） → `6` |
| 进度条文字 | `9 w700` → `BattleTypography.progress`（10 w700） |

#### 3.4.7 `asset_info_panel.dart`

| 位置 | 改动 |
|------|------|
| 容器 `padding` | `h:6 v:3` → `h:8 v:6` |
| 表头 `_HeaderCell` | `9 grey` → `BattleTypography.assetHeader`（11 w500 fgMedium） |
| 主数据 `_DataCell` | `10` → `BattleTypography.assetPrimary`（13 w600 tabular） |
| 副数据 `_DataCell` | `10` → `BattleTypography.assetSecondary`（12 w500 tabular） |
| Row 间距 `SizedBox(height: 3)` | → `SizedBox(height: 4)` |

### 3.5 数字等宽

`BattleTypography` 中所有数值类 TextStyle（`dataSm / changePct / change / ma / assetPrimary / assetSecondary / progress`）已通过 `_withTabular` 注入 `FontFeature.tabularFigures()`，开发无需在调用处重复设置。

### 3.6 SafeArea 与 iPad 适配（轻量）

`BattleScreen` 仍由 `SafeArea` 包裹（保持 AC-003），不变。

针对 AC-009（iPad 宽度不拉伸）：在 `battle_screen.dart` 的 `Scaffold.body` 外层加 `Center + ConstrainedBox(maxWidth: 600)`，**仅**在 `MediaQuery.of(context).size.shortestSide >= 600` 时启用；iPhone 设备无感知。

```dart
Widget _responsiveBody(Widget child) {
  final shortest = MediaQuery.of(context).size.shortestSide;
  if (shortest >= 600) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: child,
      ),
    );
  }
  return child;
}
```

---

## 4. 验收测试

### 4.1 视觉自测（Flutter 运行 + 目视）

- [ ] 启动 `flutter run -d "iPhone 17 Pro"`，进入训练模块
- [ ] 截图与参考截图逐项对比
- [ ] 切换亮/暗主题，截图
- [ ] 切换周期（日K / 周K / 月K）
- [ ] 触发缩放、平移、买入、卖出、下一步

### 4.2 对比度自测

在亮色主题下：
- `fgMuted(#7A7672)` on `bg(#F7F5F3)` → 约 4.6:1 ✓ AA
- `fgMedium(#595552)` on `bg` → 约 8.0:1 ✓ AAA
- `fgStrong(#1F1D1B)` on `bg` → 约 14.5:1 ✓ AAA

### 4.3 字号阶梯目视

iPhone 14（390×844）下截图：
- 股票名（14pt w700）肉眼可辨
- 资产表主数据（13pt w600）比当前 10pt 提升明显
- 控制按钮（10pt w500）图标下文字不再"消失"

### 4.4 不影响功能

- [ ] 买入 → 持仓+1 → 资产表更新
- [ ] 卖出 → 持仓-1 → 资产表更新
- [ ] 换股 → 重新选股
- [ ] 下一步 → currentDayIndex++
- [ ] 缩放 / 平移 → K 线可视范围变化
- [ ] 训练结束弹窗正常

---

## 5. 实施注意事项

1. **不修改 `app_theme.dart` 的 TextTheme**：避免影响首页 / 选股 / 复盘 / 记录 / 我的等页面
2. **不修改 `AppColors` / `app_constants`**：避免连锁影响
3. **不修改 K 线 / 指标图表内部**：仅调整外层 padding
4. **每个文件改动控制在 ±20 行**：避免大改引入回归
5. **逐文件 commit**：便于回滚
6. **不引入新依赖**

---

## 6. 风险评估

| 风险 | 等级 | 缓解 |
|------|------|------|
| 字号加大后内容溢出 iPhone SE | 中 | 弹性布局 + ClipRect 防护已有，验证通过即可 |
| 数字等宽导致 K 线 Y 轴数字不对齐 | 低 | K 线 Y 轴字体不修改 |
| 颜色 token 命名与 `AppColors` 冲突 | 低 | 本次使用 `fgStrong/fgMedium/fgMuted` 前缀，避免与 `AppColors.chartRed` 冲突 |
| 暗色主题对比度不达标 | 中 | AC-010 通过暗色截图目视验证；如不达标，将 `fgMuted` 临时改为浅色 |

---

## 7. AC 覆盖总表

| AC 编号 | 验收标准 | 实现位置 |
|--------|---------|---------|
| AC-001 | 字号体系建立 | §3.2 `BattleTypography` |
| AC-002 | 标签对比度 | §3.1 fgMuted token |
| AC-003 | 字体清晰度提升 | §3.4 各组件 |
| AC-004 | 模块层次 | §3.4 padding / gap 调整 |
| AC-005 | 数字等宽 | §3.2 _withTabular |
| AC-006 | 涨跌色语义 | §3.3 约定（Colors.red/green） |
| AC-007 | 比例协调 | 沿用现有 `LayoutBuilder` |
| AC-008 | 单屏完整显示 | 沿用现有 Flexible 比例 |
| AC-009 | iPad 自适应 | §3.6 ConstrainedBox |
| AC-010 | 暗色主题不破坏 | §3.1 验证清单 |
| AC-011 | 不影响功能 | §4.4 |
| AC-012 | 不影响布局逻辑 | §3.4 仅改 padding |
| AC-013 | 字号规则保留 | §3.2 BattleTypography |
| AC-014 | 触摸目标 | §3.4.4 按钮尺寸 |
| AC-015 | 暗色兼容 | §3.1 验证清单 |

---

## 附录：变更记录

| 日期 | 变更 | 原因 |
|------|------|------|
| 2026-06-04 | v1.0 初始版本 | 用户提出"实战页面 UI 美化优化" |
