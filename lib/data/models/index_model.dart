class IndexModel {
  final String tradeDate;
  final double open;
  final double close;
  final double high;
  final double low;
  final double volume;
  final double? amount;
  final double? prevClose;
  final String symbol;
  final String period;
  final String marketCode;
  final String indexType;

  IndexModel({
    required this.tradeDate,
    required this.open,
    required this.close,
    required this.high,
    required this.low,
    required this.volume,
    this.amount,
    this.prevClose,
    required this.symbol,
    required this.period,
    required this.marketCode,
    required this.indexType,
  });

  factory IndexModel.fromJson(Map<String, dynamic> json) {
    return IndexModel(
      tradeDate: json['trade_date'] ?? '',
      open: (json['open'] ?? 0).toDouble(),
      close: (json['close'] ?? 0).toDouble(),
      high: (json['high'] ?? 0).toDouble(),
      low: (json['low'] ?? 0).toDouble(),
      volume: (json['volume'] ?? 0).toDouble(),
      amount:
          json['amount'] != null ? (json['amount'] as num).toDouble() : null,
      prevClose: json['prev_close'] != null
          ? (json['prev_close'] as num).toDouble()
          : null,
      symbol: json['symbol'] ?? '',
      period: json['period'] ?? 'day',
      marketCode: json['market_code'] ?? '',
      indexType: json['index_type'] ?? '',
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
      'amount': amount,
      'prev_close': prevClose,
      'symbol': symbol,
      'period': period,
      'market_code': marketCode,
      'index_type': indexType,
    };
  }
}
