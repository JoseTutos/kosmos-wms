import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../models/picking_models.dart';

/// Muestra el avance real de seriales solicitados, confirmados y pendientes.
class SerialesCounter extends StatelessWidget {
  const SerialesCounter({
    super.key,
    required this.seriales,
    this.serialesTotal,
  });

  final List<OrdenSerial> seriales;
  final int? serialesTotal;

  @override
  Widget build(BuildContext context) {
    final total = serialesTotal ?? seriales.length;
    final confirmados = seriales.where((s) => s.confirmado).length;
    final pendientes = total - confirmados;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: KosmosColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: KosmosColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.qr_code, size: 17, color: KosmosColors.infoText),
              const SizedBox(width: 6),
              Text(
                'Seriales: $confirmados / $total confirmados ($pendientes pendientes)',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
            ],
          ),
          if (seriales.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: seriales.map((s) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: s.confirmado
                        ? KosmosColors.successBg
                        : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: s.confirmado
                          ? KosmosColors.success
                          : KosmosColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        s.confirmado
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 14,
                        color: s.confirmado
                            ? KosmosColors.success
                            : KosmosColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.codigo,
                        style: KosmosTypography.mono(
                          fontSize: 12.5,
                          color: s.confirmado
                              ? KosmosColors.success
                              : KosmosColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
