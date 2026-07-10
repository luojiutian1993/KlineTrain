import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/features/battle/models/battle_entry_scenario.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';
import 'package:kline_trainer/features/battle/widgets/conditional_order/conditional_order_sheet.dart';
import 'package:kline_trainer/routes/app_routes.dart';
import 'package:kline_trainer/features/battle/models/battle_state.dart';
import 'package:kline_trainer/features/battle/theme/battle_typography.dart';
import 'package:kline_trainer/features/battle/widgets/stock_info_bar.dart';
import 'package:kline_trainer/features/battle/widgets/control_buttons.dart';
import 'package:kline_trainer/features/battle/widgets/asset_info_panel.dart';
import 'package:kline_trainer/features/battle/widgets/indicator_panel.dart';
import 'package:kline_trainer/features/battle/widgets/kline_chart_container.dart';
import 'package:kline_trainer/features/battle/widgets/period_selector.dart';
import 'package:kline_trainer/features/battle/widgets/shanghai_index_toggle.dart';
import 'package:kline_trainer/features/battle/widgets/trade_amount_sheet.dart';
import 'package:kline_trainer/features/training/widgets/kline_chart.dart';
import 'package:kline_trainer/theme/app_theme.dart';
import 'package:kline_trainer/shared/constants/app_constants.dart';
import 'package:kline_trainer/shared/utils/log_service.dart';

class BattleScreen extends ConsumerStatefulWidget {
  final String? initialSymbol;
  final String? initialName;
  final String? initialMarketCode;
  final DateTime? initialTrainingStartDate;
  final bool isReplayMode;
  final int? replaySessionId;

  // 换股功能新增
  final BattleEntryMode? entryMode;
  final String? filterCondition;
  final DateTime? filterTimeRangeStart;
  final DateTime? filterTimeRangeEnd;
  final List<String>? filterSubMarkets;

  const BattleScreen({
    super.key,
    this.initialSymbol,
    this.initialName,
    this.initialMarketCode,
    this.initialTrainingStartDate,
    this.isReplayMode = false,
    this.replaySessionId,
    this.entryMode,
    this.filterCondition,
    this.filterTimeRangeStart,
    this.filterTimeRangeEnd,
    this.filterSubMarkets,
  });

  @override
  ConsumerState<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends ConsumerState<BattleScreen> {
  bool _hasShownTrainingCompleteDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialize();
      // 监听 errorMessage 变化,弹 SnackBar 提示
      ref.listenManual<BattleState>(
        battleProvider,
        (prev, next) {
          final msg = next.errorMessage;
          if (msg != null && msg.isNotEmpty && (prev?.errorMessage != msg)) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(msg),
                duration: const Duration(seconds: 3),
                action: SnackBarAction(
                  label: '关闭',
                  onPressed: () {},
                ),
              ),
            );
            // 清空 errorMessage 避免重复弹
            Future.microtask(() {
              ref.read(battleProvider.notifier).clearErrorMessage();
            });
          }
        },
      );
    });
  }

  void _initialize() {
    final notifier = ref.read(battleProvider.notifier);

    if (widget.replaySessionId != null) {
      notifier.loadReplayMode(widget.replaySessionId!);
    } else if (widget.entryMode == BattleEntryMode.filteredEntry &&
        widget.filterCondition != null) {
      // 场景2:首页带选股条件进入
      notifier.initializeWithFilter(
        conditionName: widget.filterCondition!,
        timeRangeStart: widget.filterTimeRangeStart,
        timeRangeEnd: widget.filterTimeRangeEnd,
        subMarkets: widget.filterSubMarkets,
        preferredSymbol: widget.initialSymbol,
        trainingStartDate: widget.initialTrainingStartDate,
      );
    } else if (widget.entryMode == BattleEntryMode.newTrainingFromReplay) {
      // 场景3:复盘页"换股"开启新训练
      notifier.initializeNewTrainingFromReplay();
    } else if (widget.initialSymbol != null &&
        widget.initialSymbol!.isNotEmpty) {
      notifier.initializeWithSymbol(
        symbol: widget.initialSymbol!,
        name: widget.initialName,
        marketCode: widget.initialMarketCode,
        startDate: widget.initialTrainingStartDate,
      );
    } else if (widget.isReplayMode) {
      notifier.loadReplayMode(0);
    } else {
      notifier.initializeRandom();
    }
  }

  @override
  void didUpdateWidget(BattleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    logService.debug('🔵 [BattleScreen] didUpdateWidget');
    logService
        .debug('🔵   - old replaySessionId: ${oldWidget.replaySessionId}');
    logService.debug('🔵   - new replaySessionId: ${widget.replaySessionId}');
    logService.debug('🔵   - old isReplayMode: ${oldWidget.isReplayMode}');
    logService.debug('🔵   - new isReplayMode: ${widget.isReplayMode}');

    if (widget.replaySessionId != null &&
        (widget.replaySessionId != oldWidget.replaySessionId ||
            widget.isReplayMode != oldWidget.isReplayMode)) {
      logService
          .debug('🔵 [BattleScreen] replaySessionId或isReplayMode变化，重新初始化');
      _initialize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(battleProvider);

    if (state.isLoading) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text('加载中...', style: TextStyle(color: AppTheme.muted)),
              ],
            ),
          ),
        ),
      );
    }

    if (!state.hasAvailableData) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.info_outline, size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(state.errorMessage ?? '暂无可训练股票',
                    style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () =>
                      ref.read(battleProvider.notifier).initializeRandom(),
                  child: const Text('重新加载'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (state.isTrainingComplete &&
        !_hasShownTrainingCompleteDialog &&
        !state.isReplayMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _hasShownTrainingCompleteDialog = true;
        _showTrainingCompleteDialog();
      });
    }

    return Scaffold(
      body: SafeArea(
        child: _responsiveBody(
          Column(
            children: [
              const StockInfoBar(),
              _buildPeriodSelector(state),
              // [REQ-055] 加载微提示
              _buildPeriodLoadingIndicator(state),
              Expanded(flex: 1, child: KlineChartContainer()),
              const ControlButtons(),
              const Expanded(flex: 1, child: IndicatorPanel()),
              _buildTradeButtons(),
              const AssetInfoPanel(),
            ],
          ),
        ),
      ),
    );
  }

  /// iPad 等大屏下限制内容最大宽度并居中，避免拉伸错位
  Widget _responsiveBody(Widget child) {
    final shortest = MediaQuery.of(context).size.shortestSide;
    if (shortest >= 600) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: child,
        ),
      );
    }
    return child;
  }

  void _showTrainingCompleteDialog() {
    final state = ref.read(battleProvider);
    _showTrainingCompleteToast(state);

    Future.microtask(() {
      final latestState = ref.read(battleProvider);
      final finalCapital =
          latestState.accountBalance + latestState.positionValue;
      final profitRate = (finalCapital - latestState.initialBalance) /
          latestState.initialBalance *
          100;
      final intervalChange = _calculateIntervalChange(latestState);

      final symbolCode = _formatSymbol(latestState.currentSymbol);
      final trainingTimeRange = _formatTrainingTimeRange(latestState);

      final profitLoss = latestState.totalProfitLoss;
      final profitLossColor = profitLoss > 0
          ? AppTheme.upRed
          : profitLoss < 0
              ? AppTheme.downGreen
              : AppTheme.fgMuted;

      final profitRateColor = profitRate > 0
          ? AppTheme.upRed
          : profitRate < 0
              ? AppTheme.downGreen
              : AppTheme.fgMuted;

      final intervalChangeColor = intervalChange > 0
          ? AppTheme.upRed
          : intervalChange < 0
              ? AppTheme.downGreen
              : AppTheme.fgMuted;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.celebration, color: Colors.amber),
              SizedBox(width: 8),
              Text('训练结果'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatRow(
                  '训练标的', '${latestState.currentSymbolName}($symbolCode)'),
              _buildStatRow('训练时间', trainingTimeRange),
              _buildStatRow('最终收益',
                  '${profitLoss >= 0 ? '+' : ''}${profitLoss.toStringAsFixed(2)}',
                  valueColor: profitLossColor),
              _buildStatRow('收益率',
                  '${profitRate >= 0 ? '+' : ''}${profitRate.toStringAsFixed(2)}%',
                  valueColor: profitRateColor),
              _buildStatRow('交易次数', '${latestState.tradePoints.length}'),
              _buildStatRow('区间涨跌幅',
                  '${intervalChange >= 0 ? '+' : ''}${intervalChange.toStringAsFixed(2)}%',
                  valueColor: intervalChangeColor),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                logService.debug('🔵 [_showTrainingCompleteDialog] 点击了"换股"按钮');
                Navigator.pop(context);
                // 换股前先保存训练记录，避免记录丢失
                try {
                  await ref
                      .read(battleProvider.notifier)
                      .saveTrainingRecordOnly();
                } catch (e) {
                  logService.debug('🔴 [_showTrainingCompleteDialog] 保存失败: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('保存训练记录失败: $e')),
                  );
                }
                await ref.read(battleProvider.notifier).switchStock();
              },
              child: const Text('换股'),
            ),
            ElevatedButton(
              onPressed: () async {
                logService.debug('🔵 [_showTrainingCompleteDialog] 点击了"复盘"按钮');
                Navigator.pop(context);
                await ref
                    .read(battleProvider.notifier)
                    .saveTrainingRecordAndEnterReplay();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accent,
              ),
              child: const Text('复盘'),
            ),
          ],
        ),
      );
    });
  }

  void _showTrainingCompleteToast(BattleState state) {
    final hasLiquidationRecord = state.tradePoints
        .any((point) => point.label.contains('清算') && !point.isBuy);

    String message;
    if (hasLiquidationRecord) {
      message = '训练周期结束，已自动清算持仓';
    } else if (state.positionQuantity == 0) {
      message = '训练周期结束，您已提前清仓';
    } else {
      message = '训练周期结束';
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  /// [REQ-055] 切周期加载微提示
  Widget _buildPeriodLoadingIndicator(BattleState state) {
    if (!state.isKlineTimeframeLoading) {
      return const SizedBox.shrink();
    }
    return Container(
      height: 24,
      alignment: Alignment.center,
      child: const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          strokeWidth: 2,
        ),
      ),
    );
  }

  String _formatSymbol(String symbol) {
    return symbol.split('.').first;
  }

  double _calculateIntervalChange(BattleState state) {
    final startIndex = state.initialStartIndex;
    final endIndex = state.trainingEndIndex;

    if (startIndex < 0 ||
        endIndex >= state.allKlineData.length ||
        startIndex >= state.allKlineData.length) {
      return 0.0;
    }

    final startPrice = state.allKlineData[startIndex].open;
    final endPrice = state.allKlineData[endIndex].close;

    if (startPrice <= 0) {
      return 0.0;
    }

    return (endPrice - startPrice) / startPrice * 100;
  }

  String _formatTrainingTimeRange(BattleState state) {
    DateTime startDate;
    DateTime endDate;

    if (state.trainingStartDate != null) {
      startDate = state.trainingStartDate!;
    } else if (state.initialStartIndex >= 0 &&
        state.initialStartIndex < state.allKlineData.length) {
      startDate = state.allKlineData[state.initialStartIndex].dateTime;
    } else {
      startDate = DateTime.now();
    }

    final endIndex = state.trainingEndIndex;
    if (endIndex >= 0 && endIndex < state.allKlineData.length) {
      endDate = state.allKlineData[endIndex].dateTime;
    } else {
      endDate = DateTime.now();
    }

    final format = 'yyyyMMdd';
    return '${_formatDate(startDate, format)}-${_formatDate(endDate, format)}';
  }

  String _formatDate(DateTime date, String format) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return format.replaceAll('yyyy', y).replaceAll('MM', m).replaceAll('dd', d);
  }

  Widget _buildPeriodSelector(BattleState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          border:
              Border(bottom: BorderSide(color: AppTheme.border, width: 0.5))),
      child: Row(
        children: [
          const PeriodSelector(),
          // Task-09: 上证指数对比 Checkbox（位于 DropdownButton 与 MA 显示之间）
          const ShanghaiIndexToggle(),
          const Spacer(),
          _buildMaDisplays(state),
        ],
      ),
    );
  }

  Widget _buildMaDisplays(BattleState state) {
    final notifier = ref.read(battleProvider.notifier);
    final ma5 = notifier.ma5Data;
    final ma10 = notifier.ma10Data;
    final ma30 = notifier.ma30Data;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (ma5.isNotEmpty) _buildMaItem('MA5', ma5.last, AppTheme.ma5),
        if (ma10.isNotEmpty) _buildMaItem('MA10', ma10.last, Colors.purple),
        if (ma30.isNotEmpty) _buildMaItem('MA30', ma30.last, Colors.blue),
      ],
    );
  }

  Widget _buildMaItem(String label, double value, Color color) {
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text('$label:${value > 0 ? value.toStringAsFixed(2) : '--'}',
            style: BattleTypography.ma.copyWith(color: color)));
  }

  Widget _buildKlineChart(BattleState state) {
    final notifier = ref.read(battleProvider.notifier);
    // Task-10: 透传上证数据
    final shanghaiIndexData =
        state.showShanghaiIndex ? notifier.displayShanghaiIndexData() : null;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          border:
              Border(bottom: BorderSide(color: AppTheme.border, width: 0.5))),
      child: KlineChart(
        klineData: notifier.displayKlineData,
        ma5: notifier.ma5Data,
        ma10: notifier.ma10Data,
        ma30: notifier.ma30Data,
        volumes: notifier.displayVolumes,
        macdData: notifier.displayMacdData,
        tradePoints: notifier.visibleTradePoints,
        currentOpenPrice: state.currentKline?.open,
        positionCost: state.hasPosition ? state.averageCost : null,
        shanghaiIndexData: shanghaiIndexData,
      ),
    );
  }

  Widget _buildTradeButtons() {
    final state = ref.watch(battleProvider);
    final isComplete = state.isTrainingComplete;
    final isReplay = state.isReplayMode;
    final shouldDisableActions = isComplete || isReplay;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border, width: 0.5))),
      child: Row(
        children: [
          Expanded(
              flex: 2,
              child: _buildButton('换股', () {
                _hasShownTrainingCompleteDialog = false;
                ref.read(battleProvider.notifier).switchStock();
              }, AppTheme.surface, AppTheme.muted)),
          const SizedBox(width: 4),
          // [REQ-054] 复盘模式置灰条件单按钮（与买入卖出同逻辑）
          Expanded(
              flex: 2,
              child: _buildButton(
                  '条件单',
                  shouldDisableActions ? () {} : _showConditionalOrderDialog,
                  shouldDisableActions ? Colors.grey[300]! : AppTheme.surface,
                  shouldDisableActions ? Colors.grey : AppTheme.muted)),
          const SizedBox(width: 4),
          Expanded(
              flex: 2,
              child: _buildButton(
                  '买入',
                  shouldDisableActions ? () {} : _showBuyDialog,
                  shouldDisableActions ? Colors.grey[300]! : Colors.red,
                  shouldDisableActions ? Colors.grey : Colors.white)),
          const SizedBox(width: 4),
          Expanded(
              flex: 2,
              child: _buildButton(
                  '卖出',
                  shouldDisableActions ? () {} : _showSellDialog,
                  shouldDisableActions ? Colors.grey[300]! : Colors.green,
                  shouldDisableActions ? Colors.grey : Colors.white)),
          // 训练步长"1/150"：仅文字展示，无外层容器，与按钮视觉协调
          _buildProgressDisplay(),
          Expanded(
              flex: 2,
              child: _buildButton(
                  isComplete || isReplay ? '已完成' : '下一步',
                  shouldDisableActions
                      ? () {}
                      : () async {
                          // CR-004-Fix-Round2: await handleNextStep
                          // 确保训练结束处理(自动清算)完成后再返回
                          // 修复 race condition: 清算 tradePoint 丢失到 DB
                          _hasShownTrainingCompleteDialog = false;
                          await ref
                              .read(battleProvider.notifier)
                              .handleNextStep();
                        },
                  shouldDisableActions ? Colors.grey : AppTheme.accent,
                  Colors.white)),
        ],
      ),
    );
  }

  Widget _buildButton(
      String label, VoidCallback onPressed, Color bgColor, Color textColor) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          side: BorderSide(color: AppTheme.border),
          padding: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          )),
      child: Text(label, style: BattleTypography.trade),
    );
  }

  Widget _buildProgressDisplay() {
    final state = ref.watch(battleProvider);
    final isComplete = state.isTrainingComplete;

    // CR-003: 仅保留步长文字，无外层 Container / 边框 / 背景
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        '${state.currentTrainingDay}/${state.trainingDays}',
        style: BattleTypography.progress.copyWith(
          color: isComplete ? Colors.green : AppTheme.accent,
        ),
      ),
    );
  }

  void _showConditionalOrderDialog() {
    ConditionalOrderSheet.show(context);
  }

  void _showBuyDialog() {
    final price = ref.read(battleProvider).currentPrice;
    showModalBottomSheet(
        context: context,
        isDismissible: true,
        builder: (context) => TradeAmountSheet(
            title: '买入',
            currentPrice: price,
            onConfirm: (price, quantity) {
              Navigator.pop(context);
              ref.read(battleProvider.notifier).buy(price, quantity);
            }));
  }

  void _showSellDialog() {
    final state = ref.read(battleProvider);
    if (!state.hasPosition) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('没有持仓')));
      return;
    }
    final price = state.currentPrice;
    showModalBottomSheet(
        context: context,
        isDismissible: true,
        builder: (context) => TradeAmountSheet(
            title: '卖出',
            currentPrice: price,
            maxQuantity: state.positionQuantity,
            onConfirm: (price, quantity) {
              Navigator.pop(context);
              ref.read(battleProvider.notifier).sell(price, quantity);
            }));
  }
}
