import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/providers/sector_providers.dart';
import 'package:kline_trainer/data/services/sector_service.dart';
import 'package:kline_trainer/features/sector/widgets/hot_stock_widgets.dart';

/// 板块详情页
class SectorDetailPage extends ConsumerWidget {
  final SectorService sector;

  const SectorDetailPage({
    super.key,
    required this.sector,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(sectorPeriodProvider);
    final periodType = selectedPeriod.value;
    final returnRate = sector.getReturnByPeriod(periodType) ?? 0;
    final isPositive = returnRate >= 0;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: Text(
          sector.sectorName,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppTheme.fgStrong,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.fgStrong),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(color: Colors.grey.shade200, height: 0.5),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 板块概览
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // 板块图标
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        sector.sectorName.isNotEmpty
                            ? sector.sectorName[0]
                            : '?',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 板块名称
                  Text(
                    sector.sectorName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.fgStrong,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 成分股数量
                  Text(
                    '${sector.stockCount}只成分股',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.fgMuted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 周期涨幅
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isPositive
                          ? AppTheme.upRed.withOpacity(0.1)
                          : AppTheme.downGreen.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _getPeriodLabel(periodType),
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.fgMuted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${isPositive ? '+' : ''}${returnRate.toStringAsFixed(2)}%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: isPositive
                                ? AppTheme.upRed
                                : AppTheme.downGreen,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isPositive
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          size: 20,
                          color: isPositive
                              ? AppTheme.upRed
                              : AppTheme.downGreen,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // 成分股列表
            Container(
              width: double.infinity,
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      '成分股',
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: const [
                        Expanded(
                          flex: 2,
                          child: Text(
                            '股票',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.fgMuted,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(
                            '涨跌幅',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.fgMuted,
                            ),
                          ),
                        ),
                        SizedBox(width: 50),
                      ],
                    ),
                  ),
                  ...sector.topStocks.map((stock) {
                    final isStockPositive = stock.returnRate >= 0;
                    return Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.grey.shade200,
                            width: 0.5,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stock.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.fgStrong,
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
                          Expanded(
                            flex: 1,
                            child: Text(
                              '${isStockPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(2)}%',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isStockPositive
                                    ? AppTheme.upRed
                                    : AppTheme.downGreen,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // 训练按钮
                          GestureDetector(
                            onTap: () {
                              // TODO: 跳转到实战页面
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('训练 ${stock.name}'),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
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
                  }),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // 从该板块选股按钮
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    // TODO: 跳转到实战页面，从该板块选股
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('从 ${sector.sectorName} 选股训练'),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    '从该板块选股',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  String _getPeriodLabel(String periodType) {
    switch (periodType) {
      case 'near_1m':
        return '近1月';
      case 'near_3m':
        return '近3月';
      case 'near_6m':
        return '近6月';
      case 'near_1y':
        return '近1年';
      default:
        return '近1月';
    }
  }
}
