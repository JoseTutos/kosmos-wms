import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/indicador_carga.dart';
import '../providers/picking_provider.dart';

/// Visualización en memoria de la Nota de Entrega oficial emitida en PDF (`GET /picking/{orden}/nota`).
class NotaEntregaPage extends StatefulWidget {
  const NotaEntregaPage({super.key, required this.ordenId});

  final int ordenId;

  @override
  State<NotaEntregaPage> createState() => _NotaEntregaPageState();
}

class _NotaEntregaPageState extends State<NotaEntregaPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PickingProvider>().cargarNotaPdf(widget.ordenId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PickingProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final bytes = provider.notaPdfBytes;
    final consecutivo = provider.orden?.consecutivo ?? 'ORDEN-${widget.ordenId}';

    return KosmosScaffold(
      titulo: 'Nota de Entrega',
      subtitulo: 'NOTA-$consecutivo.pdf',
      extraActions: [
        IconButton(
          tooltip: 'Recargar PDF oficial',
          onPressed: isOnline && !provider.loadingNota
              ? () => provider.cargarNotaPdf(widget.ordenId)
              : null,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: provider.loadingNota
          ? const IndicadorCarga(mensaje: 'Descargando Nota de Entrega PDF...')
          : provider.notaError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FranjaResultado(
                            resultado: ResultadoMensaje.error(
                              provider.notaError!,
                            ),
                          ),
                          const SizedBox(height: 14),
                          BotonGrande(
                            texto: 'Reintentar descarga',
                            icono: Icons.refresh,
                            onPressed: isOnline
                                ? () => provider.cargarNotaPdf(widget.ordenId)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : bytes == null || bytes.isEmpty
                  ? const EstadoVacio(
                      titulo: 'Documento PDF vacío',
                      icono: Icons.picture_as_pdf_outlined,
                    )
                  : PdfViewer.data(
                      bytes,
                      sourceName: 'NOTA-$consecutivo.pdf',
                    ),
    );
  }
}
