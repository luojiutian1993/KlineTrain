import 'package:flutter/material.dart';
import 'package:kline_trainer/features/battle/providers/battle_provider.dart';

class IndicatorInfoItem {
  final String label;
  final String value;
  final Color color;

  IndicatorInfoItem({
    required this.label,
    this.value = '',
    this.color = Colors.black,
  });
}

class IndicatorInfoBuilder {
  static List<IndicatorInfoItem> build(String indicatorType, Battle notifier) {
    return switch (indicatorType) {
      '成交量' => _buildVolumeInfo(notifier),
      'MACD' => _buildMacdInfo(notifier),
      'KDJ' => _buildKdjInfo(notifier),
      'RSI' => _buildRsiInfo(notifier),
      'BOLL' => _buildBollInfo(notifier),
      'DMI' => _buildDmiInfo(notifier),
      'CCI' => _buildCciInfo(notifier),
      'WR' => _buildWrInfo(notifier),
      'OBV' => _buildObvInfo(notifier),
      'DMA' => _buildDmaInfo(notifier),
      'BBI' => _buildBbiInfo(notifier),
      _ => [],
    };
  }

  static List<IndicatorInfoItem> _buildVolumeInfo(Battle notifier) {
    final volumes = notifier.displayVolumes;
    final lastVolume = volumes.isNotEmpty ? volumes.last.volume.toStringAsFixed(0) : '--';
    return [IndicatorInfoItem(label: '量:', value: lastVolume)];
  }

  static List<IndicatorInfoItem> _buildMacdInfo(Battle notifier) {
    final data = notifier.displayMacdData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(12,26,9) '),
        IndicatorInfoItem(label: 'MACD:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' DIFF:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' DEA:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(12,26,9) '),
      IndicatorInfoItem(label: 'MACD:', value: last.macd.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: ' DIFF:', value: last.diff.toStringAsFixed(2), color: Colors.red),
      IndicatorInfoItem(label: ' DEA:', value: last.dea.toStringAsFixed(2), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildKdjInfo(Battle notifier) {
    final data = notifier.displayKdjData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(9,3,3) '),
        IndicatorInfoItem(label: 'K:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' D:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' J:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(9,3,3) '),
      IndicatorInfoItem(label: 'K:', value: last.k.toStringAsFixed(1), color: Colors.blue),
      IndicatorInfoItem(label: ' D:', value: last.d.toStringAsFixed(1), color: Colors.red),
      IndicatorInfoItem(label: ' J:', value: last.j.toStringAsFixed(1), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildRsiInfo(Battle notifier) {
    final data = notifier.displayRsiData;
    final lastRsi = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'RSI:', value: lastRsi, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildBollInfo(Battle notifier) {
    final data = notifier.displayBollData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(20) '),
        IndicatorInfoItem(label: '上:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: '中:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: '下:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(20) '),
      IndicatorInfoItem(label: '上:', value: last.up.toStringAsFixed(2), color: Colors.red),
      IndicatorInfoItem(label: '中:', value: last.mb.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: '下:', value: last.dn.toStringAsFixed(2), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildDmiInfo(Battle notifier) {
    final data = notifier.displayDmiData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(14) '),
        IndicatorInfoItem(label: '+DI:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' -DI:', value: '--', color: Colors.red),
        IndicatorInfoItem(label: ' ADX:', value: '--', color: Colors.green),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: '+DI:', value: last.plusDi.toStringAsFixed(1), color: Colors.blue),
      IndicatorInfoItem(label: ' -DI:', value: last.minusDi.toStringAsFixed(1), color: Colors.red),
      IndicatorInfoItem(label: ' ADX:', value: last.adx.toStringAsFixed(1), color: Colors.green),
    ];
  }

  static List<IndicatorInfoItem> _buildCciInfo(Battle notifier) {
    final data = notifier.displayCciData;
    final lastCci = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'CCI:', value: lastCci, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildWrInfo(Battle notifier) {
    final data = notifier.displayWrData;
    final lastWr = data.isNotEmpty ? data.last.toStringAsFixed(1) : '--';
    return [
      IndicatorInfoItem(label: '(14) '),
      IndicatorInfoItem(label: 'WR:', value: lastWr, color: Colors.blue),
    ];
  }

  static List<IndicatorInfoItem> _buildObvInfo(Battle notifier) {
    final data = notifier.displayObvData;
    final lastObv = data.isNotEmpty ? data.last.toStringAsFixed(0) : '--';
    return [IndicatorInfoItem(label: 'OBV:', value: lastObv, color: Colors.blue)];
  }

  static List<IndicatorInfoItem> _buildDmaInfo(Battle notifier) {
    final data = notifier.displayDmaData;
    if (data.isEmpty) {
      return [
        IndicatorInfoItem(label: '(10,50,10) '),
        IndicatorInfoItem(label: 'DMA:', value: '--', color: Colors.blue),
        IndicatorInfoItem(label: ' AMA:', value: '--', color: Colors.red),
      ];
    }
    final last = data.last;
    return [
      IndicatorInfoItem(label: '(10,50,10) '),
      IndicatorInfoItem(label: 'DMA:', value: last.dma.toStringAsFixed(2), color: Colors.blue),
      IndicatorInfoItem(label: ' AMA:', value: last.ama.toStringAsFixed(2), color: Colors.red),
    ];
  }

  static List<IndicatorInfoItem> _buildBbiInfo(Battle notifier) {
    final data = notifier.displayBbiData;
    final lastBbi = data.isNotEmpty ? data.last.toStringAsFixed(2) : '--';
    return [IndicatorInfoItem(label: 'BBI:', value: lastBbi, color: Colors.blue)];
  }
}