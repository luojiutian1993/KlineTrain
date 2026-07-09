import 'package:flutter/material.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/data/services/sector_service.dart';

/// 板块列表行
class SectorListTile extends StatelessWidget {
  final SectorService sector;
  final String periodType;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onExpandToggle;
  final VoidCallback onTrainTap;

  const SectorListTile({
    super.key,
    required this.sector,
    required this.periodType,
    required this.isExpanded,
    required this.onTap,
    required this.onExpandToggle,
    required this.onTrainTap,
  });

  @override
  Widget build(BuildContext context) {
    final returnRate = sector.getReturnByPeriod(periodType) ?? 0;
    final isPositive = returnRate >= 0;

    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // 板块图标
                Container(
                  width: 36,
                  height: 36,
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
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 板块名称和成分股数量
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sector.sectorName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.fgStrong,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${sector.stockCount}只成分股',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.fgMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                // 涨幅
                Text(
                  '${isPositive ? '+' : ''}${returnRate.toStringAsFixed(2)}%',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
                  ),
                ),
                const SizedBox(width: 8),
                // 展开/收起按钮
                GestureDetector(
                  onTap: onExpandToggle,
                  child: Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppTheme.fgMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        // 展开的成分股列表
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: _buildExpandedContent(),
          crossFadeState: isExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 300),
        ),
        Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }

  Widget _buildExpandedContent() {
    return Container(
      color: Colors.grey.shade50,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          // Top 5 成分股
          ...sector.topStocks.take(5).map((stock) {
            final isStockPositive = stock.returnRate >= 0;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      stock.name,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.fgMuted,
                      ),
                    ),
                  ),
                  Text(
                    '${isStockPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(2)}%',
                    style: TextStyle(
                      fontSize: 13,
                      color: isStockPositive
                          ? AppTheme.upRed
                          : AppTheme.downGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // 训练按钮
                  GestureDetector(
                    onTap: onTrainTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '训练',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white,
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
    );
  }
}

/// 板块列表（可折叠）
class SectorListSection extends StatefulWidget {
  final List<SectorService> sectors;
  final String periodType;
  final Function(SectorService) onSectorTap;
  final Function(SectorService) onTrainTap;

  const SectorListSection({
    super.key,
    required this.sectors,
    required this.periodType,
    required this.onSectorTap,
    required this.onTrainTap,
  });

  @override
  State<SectorListSection> createState() => _SectorListSectionState();
}

class _SectorListSectionState extends State<SectorListSection> {
  int _expandedIndex = -1;

  @override
  Widget build(BuildContext context) {
    if (widget.sectors.isEmpty) {
      return const SizedBox.shrink();
    }

    // 默认展开前 5 个
    if (_expandedIndex == -1) {
      // 初始化时不展开任何
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            '全部板块',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.fgStrong,
            ),
          ),
        ),
        ...widget.sectors.asMap().entries.map((entry) {
          final index = entry.key;
          final sector = entry.value;
          return SectorListTile(
            sector: sector,
            periodType: widget.periodType,
            isExpanded: _expandedIndex == index,
            onTap: () => widget.onSectorTap(sector),
            onExpandToggle: () {
              setState(() {
                _expandedIndex = _expandedIndex == index ? -1 : index;
              });
            },
            onTrainTap: () => widget.onTrainTap(sector),
          );
        }),
      ],
    );
  }
}
