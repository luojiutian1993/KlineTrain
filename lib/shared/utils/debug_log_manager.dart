// ignore_for_file: avoid_print
// 遗留调试日志：已通过 ignore_for_file 豁免 avoid_print 规则。
// 后续专项重构时请改为 appLogger（详见 docs/审计报告/20260606-P1中优先级修复报告.md）

import 'package:kline_trainer/shared/utils/log_service.dart';

// CR-004 调试日志管理器
//
// 用途：统一管理 CR-004 系列修复过程中的临时调试日志
// 特点：
// 1. 集中式开关：可通过 [DebugLogConfig.enabled] 一键关闭所有调试日志
// 2. 分类标签：按功能模块分类（导航、训练结束、复盘加载等）
// 3. 易于清理：所有 CR-004 调试日志使用统一前缀 [CR-004-DEBUG]，
//    修复完成后可通过 grep 命令一键定位并删除
// 4. 不影响正式日志：使用专用前缀，便于区分
//
// 使用示例：
// ```dart
// import 'package:kline_train/shared/utils/debug_log_manager.dart';
//
// DebugLogManager.log(
//   DebugLogCategory.trainingEnd,
//   '开始执行',
//   extra: { '持仓数量': state.positionQuantity },
// );
// ```
//
// 清理方法（修复完成后）：
// ```bash
// # 查找所有 CR-004 调试日志
// grep -rn "DebugLogManager" lib/
// grep -rn "CR-004-DEBUG" lib/
// ```

/// 调试日志分类
enum DebugLogCategory {
  /// 战斗导航
  navigation('NAV'),

  /// 训练结束处理
  trainingEnd('TRAIN-END'),

  /// 复盘模式加载
  replayLoad('REPLAY-LOAD'),

  /// 状态快照
  stateSnapshot('SNAPSHOT'),

  /// 步长计算
  stepCount('STEP-COUNT'),

  /// 弹框显示
  dialog('DIALOG');

  const DebugLogCategory(this.code);
  final String code;
}

/// 调试日志配置
class DebugLogConfig {
  /// 是否启用调试日志
  /// 生产环境应设置为 false
  /// [临时禁用] 点击"下一步"时产生大量调试日志，干扰正常日志观察
  static bool enabled = false;

  /// 是否同时输出到控制台
  /// 即使启用分类日志，也输出到控制台便于调试
  static bool outputToConsole = true;
}

/// 调试日志管理器
class DebugLogManager {
  /// 输出调试日志
  ///
  /// [category] 日志分类
  /// [message] 日志消息
  /// [extra] 额外的键值对信息
  static void log(
    DebugLogCategory category,
    String message, {
    Map<String, dynamic>? extra,
  }) {
    if (!DebugLogConfig.enabled) return;

    final extraStr = extra != null && extra.isNotEmpty
        ? ' | ${extra.entries.map((e) => '${e.key}=${e.value}').join(', ')}'
        : '';

    final logMessage = '[CR-004-DEBUG][${category.code}] $message$extraStr';

    if (DebugLogConfig.outputToConsole) {
      logService.debug(logMessage);
    }
  }

  /// 输出分组日志
  static void section(DebugLogCategory category, String title) {
    if (!DebugLogConfig.enabled) return;
    log(category, '');
    log(category, '========== $title ==========');
  }

  /// 输出日志结尾
  static void endSection(DebugLogCategory category) {
    if (!DebugLogConfig.enabled) return;
    log(category, '=======================================');
    log(category, '');
  }
}
