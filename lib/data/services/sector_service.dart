import 'dart:convert';
import 'package:kline_trainer/shared/utils/log_service.dart';
import '../database/app_database.dart';

/// 板块服务（Mock 数据版本）
/// 用于开发阶段，无需真实数据即可运行
class SectorService {
  // ==================== 数据模型 ====================

  /// 热门板块
  final String sectorCode;
  final String sectorName;
  final int stockCount;
  final double? return1m;
  final double? return3m;
  final double? return6m;
  final double? return1y;
  final List<HotStock> topStocks;

  SectorService({
    required this.sectorCode,
    required this.sectorName,
    required this.stockCount,
    this.return1m,
    this.return3m,
    this.return6m,
    this.return1y,
    required this.topStocks,
  });

  /// 根据周期类型获取收益率
  double? getReturnByPeriod(String periodType) {
    switch (periodType) {
      case 'near_1m':
        return return1m;
      case 'near_3m':
        return return3m;
      case 'near_6m':
        return return6m;
      case 'near_1y':
        return return1y;
      default:
        return return1m;
    }
  }
}

/// 热股模型
class HotStock {
  final String symbol;
  final String name;
  final String industry;
  final double returnRate;

  HotStock({
    required this.symbol,
    required this.name,
    required this.industry,
    required this.returnRate,
  });

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'name': name,
        'industry': industry,
        'return': returnRate,
      };

  factory HotStock.fromJson(Map<String, dynamic> json) => HotStock(
        symbol: json['symbol'] ?? '',
        name: json['name'] ?? '',
        industry: json['industry'] ?? '',
        returnRate: (json['return'] ?? 0).toDouble(),
      );
}

/// 板块服务接口
abstract class SectorServiceBase {
  /// 获取热门板块列表
  Future<List<SectorService>> getHotSectors(String periodType, {int limit = 10});

  /// 获取跨板块热股榜
  Future<List<HotStock>> getHotStocks(String periodType, {int limit = 30});

  /// 获取板块详情
  Future<SectorService?> getSectorDetail(String sectorName, String periodType);

  /// 获取全部板块
  Future<List<SectorService>> getAllSectors({int limit = 50});
}

/// Mock 数据实现（开发阶段使用）
class MockSectorService implements SectorServiceBase {
  @override
  Future<List<SectorService>> getHotSectors(String periodType, {int limit = 10}) async {
    // 模拟网络延迟
    await Future.delayed(const Duration(milliseconds: 300));

    // Mock 数据：热门板块
    final mockSectors = _generateMockSectors();
    final returnField = _getReturnField(periodType);

    // 按收益率排序
    mockSectors.sort((a, b) {
      final aReturn = _getReturn(a, returnField);
      final bReturn = _getReturn(b, returnField);
      return bReturn.compareTo(aReturn);
    });

    return mockSectors.take(limit).map((s) => _toSectorService(s)).toList();
  }

  @override
  Future<List<HotStock>> getHotStocks(String periodType, {int limit = 30}) async {
    await Future.delayed(const Duration(milliseconds: 300));

    final mockStocks = _generateMockHotStocks();

    // 按收益率排序
    mockStocks.sort((a, b) => b['return'].compareTo(a['return']));

    return mockStocks.take(limit).map((s) => HotStock.fromJson(s)).toList();
  }

  @override
  Future<SectorService?> getSectorDetail(String sectorName, String periodType) async {
    await Future.delayed(const Duration(milliseconds: 200));

    final sectors = _generateMockSectors();
    final found = sectors.firstWhere(
      (s) => s['name'] == sectorName,
      orElse: () => sectors.first,
    );

    return _toSectorService(found);
  }

  @override
  Future<List<SectorService>> getAllSectors({int limit = 50}) async {
    await Future.delayed(const Duration(milliseconds: 300));

    final mockSectors = _generateMockSectors();
    return mockSectors.take(limit).map((s) => _toSectorService(s)).toList();
  }

  // ==================== Mock 数据生成 ====================

  List<Map<String, dynamic>> _generateMockSectors() {
    return [
      {
        'code': '850111',
        'name': '白酒',
        'stockCount': 19,
        'return1m': 8.52,
        'return3m': 15.23,
        'return6m': 22.45,
        'return1y': 35.67,
        'topStocks': [
          {'symbol': 'SH600519', 'name': '贵州茅台', 'return': 12.5},
          {'symbol': 'SH000568', 'name': '泸州老窖', 'return': 10.2},
          {'symbol': 'SH000858', 'name': '五粮液', 'return': 9.8},
          {'symbol': 'SZ002304', 'name': '洋河股份', 'return': 8.5},
          {'symbol': 'SZ000596', 'name': '古井贡酒', 'return': 7.2},
        ],
      },
      {
        'code': '850611',
        'name': '半导体',
        'stockCount': 86,
        'return1m': 12.35,
        'return3m': 22.18,
        'return6m': 35.42,
        'return1y': 48.56,
        'topStocks': [
          {'symbol': 'SH688981', 'name': '中芯国际', 'return': 18.5},
          {'symbol': 'SH600584', 'name': '长电科技', 'return': 15.2},
          {'symbol': 'SZ002371', 'name': '北方华创', 'return': 14.8},
          {'symbol': 'SH688396', 'name': '华润微', 'return': 13.5},
          {'symbol': 'SZ002185', 'name': '华天科技', 'return': 12.1},
        ],
      },
      {
        'code': '851231',
        'name': '汽车整车',
        'stockCount': 24,
        'return1m': 6.78,
        'return3m': 12.45,
        'return6m': 18.92,
        'return1y': 25.34,
        'topStocks': [
          {'symbol': 'SH600104', 'name': '比亚迪', 'return': 9.5},
          {'symbol': 'SH601127', 'name': '赛力斯', 'return': 8.2},
          {'symbol': 'SZ000625', 'name': '长安汽车', 'return': 7.8},
          {'symbol': 'SH600660', 'name': '福耀玻璃', 'return': 6.5},
          {'symbol': 'SZ002594', 'name': '比亚迪股份', 'return': 9.5},
        ],
      },
      {
        'code': '850711',
        'name': '医疗器械',
        'stockCount': 52,
        'return1m': 5.23,
        'return3m': 9.87,
        'return6m': 15.23,
        'return1y': 28.45,
        'topStocks': [
          {'symbol': 'SZ300760', 'name': '迈瑞医疗', 'return': 7.2},
          {'symbol': 'SH688278', 'name': '特宝生物', 'return': 6.5},
          {'symbol': 'SZ002223', 'name': '鱼跃医疗', 'return': 5.8},
          {'symbol': 'SH688016', 'name': '心脉医疗', 'return': 5.2},
          {'symbol': 'SZ300529', 'name': '健帆生物', 'return': 4.8},
        ],
      },
      {
        'code': '851031',
        'name': '电池',
        'stockCount': 68,
        'return1m': 9.45,
        'return3m': 18.23,
        'return6m': 28.56,
        'return1y': 42.18,
        'topStocks': [
          {'symbol': 'SZ300750', 'name': '宁德时代', 'return': 12.5},
          {'symbol': 'SH688005', 'name': '容百科技', 'return': 10.8},
          {'symbol': 'SZ002594', 'name': '比亚迪', 'return': 9.5},
          {'symbol': 'SH601238', 'name': '亿纬锂能', 'return': 9.2},
          {'symbol': 'SZ300014', 'name': '赣锋锂业', 'return': 8.8},
        ],
      },
      {
        'code': '850511',
        'name': '软件开发',
        'stockCount': 125,
        'return1m': 4.56,
        'return3m': 8.92,
        'return6m': 14.23,
        'return1y': 22.45,
        'topStocks': [
          {'symbol': 'SZ300059', 'name': '东方财富', 'return': 6.8},
          {'symbol': 'SH600570', 'name': '恒生电子', 'return': 6.2},
          {'symbol': 'SH688111', 'name': '金山办公', 'return': 5.8},
          {'symbol': 'SZ002230', 'name': '科大讯飞', 'return': 5.5},
          {'symbol': 'SH600036', 'name': '用友网络', 'return': 4.8},
        ],
      },
      {
        'code': '851611',
        'name': '光伏设备',
        'stockCount': 45,
        'return1m': 3.21,
        'return3m': 6.78,
        'return6m': 10.45,
        'return1y': 18.92,
        'topStocks': [
          {'symbol': 'SH601012', 'name': '隆基绿能', 'return': 5.2},
          {'symbol': 'SZ300274', 'name': '阳光电源', 'return': 4.8},
          {'symbol': 'SH600438', 'name': '通威股份', 'return': 4.5},
          {'symbol': 'SZ002459', 'name': '晶澳科技', 'return': 3.8},
          {'symbol': 'SH601665', 'name': ' TCL中环', 'return': 3.5},
        ],
      },
      {
        'code': '851811',
        'name': '房地产开发',
        'stockCount': 72,
        'return1m': -2.35,
        'return3m': -5.12,
        'return6m': -8.45,
        'return1y': -15.23,
        'topStocks': [
          {'symbol': 'SH600048', 'name': '保利发展', 'return': -1.2},
          {'symbol': 'SZ000002', 'name': '万科A', 'return': -2.5},
          {'symbol': 'SH601155', 'name': '新城控股', 'return': -3.2},
          {'symbol': 'SZ001979', 'name': '招商蛇口', 'return': -2.8},
          {'symbol': 'SH600606', 'name': '绿地控股', 'return': -4.5},
        ],
      },
      {
        'code': '850811',
        'name': '化学制药',
        'stockCount': 98,
        'return1m': 7.89,
        'return3m': 14.56,
        'return6m': 22.34,
        'return1y': 35.67,
        'topStocks': [
          {'symbol': 'SH600276', 'name': '恒瑞医药', 'return': 10.5},
          {'symbol': 'SZ000538', 'name': '云南白药', 'return': 8.2},
          {'symbol': 'SH600196', 'name': '复星医药', 'return': 7.8},
          {'symbol': 'SZ002001', 'name': '新和成', 'return': 7.2},
          {'symbol': 'SH600521', 'name': '华海药业', 'return': 6.5},
        ],
      },
      {
        'code': '851911',
        'name': '通信设备',
        'stockCount': 56,
        'return1m': 11.23,
        'return3m': 20.45,
        'return6m': 32.18,
        'return1y': 45.67,
        'topStocks': [
          {'symbol': 'SZ000063', 'name': '中兴通讯', 'return': 15.2},
          {'symbol': 'SH600050', 'name': '中国联通', 'return': 12.8},
          {'symbol': 'SH601728', 'name': '中国电信', 'return': 11.5},
          {'symbol': 'SZ300628', 'name': '亿联网络', 'return': 10.2},
          {'symbol': 'SH600487', 'name': '亨通光电', 'return': 9.8},
        ],
      },
      {
        'code': '850911',
        'name': '白色家电',
        'stockCount': 35,
        'return1m': 6.45,
        'return3m': 11.23,
        'return6m': 18.56,
        'return1y': 28.92,
        'topStocks': [
          {'symbol': 'SZ000333', 'name': '美的集团', 'return': 8.5},
          {'symbol': 'SZ000651', 'name': '格力电器', 'return': 7.2},
          {'symbol': 'SH600690', 'name': '海尔智家', 'return': 6.8},
          {'symbol': 'SZ002508', 'name': '老板电器', 'return': 5.5},
          {'symbol': 'SH603195', 'name': '公牛集团', 'return': 5.2},
        ],
      },
      {
        'code': '851711',
        'name': '电力设备',
        'stockCount': 82,
        'return1m': 5.67,
        'return3m': 10.23,
        'return6m': 16.78,
        'return1y': 25.34,
        'topStocks': [
          {'symbol': 'SZ300124', 'name': '汇川技术', 'return': 8.2},
          {'symbol': 'SH600089', 'name': '特变电工', 'return': 6.8},
          {'symbol': 'SZ002027', 'name': '分众传媒', 'return': 5.5},
          {'symbol': 'SH601615', 'name': '明阳智能', 'return': 5.2},
          {'symbol': 'SZ300274', 'name': '阳光电源', 'return': 4.8},
        ],
      },
    ];
  }

  List<Map<String, dynamic>> _generateMockHotStocks() {
    return [
      {'symbol': 'SH688981', 'name': '中芯国际', 'industry': '半导体', 'return': 18.5},
      {'symbol': 'SZ300750', 'name': '宁德时代', 'industry': '电池', 'return': 15.2},
      {'symbol': 'SZ000063', 'name': '中兴通讯', 'industry': '通信设备', 'return': 15.2},
      {'symbol': 'SZ002371', 'name': '北方华创', 'industry': '半导体', 'return': 14.8},
      {'symbol': 'SH600519', 'name': '贵州茅台', 'industry': '白酒', 'return': 12.5},
      {'symbol': 'SZ300059', 'name': '东方财富', 'industry': '软件开发', 'return': 12.0},
      {'symbol': 'SH601012', 'name': '隆基绿能', 'industry': '光伏设备', 'return': 11.5},
      {'symbol': 'SH600584', 'name': '长电科技', 'industry': '半导体', 'return': 11.2},
      {'symbol': 'SZ002304', 'name': '洋河股份', 'industry': '白酒', 'return': 10.8},
      {'symbol': 'SH688005', 'name': '容百科技', 'industry': '电池', 'return': 10.8},
      {'symbol': 'SH601155', 'name': '新城控股', 'industry': '房地产开发', 'return': -3.2},
      {'symbol': 'SZ000002', 'name': '万科A', 'industry': '房地产开发', 'return': -2.5},
      {'symbol': 'SH600606', 'name': '绿地控股', 'industry': '房地产开发', 'return': -4.5},
      {'symbol': 'SZ002185', 'name': '华天科技', 'industry': '半导体', 'return': 10.5},
      {'symbol': 'SH600276', 'name': '恒瑞医药', 'industry': '化学制药', 'return': 10.5},
      {'symbol': 'SZ000568', 'name': '泸州老窖', 'industry': '白酒', 'return': 10.2},
      {'symbol': 'SH600050', 'name': '中国联通', 'industry': '通信设备', 'return': 10.0},
      {'symbol': 'SZ000858', 'name': '五粮液', 'industry': '白酒', 'return': 9.8},
      {'symbol': 'SH600089', 'name': '特变电工', 'industry': '电力设备', 'return': 9.5},
      {'symbol': 'SZ002594', 'name': '比亚迪', 'industry': '汽车整车', 'return': 9.5},
      {'symbol': 'SH601238', 'name': '亿纬锂能', 'industry': '电池', 'return': 9.2},
      {'symbol': 'SH600104', 'name': '比亚迪', 'industry': '汽车整车', 'return': 9.5},
      {'symbol': 'SZ300124', 'name': '汇川技术', 'industry': '电力设备', 'return': 9.0},
      {'symbol': 'SZ000333', 'name': '美的集团', 'industry': '白色家电', 'return': 8.5},
      {'symbol': 'SH600570', 'name': '恒生电子', 'industry': '软件开发', 'return': 8.2},
      {'symbol': 'SZ001979', 'name': '招商蛇口', 'industry': '房地产开发', 'return': -2.8},
      {'symbol': 'SH601127', 'name': '赛力斯', 'industry': '汽车整车', 'return': 8.2},
      {'symbol': 'SH600438', 'name': '通威股份', 'industry': '光伏设备', 'return': 7.8},
      {'symbol': 'SH600196', 'name': '复星医药', 'industry': '化学制药', 'return': 7.8},
      {'symbol': 'SZ000625', 'name': '长安汽车', 'industry': '汽车整车', 'return': 7.8},
      {'symbol': 'SH688016', 'name': '心脉医疗', 'industry': '医疗器械', 'return': 7.5},
      {'symbol': 'SZ002001', 'name': '新和成', 'industry': '化学制药', 'return': 7.2},
      {'symbol': 'SZ000651', 'name': '格力电器', 'industry': '白色家电', 'return': 7.2},
      {'symbol': 'SZ000596', 'name': '古井贡酒', 'industry': '白酒', 'return': 7.2},
      {'symbol': 'SH600690', 'name': '海尔智家', 'industry': '白色家电', 'return': 6.8},
      {'symbol': 'SH688111', 'name': '金山办公', 'industry': '软件开发', 'return': 6.5},
      {'symbol': 'SH600660', 'name': '福耀玻璃', 'industry': '汽车整车', 'return': 6.5},
      {'symbol': 'SH600521', 'name': '华海药业', 'industry': '化学制药', 'return': 6.5},
      {'symbol': 'SZ002223', 'name': '鱼跃医疗', 'industry': '医疗器械', 'return': 5.8},
      {'symbol': 'SZ002230', 'name': '科大讯飞', 'industry': '软件开发', 'return': 5.5},
    ];
  }

  // ==================== 工具方法 ====================

  String _getReturnField(String periodType) {
    switch (periodType) {
      case 'near_1m':
        return 'return1m';
      case 'near_3m':
        return 'return3m';
      case 'near_6m':
        return 'return6m';
      case 'near_1y':
        return 'return1y';
      default:
        return 'return1m';
    }
  }

  double _getReturn(Map<String, dynamic> sector, String field) {
    return (sector[field] ?? 0).toDouble();
  }

  SectorService _toSectorService(Map<String, dynamic> sector) {
    final topStocksJson = sector['topStocks'] as List? ?? [];
    final topStocks = topStocksJson.map((s) => HotStock.fromJson(s)).toList();

    return SectorService(
      sectorCode: sector['code'] ?? '',
      sectorName: sector['name'] ?? '',
      stockCount: sector['stockCount'] ?? 0,
      return1m: (sector['return1m'] ?? 0).toDouble(),
      return3m: (sector['return3m'] ?? 0).toDouble(),
      return6m: (sector['return6m'] ?? 0).toDouble(),
      return1y: (sector['return1y'] ?? 0).toDouble(),
      topStocks: topStocks,
    );
  }
}
