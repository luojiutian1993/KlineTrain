import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/trading_calculator.dart';
import 'package:kline_trainer/shared/constants/app_colors.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: const BoxDecoration(
        border:
            Border(top: BorderSide(color: AppColors.borderGray, width: 0.5)),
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
          const SizedBox(height: 3),
          // 第二行：具体数据行
          Row(
            children: [
              Expanded(
                  flex: 2, child: _DataCell(marketValue.toStringAsFixed(2))),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${dayProfit >= 0 ? '+' : ''}${dayProfit.toStringAsFixed(2)}',
                  color: dayProfit >= 0 ? Colors.red : Colors.green,
                ),
              ),
              Expanded(
                  flex: 2, child: _DataCell('${positionQuantity.toInt()}')),
              Expanded(
                  flex: 2, child: _DataCell(avgCostPrice.toStringAsFixed(2))),
              Expanded(
                  flex: 2, child: _DataCell(totalAssets.toStringAsFixed(2))),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${totalProfitLoss >= 0 ? '+' : ''}${totalProfitLoss.toStringAsFixed(2)}',
                  color: totalProfitLoss >= 0 ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          // 第三行：补充数据行
          Row(
            children: [
              const Expanded(flex: 2, child: _DataCell('--')),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${dayProfitRate >= 0 ? '+' : ''}${dayProfitRate.toStringAsFixed(2)}%',
                  color: dayProfitRate >= 0 ? Colors.red : Colors.green,
                ),
              ),
              Expanded(
                  flex: 2, child: _DataCell('${positionQuantity.toInt()}')),
              Expanded(
                  flex: 2, child: _DataCell(currentPrice.toStringAsFixed(2))),
              Expanded(
                  flex: 2,
                  child: _DataCell(availableAssets.toStringAsFixed(2))),
              Expanded(
                flex: 2,
                child: _DataCell(
                  '${totalProfitRate >= 0 ? '+' : ''}${totalProfitRate.toStringAsFixed(2)}%',
                  color: totalProfitRate >= 0 ? Colors.red : Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  final String text;

  const _HeaderCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 9, color: Colors.grey),
      textAlign: TextAlign.center,
    );
  }
}

class _DataCell extends StatelessWidget {
  final String text;
  final Color? color;

  const _DataCell(this.text, {this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10,
        color: color ?? Colors.black,
      ),
      textAlign: TextAlign.center,
    );
  }
}
