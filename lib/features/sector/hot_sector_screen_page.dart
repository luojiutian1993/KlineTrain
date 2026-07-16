import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/providers/sector_providers.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/features/sector/widgets/hot_sector_card_new.dart';
import 'package:kline_trainer/features/sector/widgets/rps_display.dart';
import 'package:kline_trainer/features/sector/widgets/breakout_tag.dart';
import 'package:kline_trainer/theme/app_theme.dart';

class HotSectorScreenPage extends ConsumerStatefulWidget {
  const HotSectorScreenPage({super.key});

  @override
  ConsumerState<HotSectorScreenPage> createState() =>
      _HotSectorScreenPageState();
}

class _HotSectorScreenPageState extends ConsumerState<HotSectorScreenPage> {
  @override
  Widget build(BuildContext context) {
    final selectedDate = ref.watch(selectedDateProvider);
    final ma200Filter = ref.watch(enableMa200FilterProvider);
    final includeConcept = ref.watch(includeConceptProvider);
    final turnGap = ref.watch(turnGapProvider);
    final selectedPeriod = ref.watch(selectedPeriodProvider);

    late final AsyncValue<HotSectorsResponse> hotSectorsAsync;
    if (selectedPeriod == 1) {
      hotSectorsAsync = ref.watch(hotSectorsApiProvider(selectedDate));
    } else {
      hotSectorsAsync =
          ref.watch(hotSectorsBatchProvider((selectedDate, selectedPeriod)));
    }

    return Scaffold(
      backgroundColor: AppTheme.bgLight,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildPeriodSelector(selectedPeriod),
          _buildFilterBar(ma200Filter, includeConcept, turnGap),
          _buildDateSelector(selectedDate),
          Expanded(
            child: hotSectorsAsync.when(
              data: (response) => _buildContent(response),
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (e, _) => _buildError(e.toString()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector(int selectedPeriod) {
    return Container(
      height: 44,
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildPeriodButton('1天', 1, selectedPeriod),
          _buildPeriodButton('3天', 3, selectedPeriod),
          _buildPeriodButton('7天', 7, selectedPeriod),
        ],
      ),
    );
  }

  Widget _buildPeriodButton(String label, int days, int selectedPeriod) {
    final isSelected = selectedPeriod == days;
    return GestureDetector(
      onTap: () {
        ref.read(selectedPeriodProvider.notifier).state = days;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.accent : Colors.grey.shade200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.fgStrong,
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: const Text(
        '热门板块筛选',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppTheme.fgStrong,
        ),
      ),
      backgroundColor: Colors.white,
      elevation: 0,
    );
  }

  Widget _buildFilterBar(bool ma200Filter, bool includeConcept, int turnGap) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Text(
                      'MA200过滤:',
                      style: TextStyle(fontSize: 13, color: AppTheme.fgStrong),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: ma200Filter,
                      onChanged: (value) {
                        ref.read(enableMa200FilterProvider.notifier).state =
                            value;
                      },
                      activeColor: AppTheme.upRed,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    const Text(
                      '包含概念:',
                      style: TextStyle(fontSize: 13, color: AppTheme.fgStrong),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: includeConcept,
                      onChanged: (value) {
                        ref.read(includeConceptProvider.notifier).state = value;
                      },
                      activeColor: AppTheme.upRed,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                '换手持仓天数:',
                style: TextStyle(fontSize: 13, color: AppTheme.fgStrong),
              ),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: turnGap,
                items: const [
                  DropdownMenuItem(value: 5, child: Text('5天')),
                  DropdownMenuItem(value: 10, child: Text('10天')),
                  DropdownMenuItem(value: 15, child: Text('15天')),
                  DropdownMenuItem(value: 20, child: Text('20天')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    ref.read(turnGapProvider.notifier).state = value;
                  }
                },
                style: const TextStyle(fontSize: 13, color: AppTheme.fgStrong),
                underline: const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelector(String selectedDate) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Text(
            '日期:',
            style: TextStyle(fontSize: 13, color: AppTheme.fgStrong),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.parse(selectedDate),
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                ref.read(selectedDateProvider.notifier).state =
                    '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.bgLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                selectedDate,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.fgStrong,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(HotSectorsResponse response) {
    if (!response.success || response.data == null) {
      return _buildError(response.error ?? '获取数据失败');
    }

    final data = response.data!;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummary(data),
        const SizedBox(height: 20),
        _buildHotSectorsCarousel(data.hotSectors),
        const SizedBox(height: 24),
        _buildExitedSectors(data.exitedSectors),
        const SizedBox(height: 24),
        _buildHotSectorsList(data.hotSectors),
      ],
    );
  }

  Widget _buildSummary(HotSectorsData data) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '分析结果概览',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.fgStrong,
                ),
              ),
              Text(
                '目标日期: ${data.targetDate}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.fgMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      data.totalSectorsAnalyzed.toString(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.fgStrong,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '分析板块数',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      data.hotSectors.length.toString(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.upRed,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '热门板块',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      data.exitedSectors.length.toString(),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.downGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '退出板块',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.fgMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHotSectorsCarousel(List<HotSectorModel> sectors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '热门板块',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.fgStrong,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: sectors.length,
            itemBuilder: (context, index) {
              final sector = sectors[index];
              return HotSectorCardNew(
                sector: sector,
                onTap: () => _showSectorDetail(sector),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildExitedSectors(List<String> exitedSectors) {
    if (exitedSectors.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '退出板块',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.fgStrong,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            spacing: 8,
            children: exitedSectors.map((name) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.downGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.downGreen,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildHotSectorsList(List<HotSectorModel> sectors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '全部热门板块列表',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.fgStrong,
          ),
        ),
        const SizedBox(height: 12),
        ...sectors.map((sector) => _buildSectorRow(sector)),
      ],
    );
  }

  Widget _buildSectorRow(HotSectorModel sector) {
    final isPositive = sector.todayReturn >= 0;

    return GestureDetector(
      onTap: () => _showSectorDetail(sector),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            sector.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.fgStrong,
                            ),
                          ),
                          const SizedBox(width: 8),
                          BreakoutTag(
                            isBreakout: sector.isBreakout,
                            daysAgo: sector.breakoutDaysAgo,
                          ),
                          if (sector.occurrences != null &&
                              sector.occurrences! > 1)
                            _buildOccurrenceTag(sector.occurrences!),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${sector.stockCount}只成分股${sector.occurrences != null && sector.occurrences! > 1 ? ' | 连续${sector.occurrences}天' : ''}',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.fgMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: RpsDisplay(rpsValues: sector.rpsValues),
                ),
                Expanded(
                  flex: 1,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '${isPositive ? '+' : ''}${sector.todayReturn.toStringAsFixed(2)}%',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isPositive ? AppTheme.upRed : AppTheme.downGreen,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...sector.topStocks.take(3).map((stock) {
              final isStockPositive = stock.returnRate >= 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        stock.name,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.fgStrong,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        stock.tsCode,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.fgMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${isStockPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 12,
                            color: isStockPositive
                                ? AppTheme.upRed
                                : AppTheme.downGreen,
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
    );
  }

  void _showSectorDetail(HotSectorModel sector) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    sector.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.fgStrong,
                    ),
                  ),
                  BreakoutTag(
                    isBreakout: sector.isBreakout,
                    daysAgo: sector.breakoutDaysAgo,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '代码: ${sector.code} | 成分股: ${sector.stockCount}只',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.fgMuted,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.bgLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('今日涨幅'),
                        Text(
                          '${sector.todayReturn >= 0 ? '+' : ''}${sector.todayReturn.toStringAsFixed(2)}%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: sector.todayReturn >= 0
                                ? AppTheme.upRed
                                : AppTheme.downGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('RPS值'),
                    ),
                    const SizedBox(height: 8),
                    RpsDisplay(rpsValues: sector.rpsValues),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '领涨个股',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.fgStrong,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: sector.topStocks.length,
                  itemBuilder: (context, index) {
                    final stock = sector.topStocks[index];
                    final isPositive = stock.returnRate >= 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.grey.shade100,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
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
                                Text(
                                  stock.tsCode,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.fgMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${isPositive ? '+' : ''}${stock.returnRate.toStringAsFixed(2)}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isPositive
                                  ? AppTheme.upRed
                                  : AppTheme.downGreen,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOccurrenceTag(int occurrences) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.accent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '${occurrences}天',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: AppTheme.accent,
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            size: 48,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.fgMuted,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              ref.invalidate(hotSectorsApiProvider);
              ref.invalidate(hotSectorsBatchProvider);
            },
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }
}
