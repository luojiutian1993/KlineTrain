class IndexModel {
  final String tradeDate;
  final double open;
  final double close;
  final double high;
  final double low;
  final double volume;
  final String symbol;
  final String period;

  IndexModel({
    required this.tradeDate,
    required this.open,
    required this.close,
    required this.high,
    required this.low,
    required this.volume,
    required this.symbol,
    required this.period,
  });

  factory IndexModel.fromJson(Map<String, dynamic> json) {
    return IndexModel(
      tradeDate: json['trade_date'] ?? '',
      open: (json['open'] ?? 0).toDouble(),
      close: (json['close'] ?? 0).toDouble(),
      high: (json['high'] ?? 0).toDouble(),
      low: (json['low'] ?? 0).toDouble(),
      volume: (json['volume'] ?? 0).toDouble(),
      symbol: json['symbol'] ?? '',
      period: json['period'] ?? 'day',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'trade_date': tradeDate,
      'open': open,
      'close': close,
      'high': high,
      'low': low,
      'volume': volume,
      'symbol': symbol,
      'period': period,
    };
  }
}
