import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/hid_scanner_listener.dart';
import '../../../core/widgets/area_escaneo.dart';
import '../../../core/widgets/badge_estado.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../theme/app_theme.dart';
import '../models/motivo_reimpresion.dart';
import '../providers/etiqueta_provider.dart';

/// Reimpresión móvil de etiquetas ZPL para bultos o pallets (`POST /api/v1/etiquetas/reimprimir`).
class ReimprimirPage extends StatefulWidget {
  const ReimprimirPage({super.key, this.codigoInicial});

  final String? codigoInicial;

  @override
  State<ReimprimirPage> createState() => _ReimprimirPageState();
}

class _ReimprimirPageState extends State<ReimprimirPage> {
  final GlobalKey<HidScannerListenerState> _scannerKey = GlobalKey();
  final _detalleCtrl = TextEditingController();
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<EtiquetaProvider>();
      provider.reset();
      if (widget.codigoInicial != null && widget.codigoInicial!.isNotEmpty) {
        provider.identificarCodigo(widget.codigoInicial!);
      }
    });
  }

  @override
  void dispose() {
    _detalleCtrl.dispose();
    super.dispose();
  }

  Future<void> _onScan(String code) async {
    _idempotencyKey = null;
    await context.read<EtiquetaProvider>().identificarCodigo(code);
    _scannerKey.currentState?.forceScannerFocus();
  }

  Future<void> _reimprimir() async {
    _idempotencyKey ??= const Uuid().v4();
    final provider = context.read<EtiquetaProvider>();
    final ok = await provider.reimprimir(idempotencyKey: _idempotencyKey);
    if (ok) {
      _idempotencyKey = null;
    }
    _scannerKey.currentState?.forceScannerFocus();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EtiquetaProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final item = provider.identificado;
    final printFailed = provider.ultimoPrintResult != null &&
        !provider.ultimoPrintResult!.success;

    return HidScannerListener(
      key: _scannerKey,
      enabled: isOnline,
      isBusy: provider.isBusy,
      onScan: _onScan,
      child: KosmosScaffold(
        titulo: 'Reimprimir etiqueta',
        subtitulo: 'Solo bultos (BUL) y pallets (PLT)',
        isSending: provider.isBusy,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AreaEscaneo(
                    titulo: 'Escanear o digitar etiqueta',
                    hint: 'BUL-DDMMAA-0000 o PLT-DDMMAA-0000',
                    enabled: isOnline,
                    isSending: provider.isBusy,
                    onSubmitCode: _onScan,
                    onRestoreScannerFocus: () =>
                        _scannerKey.currentState?.forceScannerFocus(),
                  ),
                  if (provider.banner != null) ...[
                    const SizedBox(height: 12),
                    FranjaResultado(
                      resultado: provider.banner,
                      accionTexto:
                          printFailed ? 'Reintentar impresión' : null,
                      onAccion: printFailed
                          ? provider.reintentarImpresionLocal
                          : null,
                    ),
                  ],
                  if (item != null) ...[
                    const SizedBox(height: 14),
                    TarjetaInfo(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BadgeEstado(
                                texto: item.tipo.toUpperCase(),
                                backgroundColor: KosmosColors.infoBg,
                                textColor: KosmosColors.infoText,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.codigo,
                                  style: KosmosTypography.mono(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (item.datos['estado'] != null)
                                BadgeEstado.porEstado(
                                  item.datos['estado'].toString(),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (item.datos['bl'] is Map)
                            Text(
                              'BL: ${item.datos['bl']['numero_bl']}',
                              style: KosmosTypography.mono(
                                fontSize: 15,
                                color: KosmosColors.textSecondary,
                              ),
                            ),
                          if (item.isBulto && item.datos['pallet'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Pallet: ${item.datos['pallet']}',
                                style: KosmosTypography.mono(
                                  fontSize: 14.5,
                                  color: KosmosColors.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TarjetaInfo(
                      borderColor: provider.motivoRequeridoPorServidor
                          ? KosmosColors.error
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Motivo de reimpresión',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: KosmosColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Si la etiqueta acaba de crearse y la impresora falló en el alta, el servidor puede autorizar sin motivo dentro de la ventana inicial.',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: KosmosColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Sin motivo (ventana inicial)'),
                                selected: provider.motivo == null,
                                onSelected: provider.isBusy
                                    ? null
                                    : (_) => provider.setMotivo(null),
                              ),
                              ...MotivoReimpresion.values.map(
                                (m) => ChoiceChip(
                                  label: Text(m.etiqueta),
                                  selected: provider.motivo == m,
                                  onSelected: provider.isBusy
                                      ? null
                                      : (_) => provider.setMotivo(m),
                                ),
                              ),
                            ],
                          ),
                          if (provider.motivo == MotivoReimpresion.otro) ...[
                            const SizedBox(height: 12),
                            TextField(
                              controller: _detalleCtrl,
                              enabled: !provider.isBusy,
                              maxLength: 200,
                              decoration: const InputDecoration(
                                labelText: 'Detalle obligatorio del motivo',
                                hintText: 'Explique por qué se reimprime...',
                              ),
                              onChanged: provider.setDetalle,
                            ),
                          ],
                          const SizedBox(height: 16),
                          BotonGrande(
                            texto: 'Reimprimir etiqueta ZPL',
                            icono: Icons.print,
                            loading: provider.isBusy,
                            onPressed: isOnline ? _reimprimir : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
