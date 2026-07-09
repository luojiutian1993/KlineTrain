import 'package:flutter/material.dart';

/// 骨架屏占位组件
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 4,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// 热门板块卡片骨架屏
class HotSectorCardSkeleton extends StatelessWidget {
  const HotSectorCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      height: 160,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(width: 40, height: 40, borderRadius: 8),
          const SizedBox(height: 10),
          const SkeletonBox(width: 80, height: 16),
          const SizedBox(height: 6),
          const SkeletonBox(width: 60, height: 12),
          const SizedBox(height: 12),
          const SkeletonBox(width: 60, height: 18),
          const SizedBox(height: 10),
          Row(
            children: [
              const SkeletonBox(width: 50, height: 20, borderRadius: 4),
              const SizedBox(width: 4),
              const SkeletonBox(width: 50, height: 20, borderRadius: 4),
              const SizedBox(width: 4),
              const SkeletonBox(width: 50, height: 20, borderRadius: 4),
            ],
          ),
        ],
      ),
    );
  }
}

/// 板块列表行骨架屏
class SectorListTileSkeleton extends StatelessWidget {
  const SectorListTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const SkeletonBox(width: 36, height: 36, borderRadius: 8),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBox(width: 80, height: 16),
                SizedBox(height: 4),
                SkeletonBox(width: 60, height: 12),
              ],
            ),
          ),
          const SkeletonBox(width: 60, height: 18),
        ],
      ),
    );
  }
}

/// 热股榜行骨架屏
class HotStockRowSkeleton extends StatelessWidget {
  const HotStockRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const SkeletonBox(width: 28, height: 16),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBox(width: 80, height: 14),
                SizedBox(height: 4),
                SkeletonBox(width: 60, height: 11),
              ],
            ),
          ),
          const Expanded(
            flex: 1,
            child: SkeletonBox(width: 40, height: 12),
          ),
          const SizedBox(width: 8),
          const SkeletonBox(width: 60, height: 16),
          const SizedBox(width: 8),
          const SkeletonBox(width: 40, height: 24, borderRadius: 4),
        ],
      ),
    );
  }
}

/// 板块页面骨架屏
class SectorSkeletonWidget extends StatelessWidget {
  const SectorSkeletonWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 周期选择器骨架
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: List.generate(5, (index) {
                return Container(
                  width: 60,
                  height: 32,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 16),
          // 热门板块骨架
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SkeletonBox(width: 80, height: 16),
          ),
          SizedBox(
            height: 170,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: 4,
              itemBuilder: (context, index) => const HotSectorCardSkeleton(),
            ),
          ),
          const SizedBox(height: 16),
          // 全部板块骨架
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SkeletonBox(width: 80, height: 16),
          ),
          ...List.generate(6, (index) => const SectorListTileSkeleton()),
          const SizedBox(height: 16),
          // 热股榜骨架
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SkeletonBox(width: 100, height: 16),
          ),
          ...List.generate(8, (index) => const HotStockRowSkeleton()),
        ],
      ),
    );
  }
}

/// 空态组件
class EmptyStateWidget extends StatelessWidget {
  final String message;
  final VoidCallback? onReset;

  const EmptyStateWidget({
    super.key,
    this.message = '暂无板块数据',
    this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.pie_chart_outline,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade500,
            ),
          ),
          if (onReset != null) ...[
            const SizedBox(height: 16),
            TextButton(
              onPressed: onReset,
              child: const Text('重置周期'),
            ),
          ],
        ],
      ),
    );
  }
}
