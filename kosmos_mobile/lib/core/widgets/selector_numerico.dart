import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Selector numérico con botones `-` y `+` y edición directa, respetando enteros o decimales.
class SelectorNumerico extends StatelessWidget {
  const SelectorNumerico({
    super.key,
    required this.controller,
    required this.label,
    this.entero = true,
    this.min = 0,
    this.max,
    this.step = 1,
    this.unidad,
    this.enabled = true,
    this.errorText,
    this.onChanged,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final bool entero;
  final double min;
  final double? max;
  final double step;
  final String? unidad;
  final bool enabled;
  final String? errorText;
  final ValueChanged<double>? onChanged;
  final FocusNode? focusNode;

  double _currentValue() {
    final raw = controller.text.trim().replaceAll(',', '.');
    return double.tryParse(raw) ?? min;
  }

  void _applyValue(double next) {
    var clamped = next;
    if (clamped < min) clamped = min;
    if (max != null && clamped > max!) clamped = max!;

    if (entero) {
      final intVal = clamped.round();
      controller.text = intVal.toString();
      onChanged?.call(intVal.toDouble());
    } else {
      final text = clamped == clamped.roundToDouble()
          ? clamped.round().toString()
          : clamped
              .toStringAsFixed(3)
              .replaceAll(RegExp(r'0+$'), '')
              .replaceAll(RegExp(r'\.$'), '');
      controller.text = text;
      onChanged?.call(clamped);
    }
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: KosmosColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _StepButton(
              icon: Icons.remove,
              tooltip: 'Disminuir',
              onPressed: enabled
                  ? () => _applyValue(_currentValue() - step)
                  : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                enabled: enabled,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.numberWithOptions(decimal: !entero),
                style: KosmosTypography.mono(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
                inputFormatters: [
                  if (entero)
                    FilteringTextInputFormatter.digitsOnly
                  else
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  suffixText: unidad,
                  errorText: errorText,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                ),
                onChanged: (val) {
                  final parsed = double.tryParse(val.trim().replaceAll(',', '.'));
                  if (parsed != null) {
                    onChanged?.call(parsed);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            _StepButton(
              icon: Icons.add,
              tooltip: 'Aumentar',
              onPressed: enabled
                  ? () => _applyValue(_currentValue() + step)
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(56, 56),
          backgroundColor: Colors.white,
          foregroundColor: KosmosColors.textPrimary,
          side: const BorderSide(color: KosmosColors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Icon(icon, size: 24),
      ),
    );
  }
}
