import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

enum BotonVariante { primario, secundario, peligro, exito }

/// Botón principal de trabajo en bodega (altura mínima 56 dp).
class BotonGrande extends StatelessWidget {
  const BotonGrande({
    super.key,
    required this.texto,
    required this.onPressed,
    this.icono,
    this.loading = false,
    this.variante = BotonVariante.primario,
    this.expand = true,
  });

  final String texto;
  final VoidCallback? onPressed;
  final IconData? icono;
  final bool loading;
  final BotonVariante variante;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = loading ? null : onPressed;
    final label = loading
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icono != null) ...[
                Icon(icono, size: 22),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    Widget button;
    switch (variante) {
      case BotonVariante.primario:
        button = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 56),
            backgroundColor: KosmosColors.primaryBlue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: KosmosColors.disabled,
            disabledForegroundColor: Colors.white,
          ),
          child: label,
        );
      case BotonVariante.peligro:
        button = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 56),
            backgroundColor: KosmosColors.error,
            foregroundColor: Colors.white,
            disabledBackgroundColor: KosmosColors.disabled,
            disabledForegroundColor: Colors.white,
          ),
          child: label,
        );
      case BotonVariante.exito:
        button = ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(88, 56),
            backgroundColor: KosmosColors.success,
            foregroundColor: Colors.white,
            disabledBackgroundColor: KosmosColors.disabled,
            disabledForegroundColor: Colors.white,
          ),
          child: label,
        );
      case BotonVariante.secundario:
        button = OutlinedButton(
          onPressed: effectiveOnPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(88, 56),
            foregroundColor: effectiveOnPressed == null
                ? KosmosColors.disabled
                : KosmosColors.primaryBlue,
            backgroundColor: Colors.white,
            side: BorderSide(
              color: effectiveOnPressed == null
                  ? KosmosColors.border
                  : KosmosColors.primaryBlue,
              width: 1.5,
            ),
          ),
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : label,
        );
    }

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
