/// 持仓批次 - 用于FIFO算法
class PositionLot {
  final double price;
  final double quantity;

  const PositionLot({
    required this.price,
    required this.quantity,
  });

  double get cost => price * quantity;

  PositionLot copyWith({
    double? price,
    double? quantity,
  }) {
    return PositionLot(
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
    );
  }

  @override
  String toString() {
    return 'PositionLot{price: $price, quantity: $quantity, cost: ${price * quantity}}';
  }
}
