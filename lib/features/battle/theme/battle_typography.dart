import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 实战页面专用字体体系
/// 集中管理字号/字重/行高/颜色，遵循 4pt 节奏
/// 仅服务于 BattleScreen 及其子组件
class BattleTypography {
  BattleTypography._();

  /// 注入 tabular figures（等宽数字），避免数字宽度抖动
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

  /// 股票名（如 北方导航）
  static TextStyle get stockName => const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: AppTheme.fgStrong,
      );

  /// 股票代码（如 600435），次级
  static TextStyle get stockCode => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgMuted,
      );

  /// 股票信息条标签（高/低/开/换/量/额/流通/市值/上证等）
  static TextStyle get label => const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgMuted,
      );

  /// 股票信息条数据（标签右值）
  static TextStyle get dataSm => _withTabular(const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.3,
        color: AppTheme.fgStrong,
      ));

  /// 涨跌幅百分比（小）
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
        color: AppTheme.accent,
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
