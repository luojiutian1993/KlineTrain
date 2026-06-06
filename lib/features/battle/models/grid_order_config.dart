// 网格条件单配置模型
//
// 用户提交的网格参数集合，描述"价格区间、涨跌比例、委托股数"等
// 与档位计算/参数校验/JSON 编解码协同工作。

/// 涨跌步长类型
enum GridStepType {
  /// 按比例（如 5%）
  ratio,

  /// 按价格（如 0.5 元）
  price,
}

/// 网格条件单配置（用户提交参数 + 计算上下文）
class GridOrderConfig {
  /// 训练会话 ID
  final int sessionId;

  /// 用户 ID
  final int userId;

  /// 标的代码
  final String symbol;

  /// 市场代码
  final String marketCode;

  /// 初始基准价（默认当前价）
  final double basePrice;

  /// 区间上限
  final double upperPrice;

  /// 区间下限
  final double lowerPrice;

  // ─────────── 上涨卖出参数 ───────────

  /// 上涨步长类型
  final GridStepType upliftType;

  /// 上涨步长值（比例 0.05 或价格 0.5）
  final double upliftValue;

  // ─────────── 下跌买入参数 ───────────

  /// 下跌步长类型
  final GridStepType downliftType;

  /// 下跌步长值
  final double downliftValue;

  // ─────────── 回落/反弹参数 ───────────

  /// 回落卖出开关：上涨触达后是否等回落
  final bool pullbackEnabled;

  /// 回落阈值（0~0.05）
  final double pullbackValue;

  /// 反弹买入开关
  final bool bounceEnabled;

  /// 反弹阈值
  final double bounceValue;

  // ─────────── 委托参数 ───────────

  /// 基础委托股数
  final int baseQuantity;

  /// 倍数委托开关（1×/2×/3× 递增，上限 5×）
  final bool multiplierEnabled;

  const GridOrderConfig({
    required this.sessionId,
    required this.userId,
    required this.symbol,
    required this.marketCode,
    required this.basePrice,
    required this.upperPrice,
    required this.lowerPrice,
    required this.upliftType,
    required this.upliftValue,
    required this.downliftType,
    required this.downliftValue,
    required this.pullbackEnabled,
    required this.pullbackValue,
    required this.bounceEnabled,
    required this.bounceValue,
    required this.baseQuantity,
    required this.multiplierEnabled,
  });

  @override
  String toString() {
    return 'GridOrderConfig{sessionId: $sessionId, basePrice: $basePrice, '
        'range: [$lowerPrice, $upperPrice], qty: $baseQuantity, '
        'multiplier: $multiplierEnabled}';
  }
}
