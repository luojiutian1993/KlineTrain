import 'package:flutter_test/flutter_test.dart';
import 'package:kline_trainer/features/battle/models/battle_config.dart';
import 'package:kline_trainer/features/battle/services/stock_candidate_pool_service.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';

/// CR-004 回归测试：3 段式数据加载 + 初始可见 100 根 + 去魔数
/// 验证核心常量、配置与候选池容量的预期值
void main() {
  group('CR-004 AppConstants 核心常量', () {
    test('minKlineDataDays = 483（33 预热 + 300 历史 + 150 训练）', () {
      expect(AppConstants.minKlineDataDays, equals(483));
    });

    test('defaultHistoryDays = 300', () {
      expect(AppConstants.defaultHistoryDays, equals(300));
    });

    test('defaultVisibleKlineCount = 100', () {
      expect(AppConstants.defaultVisibleKlineCount, equals(100));
    });

    test('defaultTrainingDays = 150（保持不变）', () {
      expect(AppConstants.defaultTrainingDays, equals(150));
    });
  });

  group('CR-004 BattleConfig 间接引用一致', () {
    test('BattleConfig.minKlineDataDays 引用 AppConstants', () {
      expect(BattleConfig.minKlineDataDays, equals(AppConstants.minKlineDataDays));
      expect(BattleConfig.minKlineDataDays, equals(483));
    });

    test('BattleConfig.defaultHistoryDays 引用 AppConstants', () {
      expect(BattleConfig.defaultHistoryDays, equals(AppConstants.defaultHistoryDays));
      expect(BattleConfig.defaultHistoryDays, equals(300));
    });

    test('BattleConfig.defaultVisibleKlineCount 引用 AppConstants', () {
      expect(
        BattleConfig.defaultVisibleKlineCount,
        equals(AppConstants.defaultVisibleKlineCount),
      );
      expect(BattleConfig.defaultVisibleKlineCount, equals(100));
    });
  });

  group('CR-004 StockCandidatePoolService 容量提升', () {
    test('minSize = 20（候选池容量下限）', () {
      expect(StockCandidatePoolService.minSize, equals(20));
    });

    test('thresholdSize = 10（预加载阈值）', () {
      expect(StockCandidatePoolService.thresholdSize, equals(10));
    });

    test('preloadBatchSize = 15（预加载批量）', () {
      expect(StockCandidatePoolService.preloadBatchSize, equals(15));
    });
  });
}
