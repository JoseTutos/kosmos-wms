import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/dialogo_confirmar.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/recepcion_provider.dart';

/// Modal / hoja de detalle de bulto con líneas, estado, pallet y anulación condicionada.
class BultoDetalleSheet extends StatelessWidget {
  const BultoDetalleSheet({
    super.key,
    required this.bulto,
    required this.blEnRecepcion,
  });

  final BultoModel bulto;
  final bool blEnRecepcion;

  static Future<void> mostrar(
    BuildContext context, {
    required BultoModel bulto,
    required bool blEnRecepcion,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KosmosColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => BultoDetalleSheet(
        bulto: bulto,
        blEnRecepcion: blEnRecepcion,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final puedeAnular = blEnRecepcion && bulto.esRecibido && isOnline;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bulto.codigo,
                      style: KosmosTypography.mono(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BadgeEstado.porEstado(bulto.estado),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TarjetaInfo(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoRow(
                      etiqueta: 'Peso bruto',
                      valor: KosmosFormatters.cantidad(
                        bulto.pesoBrutoKg,
                        unidad: 'kg',
                      ),
                    ),
                    const SizedBox(height: 6),
                    _InfoRow(
                      etiqueta: 'Pallet asociado',
                      valor: bulto.pallet ?? 'Sin pallet',
                      mono: bulto.pallet != null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Contenido del bulto',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...bulto.lineas.map(
                (l) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TarjetaInfo(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.sku,
                                style: KosmosTypography.mono(fontSize: 15),
                              ),
                              Text(
                                l.descripcion,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: KosmosColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          KosmosFormatters.cantidad(
                            l.cantidad,
                            unidad: l.unidad,
                          ),
                          style: KosmosTypography.mono(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              BotonGrande(
                texto: 'Reimprimir etiqueta',
                icono: Icons.print_outlined,
                variante: BotonVariante.secundario,
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(
                    '/etiquetas/reimprimir?codigo=${Uri.encodeComponent(bulto.codigo)}',
                  );
                },
              ),
              if (blEnRecepcion && bulto.esRecibido) ...[
                const SizedBox(height: 10),
                BotonGrande(
                  texto: 'Anular bulto',
                  icono: Icons.delete_outline,
                  variante: BotonVariante.peligro,
                  loading: provider.isBusy,
                  onPressed: puedeAnular
                      ? () async {
                          final confirm = await DialogoConfirmar.mostrar(
                            context,
                            titulo: 'Anular bulto ${bulto.codigo}',
                            mensaje:
                                'El bulto quedará ANULADO y dejará de contar en la recepción. Si está en un pallet abierto será retirado.',
                            confirmarTexto: 'Anular bulto',
                            destructivo: true,
                          );
                          if (!confirm || !context.mounted) return;
                          final updated =
                              await provider.anularBulto(bulto.codigo);
                          if (updated != null && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        }
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.etiqueta,
    required this.valor,
    this.mono = false,
  });

  final String etiqueta;
  final String valor;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(
            fontSize: 15,
            color: KosmosColors.textSecondary,
          ),
        ),
        Text(
          valor,
          style: mono
              ? KosmosTypography.mono(fontSize: 15.5)
              : const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: KosmosColors.textPrimary,
                ),
        ),
      ],
    );
  }
}
