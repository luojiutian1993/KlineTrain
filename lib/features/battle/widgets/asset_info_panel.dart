import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/features/battle/trading_calculator.dart';
import 'package:kline_trainer/shared/constants/app_colors.dart';
import 'package:kline_trainer/theme/app_theme.dart';

class AssetInfoPanel extends ConsumerWidget {
  const AssetInfoPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(battleProvider);

    final currentPrice = state.currentPrice;
    final marketValue = state.marketValue;
    final totalAssets = state.totalAssets;
    final positionQuantity = state.positionQuantity;
    final positionCost = state.positionCost;
    final totalProfitLoss = state.totalProfitLoss;
    final initialBalance = state.initialBalance;

    // 计算单位平均成本
    final avgCostPrice = TradingCalculator.calculateAvgCost(
        totalPositionCost: positionCost, positionQuantity: positionQuantity);

    // 当日盈亏（基于持仓）
    final dayProfit = TradingCalculator.calculateProfit(
      positionCost: positionCost,
      positionQuantity: positionQuantity,
      currentPrice: currentPrice,
    );

    final dayProfitRate = TradingCalculator.calculateProfitRate(
      positionCost: positionCost,
      positionQuantity: positionQuantity,
      currentPrice: currentPrice,
    );

    // 总盈亏比例
    final totalProfitRate =
        initialBalance > 0 ? (totalProfitLoss / initialBalance) * 100 : 0.0;

    // 可用资产 = 总资产 - 市值
    final availableAssets = totalAssets - marketValue;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border, width: 0.5)),
      ),
      child: Column(
        children: [
          // 第一行：标题行
          const Row(
            children: [
              Expanded(flex: 2, child: _HeaderCell('市值')),
              Expanded(flex: 2, child: _HeaderCell('盈亏')),
              Expanded(flex: 2, child: _HeaderCell('持仓/可用')),
              Expanded(flex: 2, child: _HeaderCell('成本/现价')),
              Expanded(flex: 2, child: _HeaderCell('总资产/可用')),
              Expanded(flex: 2, child: _HeaderCell('总盈亏')),
            ],
          ),
          const SizedBox(height: 4),
          // 第二行：主数据行
          Row(
            children: [
              Expanded(
                  flex: 2,
                  child: _DataCell(marketValue.toStringAsFixed(2),
                      level: _Level.primary)),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${dayProfit >= 0 ? '+' : ''}${dayProfit.toStringAsFixed(2)}',
                  color: dayProfit >= 0 ? Colors.red : Colors.green,
                  level: _Level.primary,
                ),
              ),
              Expanded(
                  flex: 2,
                  child: _DataCell('${positionQuantity.toInt()}',
                      level: _Level.primary)),
              Expanded(
                  flex: 2,
                  child: _DataCell(avgCostPrice.toStringAsFixed(2),
                      level: _Level.primary)),
              Expanded(
                  flex: 2,
                  child: _DataCell(totalAssets.toStringAsFixed(2),
                      level: _Level.primary)),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${totalProfitLoss >= 0 ? '+' : ''}${totalProfitLoss.toStringAsFixed(2)}',
                  color: totalProfitLoss >= 0 ? Colors.red : Colors.green,
                  level: _Level.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // 第三行：副数据行
          Row(
            children: [
              const Expanded(
                  flex: 2, child: _DataCell('--', level: _Level.secondary)),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${dayProfitRate >= 0 ? '+' : ''}${dayProfitRate.toStringAsFixed(2)}%',
                  color: dayProfitRate >= 0 ? Colors.red : Colors.green,
                  level: _Level.secondary,
                ),
              ),
              Expanded(
                  flex: 2,
                  child: _DataCell('${positionQuantity.toInt()}',
                      level: _Level.secondary)),
              Expanded(
                  flex: 2,
                  child: _DataCell(currentPrice.toStringAsFixed(2),
                      level: _Level.secondary)),
              Expanded(
                  flex: 2,
                  child: _DataCell(availableAssets.toStringAsFixed(2),
                      level: _Level.secondary)),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${totalProfitRate >= 0 ? '+' : ''}${totalProfitRate.toStringAsFixed(2)}%',
                  color: totalProfitRate >= 0 ? Colors.red : Colors.green,
                  level: _Level.secondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _Level { primary, secondary }

class _HeaderCell extends StatelessWidget {
  final String text;

  const _HeaderCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: BattleTypography.assetHeader,
      textAlign: TextAlign.center,
    );
  }
}

class _DataCell extends StatelessWidget {
  final String text;
  final Color? color;
  final _Level level;

  const _DataCell(this.text, {this.color, this.level = _Level.primary});

  @override
  Widget build(BuildContext context) {
    final base = level == _Level.primary
        ? BattleTypography.assetPrimary
        : BattleTypography.assetSecondary;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: base.copyWith(color: color ?? AppTheme.fgStrong),
        textAlign: TextAlign.center,
        maxLines: 1,
      ),
    );
  }
}
