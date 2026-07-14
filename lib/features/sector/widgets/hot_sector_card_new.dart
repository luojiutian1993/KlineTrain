import 'package:flutter/material.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/features/sector/widgets/rps_display.dart';
import 'package:kline_trainer/features/sector/widgets/breakout_tag.dart';

class HotSectorCardNew extends StatelessWidget {
  final HotSectorModel sector;
  final VoidCallback onTap;

  const HotSectorCardNew({
    super.key,
    required this.sector,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPositive = sector.todayReturn >= 0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        width: 160,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.shade100,
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    sector.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.fgStrong,
                    ),
                  ),
                ),
                BreakoutTag(
                  isBreakout: sector.isBreakout,
                  daysAgo: sector.breakoutDaysAgo,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${sector.stockCount}只成分股',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.fgMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${isPositive ? '+' : ''}${sector.todayReturn.toStringAsFixed(2)}%',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
              ),
            ),
            const SizedBox(height: 8),
            RpsDisplay(rpsValues: sector.rpsValues),
            const SizedBox(height: 8),
            ...sector.topStocks.take(2).map((stock) {
              final isStockPositive = stock.returnRate >= 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      stock.name,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.fgStrong,
                      ),
                    ),
                    Text(
                      '${isStockPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 11,
                        color: isStockPositive
                            ? AppTheme.upRed
                            : AppTheme.downGreen,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
