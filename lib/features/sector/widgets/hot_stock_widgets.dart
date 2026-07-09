import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/data/services/sector_service.dart';

/// 热股榜行
class HotStockRow extends StatelessWidget {
  final int rank;
  final HotStock stock;
  final VoidCallback onTrainTap;

  const HotStockRow({
    super.key,
    required this.rank,
    required this.stock,
    required this.onTrainTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = stock.returnRate >= 0;
    final isLimitUp = stock.returnRate >= 9.9;

    return Container(
      decoration: BoxDecoration(
        color: isLimitUp ? AppTheme.upRed.withOpacity(0.1) : Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade200, width: 0.5),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          // 排名
          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isLimitUp ? AppTheme.upRed : AppTheme.fgStrong,
              ),
            ),
          ),
          // 股票名称
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stock.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isLimitUp ? FontWeight.bold : FontWeight.w500,
                    color: isLimitUp ? AppTheme.upRed : AppTheme.fgStrong,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  stock.symbol,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.fgMuted,
                  ),
                ),
              ],
            ),
          ),
          // 行业
          Expanded(
            flex: 1,
            child: Text(
              stock.industry,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.fgMuted,
              ),
            ),
          ),
          // 涨幅
          SizedBox(
            width: 70,
            child: Text(
              '${isPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(2)}%',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 训练按钮
          GestureDetector(
            onTap: onTrainTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '训练',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 热股榜列表
class HotStockList extends StatelessWidget {
  final List<HotStock> stocks;
  final Function(HotStock) onTrainTap;

  const HotStockList({
    super.key,
    required this.stocks,
    required this.onTrainTap,
  });

  @override
  Widget build(BuildContext context) {
    if (stocks.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            '跨板块热股榜',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.fgStrong,
            ),
          ),
        ),
        // 表头
        Container(
          color: Colors.grey.shade100,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: const [
              SizedBox(
                width: 28,
                child: Text('排名', style: TextStyle(fontSize: 12, color: AppTheme.fgMuted)),
              ),
              Expanded(
                flex: 2,
                child: Text('股票', style: TextStyle(fontSize: 12, color: AppTheme.fgMuted)),
              ),
              Expanded(
                flex: 1,
                child: Text('行业', style: TextStyle(fontSize: 12, color: AppTheme.fgMuted)),
              ),
              SizedBox(
                width: 70,
                child: Text('涨幅', textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: AppTheme.fgMuted)),
              ),
              SizedBox(width: 50),
            ],
          ),
        ),
        ...stocks.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final stock = entry.value;
          return HotStockRow(
            rank: rank,
            stock: stock,
            onTrainTap: () => onTrainTap(stock),
          );
        }),
      ],
    );
  }
}
