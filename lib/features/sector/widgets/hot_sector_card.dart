import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/data/services/sector_service.dart';

/// 热门板块卡片
class HotSectorCard extends StatelessWidget {
  final SectorService sector;
  final String periodType;
  final VoidCallback onTap;

  const HotSectorCard({
    super.key,
    required this.sector,
    required this.periodType,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final returnRate = sector.getReturnByPeriod(periodType) ?? 0;
    final isPositive = returnRate >= 0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 板块图标
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.accent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    sector.sectorName.isNotEmpty
                        ? sector.sectorName[0]
                        : '?',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 板块名称
              Text(
                sector.sectorName,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.fgStrong,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // 成分股数量
              Text(
                '${sector.stockCount}只成分股',
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.fgMuted,
                ),
              ),
              const SizedBox(height: 8),
              // 涨幅
              Row(
                children: [
                  Text(
                    '${isPositive ? '+' : ''}${returnRate.toStringAsFixed(2)}%',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    isPositive ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 14,
                    color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Top 3 成分股
              if (sector.topStocks.isNotEmpty)
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: sector.topStocks.take(3).map((stock) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        stock.name,
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.fgMuted,
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 热门板块横滑列表
class HotSectorCarousel extends StatelessWidget {
  final List<SectorService> sectors;
  final String periodType;
  final Function(SectorService) onSectorTap;

  const HotSectorCarousel({
    super.key,
    required this.sectors,
    required this.periodType,
    required this.onSectorTap,
  });

  @override
  Widget build(BuildContext context) {
    if (sectors.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            '热门板块',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.fgStrong,
            ),
          ),
        ),
        SizedBox(
          height: 180,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: sectors.length,
            itemBuilder: (context, index) {
              final sector = sectors[index];
              return HotSectorCard(
                sector: sector,
                periodType: periodType,
                onTap: () => onSectorTap(sector),
              );
            },
          ),
        ),
      ],
    );
  }
}
