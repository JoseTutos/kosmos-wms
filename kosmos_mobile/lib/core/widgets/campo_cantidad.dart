import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Campo numérico para cantidades/pesos que respeta UND (entero) o decimales (hasta 3).
class CampoCantidad extends StatelessWidget {
  const CampoCantidad({
    super.key,
    required this.controller,
    required this.label,
    this.entero = false,
    this.suffixText,
    this.errorText,
    this.enabled = true,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.hintText,
  });

  final TextEditingController controller;
  final String label;
  final bool entero;
  final String? suffixText;
  final String? errorText;
  final bool enabled;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      keyboardType: TextInputType.numberWithOptions(decimal: !entero),
      textInputAction: TextInputAction.done,
      style: KosmosTypography.mono(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      inputFormatters: [
        if (entero)
          FilteringTextInputFormatter.digitsOnly
        else
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        suffixText: suffixText,
        errorText: errorText,
      ),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
  }
}
