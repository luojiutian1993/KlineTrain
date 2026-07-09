import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/providers/sector_providers.dart';
import 'package:kline_trainer/data/services/sector_service.dart';
import 'package:kline_trainer/features/sector/widgets/period_selector.dart';
import 'package:kline_trainer/features/sector/widgets/hot_sector_card.dart';
import 'package:kline_trainer/features/sector/widgets/sector_list_widgets.dart';
import 'package:kline_trainer/features/sector/widgets/hot_stock_widgets.dart';
import 'package:kline_trainer/features/sector/widgets/skeleton_widgets.dart';
import 'package:kline_trainer/features/sector/sector_detail_page.dart';

/// 板块主页
class SectorPage extends ConsumerWidget {
  const SectorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(sectorPeriodProvider);
    final periodType = selectedPeriod.value;

    // 监听周期变化，刷新数据
    final hotSectorsAsync = ref.watch(hotSectorsProvider(periodType));
    final allSectorsAsync = ref.watch(allSectorsProvider(periodType));
    final hotStocksAsync = ref.watch(hotStocksProvider(periodType));

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text(
          '板块',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppTheme.fgStrong,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(color: Colors.grey.shade200, height: 0.5),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(hotSectorsProvider(periodType));
          ref.invalidate(allSectorsProvider(periodType));
          ref.invalidate(hotStocksProvider(periodType));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 周期选择器
            const SliverToBoxAdapter(
              child: PeriodSelector(),
            ),
            // 内容
            SliverToBoxAdapter(
              child: Column(
                children: [
                  // 热门板块
                  hotSectorsAsync.when(
                    data: (sectors) => _buildHotSectors(context, ref, sectors, periodType),
                    loading: () => const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => _buildError('热门板块加载失败'),
                  ),
                  // 全部板块列表
                  allSectorsAsync.when(
                    data: (sectors) => _buildAllSectors(context, ref, sectors, periodType),
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => const SizedBox.shrink(),
                  ),
                  // 热股榜
                  hotStocksAsync.when(
                    data: (stocks) => _buildHotStocks(context, ref, stocks),
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHotSectors(
    BuildContext context,
    WidgetRef ref,
    List<SectorService> sectors,
    String periodType,
  ) {
    if (sectors.isEmpty) {
      return const SizedBox.shrink();
    }

    return HotSectorCarousel(
      sectors: sectors,
      periodType: periodType,
      onSectorTap: (sector) => _navigateToDetail(context, sector),
    );
  }

  Widget _buildAllSectors(
    BuildContext context,
    WidgetRef ref,
    List<SectorService> sectors,
    String periodType,
  ) {
    if (sectors.isEmpty) {
      return const SizedBox.shrink();
    }

    return SectorListSection(
      sectors: sectors,
      periodType: periodType,
      onSectorTap: (sector) => _navigateToDetail(context, sector),
      onTrainTap: (sector) {
        // TODO: 跳转到实战页面
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('从 ${sector.sectorName} 选股训练')),
        );
      },
    );
  }

  Widget _buildHotStocks(
    BuildContext context,
    WidgetRef ref,
    List<HotStock> stocks,
  ) {
    if (stocks.isEmpty) {
      return const SizedBox.shrink();
    }

    return HotStockList(
      stocks: stocks,
      onTrainTap: (stock) {
        // TODO: 跳转到实战页面
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('训练 ${stock.name}')),
        );
      },
    );
  }

  Widget _buildError(String message) {
    return Container(
      height: 100,
      alignment: Alignment.center,
      child: Text(
        message,
        style: TextStyle(color: Colors.grey.shade500),
      ),
    );
  }

  void _navigateToDetail(BuildContext context, SectorService sector) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SectorDetailPage(sector: sector),
      ),
    );
  }
}
