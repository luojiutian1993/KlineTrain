// 网格条件单表单
//
// 实现 REQ-054 需求 §4.1 流程 A "创建网格条件单"的字段。
// 表单自包含：内部管理 TextEditingController、校验、提交回调。
// 父级传入 onSubmit(GridOrderConfig) 接收提交事件。

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kline_trainer/features/battle/models/grid_order_config.dart';
import 'package:kline_trainer/features/battle/services/grid_param_validator.dart';
import 'package:kline_trainer/theme/app_theme.dart';

/// 网格条件单表单
class GridForm extends StatefulWidget {
  /// 当前价（用于初始化基准价/价格区间）
  final double currentPrice;

  /// 同 session 已存在的 active 网格数（用于判断是否超 3 个上限）
  final int existingActiveCount;

  /// 提交回调
  final void Function(GridOrderConfig config) onSubmit;

  const GridForm({
    super.key,
    required this.currentPrice,
    required this.existingActiveCount,
    required this.onSubmit,
  });

  @override
  State<GridForm> createState() => _GridFormState();
}

class _GridFormState extends State<GridForm> {
  late final TextEditingController _lowerPriceCtrl;
  late final TextEditingController _upperPriceCtrl;
  late final TextEditingController _basePriceCtrl;
  late final TextEditingController _upliftCtrl;
  late final TextEditingController _downliftCtrl;
  late final TextEditingController _quantityCtrl;
  late final TextEditingController _pullbackCtrl;
  late final TextEditingController _bounceCtrl;

  GridStepType _upliftType = GridStepType.ratio;
  bool _pullbackEnabled = false;
  bool _bounceEnabled = false;
  bool _multiplierEnabled = false;

  /// 校验错误
  Map<String, String> _errors = const {};

  static const int _maxGridsPerSession = 3;

  @override
  void initState() {
    super.initState();
    // 默认值：当前价 ±10%
    final base = widget.currentPrice > 0 ? widget.currentPrice : 19.91;
    final upper = (base * 1.10).toStringAsFixed(2);
    final lower = (base * 0.90).toStringAsFixed(2);
    _lowerPriceCtrl = TextEditingController(text: lower);
    _upperPriceCtrl = TextEditingController(text: upper);
    _basePriceCtrl = TextEditingController(text: base.toStringAsFixed(2));
    _upliftCtrl = TextEditingController(text: '5.00');
    _downliftCtrl = TextEditingController(text: '5.00');
    _quantityCtrl = TextEditingController(text: '100');
    _pullbackCtrl = TextEditingController(text: '1.0');
    _bounceCtrl = TextEditingController(text: '1.0');

    // 初始校验
    WidgetsBinding.instance.addPostFrameCallback((_) => _validate());
  }

  @override
  void dispose() {
    _lowerPriceCtrl.dispose();
    _upperPriceCtrl.dispose();
    _basePriceCtrl.dispose();
    _upliftCtrl.dispose();
    _downliftCtrl.dispose();
    _quantityCtrl.dispose();
    _pullbackCtrl.dispose();
    _bounceCtrl.dispose();
    super.dispose();
  }

  // ─────────── 校验 ───────────

  void _validate() {
    final config = _buildConfig();
    if (config == null) {
      setState(() => _errors = const {'form': '参数解析失败'});
      return;
    }
    final result = GridParamValidator.validate(config);
    setState(() => _errors = result.errors);
  }

  GridOrderConfig? _buildConfig() {
    final lower = double.tryParse(_lowerPriceCtrl.text.trim());
    final upper = double.tryParse(_upperPriceCtrl.text.trim());
    final base = double.tryParse(_basePriceCtrl.text.trim());
    final uplift = double.tryParse(_upliftCtrl.text.trim());
    final downlift = double.tryParse(_downliftCtrl.text.trim());
    final qty = int.tryParse(_quantityCtrl.text.trim());
    final pullback = double.tryParse(_pullbackCtrl.text.trim()) ?? 0.01;
    final bounce = double.tryParse(_bounceCtrl.text.trim()) ?? 0.01;
    if ([lower, upper, base, uplift, downlift, qty].any((v) => v == null)) {
      return null;
    }
    return GridOrderConfig(
      sessionId: 0, // 由父级 GridOrderTab 注入
      userId: 0, // 由父级 GridOrderTab 注入
      symbol: '', // 由父级 GridOrderTab 注入
      marketCode: '', // 由父级 GridOrderTab 注入
      basePrice: base!,
      upperPrice: upper!,
      lowerPrice: lower!,
      upliftType: _upliftType,
      upliftValue: _upliftType == GridStepType.ratio
          ? uplift! / 100.0
          : uplift!,
      downliftType: _upliftType,
      downliftValue: _upliftType == GridStepType.ratio
          ? downlift! / 100.0
          : downlift!,
      pullbackEnabled: _pullbackEnabled,
      pullbackValue: _pullbackEnabled ? pullback / 100.0 : 0.01,
      bounceEnabled: _bounceEnabled,
      bounceValue: _bounceEnabled ? bounce / 100.0 : 0.01,
      baseQuantity: qty!,
      multiplierEnabled: _multiplierEnabled,
    );
  }

  void _handleSubmit() {
    final config = _buildConfig();
    if (config == null) return;
    final result = GridParamValidator.validate(config);
    if (!result.isValid) {
      setState(() => _errors = result.errors);
      return;
    }
    if (widget.existingActiveCount >= _maxGridsPerSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('每个训练最多创建 $_maxGridsPerSession 个网格条件单'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    widget.onSubmit(config);
  }

  bool get _isValid => _errors.isEmpty;

  // ─────────── UI ───────────

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMonitorConditionRow(),
          const SizedBox(height: 12),
          _buildPriceRangeRow(),
          const SizedBox(height: 12),
          _buildBasePriceRow(),
          const SizedBox(height: 12),
          _buildStepTypeRow(),
          const SizedBox(height: 12),
          _buildStepInputRow(
            label: '上涨-卖出',
            controller: _upliftCtrl,
            errorKey: 'uplift',
          ),
          const SizedBox(height: 12),
          _buildStepInputRow(
            label: '下跌-买入',
            controller: _downliftCtrl,
            errorKey: 'downlift',
          ),
          const SizedBox(height: 12),
          _buildPullbackRow(),
          const SizedBox(height: 12),
          _buildBounceRow(),
          const SizedBox(height: 12),
          _buildQuantityRow(),
          const SizedBox(height: 12),
          _buildMultiplierRow(),
          const SizedBox(height: 24),
          _buildActionRow(),
        ],
      ),
    );
  }

  Widget _buildMonitorConditionRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Text('监控条件', style: TextStyle(fontSize: 14)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('网格交易', style: TextStyle(fontSize: 14)),
                SizedBox(width: 4),
                Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceRangeRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('价格区间', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildNumberField(
                  controller: _lowerPriceCtrl,
                  hint: '最低价',
                  errorKey: 'range',
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('至', style: TextStyle(color: AppTheme.muted)),
              ),
              Expanded(
                child: _buildNumberField(
                  controller: _upperPriceCtrl,
                  hint: '最高价',
                  errorKey: 'range',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBasePriceRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('初始基准价', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          _buildNumberField(
            controller: _basePriceCtrl,
            hint: '基准价',
            errorKey: 'base',
          ),
        ],
      ),
    );
  }

  Widget _buildStepTypeRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('涨跌类型', style: TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildRadioChip('按比例', _upliftType == GridStepType.ratio,
                  () => setState(() => _upliftType = GridStepType.ratio)),
              const SizedBox(width: 8),
              _buildRadioChip('按价格', _upliftType == GridStepType.price,
                  () => setState(() => _upliftType = GridStepType.price)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRadioChip(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.accent.withOpacity(0.1) : AppTheme.bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? AppTheme.accent : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16,
              color: selected ? AppTheme.accent : AppTheme.muted,
            ),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildStepInputRow({
    required String label,
    required TextEditingController controller,
    required String errorKey,
  }) {
    final suffix = _upliftType == GridStepType.ratio ? '%' : '元';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildNumberField(
                  controller: controller,
                  hint: '数值',
                  errorKey: errorKey,
                  suffix: suffix,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPullbackRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Text('回落卖出', style: TextStyle(fontSize: 14)),
          const Spacer(),
          if (_pullbackEnabled)
            SizedBox(
              width: 80,
              child: _buildNumberField(
                controller: _pullbackCtrl,
                hint: '0~5',
                errorKey: 'pullback',
                suffix: '%',
              ),
            ),
          const SizedBox(width: 8),
          Switch(
            value: _pullbackEnabled,
            activeColor: AppTheme.accent,
            onChanged: (v) => setState(() {
              _pullbackEnabled = v;
              _validate();
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildBounceRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Text('反弹买入', style: TextStyle(fontSize: 14)),
          const Spacer(),
          if (_bounceEnabled)
            SizedBox(
              width: 80,
              child: _buildNumberField(
                controller: _bounceCtrl,
                hint: '0~5',
                errorKey: 'bounce',
                suffix: '%',
              ),
            ),
          const SizedBox(width: 8),
          Switch(
            value: _bounceEnabled,
            activeColor: AppTheme.accent,
            onChanged: (v) => setState(() {
              _bounceEnabled = v;
              _validate();
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildQuantityRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Text('委托股数', style: TextStyle(fontSize: 14)),
          const Spacer(),
          SizedBox(
            width: 120,
            child: _buildNumberField(
              controller: _quantityCtrl,
              hint: '100',
              errorKey: 'quantity',
              suffix: '股',
              integerOnly: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiplierRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Text('倍数委托', style: TextStyle(fontSize: 14)),
          const Spacer(),
          Switch(
            value: _multiplierEnabled,
            activeColor: AppTheme.accent,
            onChanged: (v) => setState(() => _multiplierEnabled = v),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              side: BorderSide(color: AppTheme.border),
            ),
            child: const Text('取消'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: _isValid ? _handleSubmit : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accent,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text('提交'),
          ),
        ),
      ],
    );
  }

  // ─────────── 组件 ───────────

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppTheme.border, width: 0.5),
    );
  }

  Widget _buildNumberField({
    required TextEditingController controller,
    required String hint,
    required String errorKey,
    String? suffix,
    bool integerOnly = false,
  }) {
    final hasError = _errors.containsKey(errorKey);
    return TextField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: !integerOnly),
      inputFormatters: [
        if (integerOnly)
          FilteringTextInputFormatter.digitsOnly
        else
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}')),
      ],
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        suffixText: suffix,
        errorText: hasError ? _errors[errorKey] : null,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: AppTheme.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: AppTheme.border),
        ),
      ),
      style: const TextStyle(fontSize: 14),
      onChanged: (_) => _validate(),
    );
  }
}
