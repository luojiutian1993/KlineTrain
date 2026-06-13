class AppStrings {
  static const String noDataInDatabase = '数据库中暂无合格股票，请先同步数据';
  static const String loadFailedRetry = '数据加载失败，请检查网络后重试';
  static const String recordNotFound = '未找到训练记录';
  static const String replayLoadFailed = '复盘数据加载失败';
  static const String tradeBuy = 'buy';
  static const String tradeSell = 'sell';
  static const String tradeBuyLabel = 'B';
  static const String tradeSellLabel = 'S';

  // Task-13: 新增 UI 提示文案
  /// 暂无可训练股票
  static const String noMoreStocks = '暂无可训练股票';

  /// 候选股票不足
  static String poolDegraded(int actualSize) => '候选股票不足：仅 $actualSize 只可用';

  /// 换股中提示
  static const String switching = '换股中...';

  /// 训练起始日信息
  static String randomStartDateInfo(DateTime date) =>
      '训练起始日: ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
