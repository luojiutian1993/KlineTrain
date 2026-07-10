import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/data/models/kline_model.dart';
import 'package:kline_trainer/theme/app_theme.dart';

class StockInfoBar extends ConsumerWidget {
  const StockInfoBar({super.key});

  /// 格式化股票代码：去除市场后缀(.XSHG/.XSHE)，保留6位数字
  /// 例如：000001.XSHG -> 000001, 000021.XSHE -> 000021
  String _formatSymbol(String symbol) {
    if (symbol.contains('.')) {
      return symbol.split('.')[0];
    }
    return symbol;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);
    final screenWidth = MediaQuery.of(context).size.width;

    final isCompact = screenWidth < 320;
    final isNarrow = screenWidth < 375;
    final fieldGap = isCompact ? 3.0 : (isNarrow ? 4.0 : 6.0);

    final currentData = state.currentKline;
    final prevClose = state.previousClose;
    final shanghaiAmplitude = state.shanghaiAmplitude;

    double basePrice;
    String priceLabel;

    if (state.phase == TrainingPhase.opening) {
      basePrice = currentData?.open ?? 0;
      priceLabel = '开';
    } else {
      basePrice = currentData?.close ?? 0;
      priceLabel = '收';
    }

    final double change = prevClose > 0 ? (basePrice - prevClose) : 0.0;
    final double changePercent =
        prevClose > 0 ? (change / prevClose * 100) : 0.0;
    final isUp = change >= 0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 3 : (isNarrow ? 4 : 6),
        vertical: isCompact ? 4 : 6,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                state.currentSymbolName.isNotEmpty
                    ? state.currentSymbolName
                    : state.currentSymbol,
                style: BattleTypography.stockName,
              ),
              SizedBox(width: isCompact ? 6 : (isNarrow ? 8 : 10)),
              Text(
                _formatSymbol(state.currentSymbol),
                style: BattleTypography.stockCode,
              ),
            ],
          ),
          SizedBox(height: isCompact ? 3 : 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPriceSection(basePrice, priceLabel, change, changePercent,
                  isUp, isCompact),
              SizedBox(width: fieldGap),
              _buildHighLowSection(currentData, state.phase, isCompact),
              SizedBox(width: fieldGap),
              _buildOpenTurnoverSection(currentData, state.phase, isCompact),
              SizedBox(width: fieldGap),
              _buildCirculationMarketSection(isCompact),
              if (!isCompact) ...[
                SizedBox(width: fieldGap),
                _buildShanghaiIndexSection(shanghaiAmplitude, isCompact),
              ],
              SizedBox(width: fieldGap),
              _buildVolumeAmountSection(currentData, state.phase, isCompact),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPriceSection(double price, String label, double change,
      double changePercent, bool isUp, bool isCompact) {
    final color = isUp ? Colors.red : Colors.green;
    final labelGap = isCompact ? 2.0 : 3.0;
    final lineGap = isCompact ? 3.0 : 4.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              price > 0 ? price.toStringAsFixed(2) : '--',
              style: BattleTypography.displayPrice.copyWith(color: color),
            ),
            SizedBox(width: labelGap),
            Text(label, style: BattleTypography.label),
          ],
        ),
        SizedBox(height: lineGap),
        Row(
          children: [
            Text(
              change != double.infinity
                  ? '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}'
                  : '--',
              style: BattleTypography.change.copyWith(color: color),
            ),
            SizedBox(width: labelGap),
            Text(
              changePercent != double.infinity
                  ? '${changePercent >= 0 ? '+' : ''}${changePercent.toStringAsFixed(2)}%'
                  : '--',
              style: BattleTypography.changePct.copyWith(color: color),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHighLowSection(
      KlineModel? currentData, TrainingPhase phase, bool isCompact) {
    final lineGap = isCompact ? 3.0 : 4.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoItem(
            '高',
            phase == TrainingPhase.opening
                ? '--'
                : (currentData?.high.toStringAsFixed(2) ?? '--'),
            isCompact),
        SizedBox(height: lineGap),
        _buildInfoItem(
            '低',
            phase == TrainingPhase.opening
                ? '--'
                : (currentData?.low.toStringAsFixed(2) ?? '--'),
            isCompact),
      ],
    );
  }

  Widget _buildOpenTurnoverSection(
      KlineModel? currentData, TrainingPhase phase, bool isCompact) {
    final lineGap = isCompact ? 3.0 : 4.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoItem(
            '开', currentData?.open.toStringAsFixed(2) ?? '--', isCompact),
        SizedBox(height: lineGap),
        _buildInfoItem(
            '换',
            phase == TrainingPhase.opening
                ? '--'
                : '${currentData?.turnoverRate?.toStringAsFixed(2) ?? '--'}%',
            isCompact),
      ],
    );
  }

  Widget _buildCirculationMarketSection(bool isCompact) {
    final lineGap = isCompact ? 3.0 : 4.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoItem('流通', '7.33亿', isCompact),
        SizedBox(height: lineGap),
        _buildInfoItem('市值', '--', isCompact),
      ],
    );
  }

  Widget _buildShanghaiIndexSection(double? amplitude, bool isCompact) {
    final color = _getShanghaiAmplitudeColor(amplitude);
    final value = amplitude != null
        ? '${amplitude >= 0 ? '' : ''}${amplitude.toStringAsFixed(2)}%'
        : '--';
    final labelGap = isCompact ? 2.0 : 3.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('上证', style: BattleTypography.label),
            SizedBox(width: labelGap),
            Text(
              value,
              style: BattleTypography.dataSm.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Color _getShanghaiAmplitudeColor(double? amplitude) {
    if (amplitude == null) {
      return AppTheme.muted;
    }
    if (amplitude > 0) {
      return Colors.red;
    } else if (amplitude < 0) {
      return Colors.green;
    } else {
      return Colors.grey;
    }
  }

  Widget _buildVolumeAmountSection(
      KlineModel? currentData, TrainingPhase phase, bool isCompact) {
    final lineGap = isCompact ? 3.0 : 4.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoItem(
            '量',
            phase == TrainingPhase.opening
                ? '--'
                : (currentData != null
                    ? _formatVolume(currentData.volume)
                    : '--'),
            isCompact),
        SizedBox(height: lineGap),
        _buildInfoItem(
            '额',
            phase == TrainingPhase.opening
                ? '--'
                : (currentData != null
                    ? _formatAmount(currentData.amount ?? 0)
                    : '--'),
            isCompact),
      ],
    );
  }

  Widget _buildInfoItem(String label, String value, bool isCompact) {
    final gap = isCompact ? 2.0 : 3.0;

    return Row(
      children: [
        Text(label, style: BattleTypography.label),
        SizedBox(width: gap),
        Text(value, style: BattleTypography.dataSm),
      ],
    );
  }

  String _formatVolume(double volume) {
    if (volume >= 100000000) {
      return '${(volume / 100000000).toStringAsFixed(2)}亿';
    } else if (volume >= 10000) {
      return '${(volume / 10000).toStringAsFixed(2)}万';
    }
    return volume.toStringAsFixed(0);
  }

  String _formatAmount(double amount) {
    if (amount >= 100000000) {
      return '${(amount / 100000000).toStringAsFixed(2)}亿';
    } else if (amount >= 10000) {
      return '${(amount / 10000).toStringAsFixed(2)}万';
    }
    return amount.toStringAsFixed(2);
  }
}
