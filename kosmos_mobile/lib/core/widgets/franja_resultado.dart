import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

enum ResultadoTipo { exito, error, advertencia, info }

class ResultadoMensaje {
  const ResultadoMensaje({
    required this.tipo,
    required this.mensaje,
    this.codigoTecnico,
    this.detalle,
  });

  final ResultadoTipo tipo;
  final String mensaje;
  final String? codigoTecnico;
  final String? detalle;

  factory ResultadoMensaje.exito(String mensaje, {String? detalle}) =>
      ResultadoMensaje(
        tipo: ResultadoTipo.exito,
        mensaje: mensaje,
        detalle: detalle,
      );

  factory ResultadoMensaje.error(
    String mensaje, {
    String? codigo,
    String? detalle,
  }) =>
      ResultadoMensaje(
        tipo: ResultadoTipo.error,
        mensaje: mensaje,
        codigoTecnico: codigo,
        detalle: detalle,
      );

  factory ResultadoMensaje.advertencia(
    String mensaje, {
    String? codigo,
    String? detalle,
  }) =>
      ResultadoMensaje(
        tipo: ResultadoTipo.advertencia,
        mensaje: mensaje,
        codigoTecnico: codigo,
        detalle: detalle,
      );

  factory ResultadoMensaje.info(String mensaje, {String? detalle}) =>
      ResultadoMensaje(
        tipo: ResultadoTipo.info,
        mensaje: mensaje,
        detalle: detalle,
      );
}

/// Franja fija de resultado (verde confirmación, rojo rechazo, naranja advertencia).
class FranjaResultado extends StatelessWidget {
  const FranjaResultado({
    super.key,
    required this.resultado,
    this.onCerrar,
    this.accionTexto,
    this.onAccion,
  });

  final ResultadoMensaje? resultado;
  final VoidCallback? onCerrar;
  final String? accionTexto;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    final item = resultado;
    if (item == null) return const SizedBox.shrink();

    final (bg, fg, icon) = switch (item.tipo) {
      ResultadoTipo.exito => (
          KosmosColors.successBg,
          KosmosColors.success,
          Icons.check_circle_outline,
        ),
      ResultadoTipo.error => (
          KosmosColors.errorBg,
          KosmosColors.error,
          Icons.error_outline,
        ),
      ResultadoTipo.advertencia => (
          KosmosColors.warningBg,
          KosmosColors.warning,
          Icons.warning_amber_rounded,
        ),
      ResultadoTipo.info => (
          KosmosColors.infoBg,
          KosmosColors.infoText,
          Icons.info_outline,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: fg.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.mensaje,
                  style: TextStyle(
                    color: fg,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (item.detalle != null && item.detalle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.detalle!,
                    style: TextStyle(color: fg, fontSize: 14),
                  ),
                ],
                if (item.codigoTecnico != null &&
                    item.codigoTecnico!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Código: ${item.codigoTecnico}',
                    style: KosmosTypography.mono(
                      fontSize: 12.5,
                      color: fg.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                if (accionTexto != null && onAccion != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onAccion,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(80, 40),
                      foregroundColor: fg,
                      side: BorderSide(color: fg),
                      backgroundColor: Colors.white,
                    ),
                    child: Text(accionTexto!),
                  ),
                ],
              ],
            ),
          ),
          if (onCerrar != null)
            IconButton(
              onPressed: onCerrar,
              icon: Icon(Icons.close, color: fg, size: 20),
              tooltip: 'Ocultar mensaje',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
