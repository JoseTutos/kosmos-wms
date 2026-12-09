import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TarjetaInfo extends StatelessWidget {
  const TarjetaInfo({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
    this.backgroundColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final container = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? KosmosColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor ?? KosmosColors.border,
          width: borderColor != null ? 1.5 : 1,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return container;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: container,
      ),
    );
  }
}

class BadgeEstado extends StatelessWidget {
  const BadgeEstado({
    super.key,
    required this.texto,
    this.backgroundColor = KosmosColors.infoBg,
    this.textColor = KosmosColors.infoText,
    this.icono,
  });

  final String texto;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icono;

  factory BadgeEstado.porEstado(String estado) {
    final upper = estado.toUpperCase();
    return switch (upper) {
      'PROGRAMADO' || 'PENDIENTE_PICKING' => BadgeEstado(
          texto: _label(upper),
          backgroundColor: KosmosColors.infoBg,
          textColor: KosmosColors.infoText,
        ),
      'EN_RECEPCION' || 'EN_PROCESO' || 'EN_PICKING' || 'ABIERTO' => BadgeEstado(
          texto: _label(upper),
          backgroundColor: KosmosColors.warningBg,
          textColor: KosmosColors.warning,
        ),
      'RECIBIDO' ||
      'UBICADO' ||
      'CERRADO' ||
      'AFORADO' ||
      'DESPACHADO' ||
      'COMPLETA' ||
      'CONFIRMADO' =>
        BadgeEstado(
          texto: _label(upper),
          backgroundColor: KosmosColors.successBg,
          textColor: KosmosColors.success,
        ),
      'ANULADO' || 'CANCELADO' || 'CORTA' => BadgeEstado(
          texto: _label(upper),
          backgroundColor: KosmosColors.errorBg,
          textColor: KosmosColors.error,
        ),
      _ => BadgeEstado(
          texto: estado,
          backgroundColor: KosmosColors.background,
          textColor: KosmosColors.textSecondary,
        ),
    };
  }

  static String _label(String upper) {
    return switch (upper) {
      'PENDIENTE_PICKING' => 'Pendiente de picking',
      'EN_PICKING' => 'En picking',
      'EN_RECEPCION' => 'En recepción',
      'EN_PROCESO' => 'En proceso',
      'EN_AFORO' => 'En aforo',
      _ => upper.replaceAll('_', ' '),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 14, color: textColor),
            const SizedBox(width: 5),
          ],
          Text(
            texto,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class BarraProgreso extends StatelessWidget {
  const BarraProgreso({
    super.key,
    required this.etiqueta,
    required this.actual,
    required this.total,
    this.valorTexto,
    this.color,
  });

  final String etiqueta;
  final num actual;
  final num total;
  final String? valorTexto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (actual / total).clamp(0.0, 1.0);
    final activeColor = color ??
        (ratio >= 1.0 ? KosmosColors.success : KosmosColors.primaryBlue);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                etiqueta,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: KosmosColors.textSecondary,
                ),
              ),
            ),
            Text(
              valorTexto ?? '$actual / $total',
              style: KosmosTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: KosmosColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
            backgroundColor: KosmosColors.border.withValues(alpha: 0.5),
            valueColor: AlwaysStoppedAnimation<Color>(activeColor),
          ),
        ),
      ],
    );
  }
}
