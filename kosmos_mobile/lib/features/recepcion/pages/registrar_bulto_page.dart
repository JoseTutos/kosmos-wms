import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/scanner/camera_scanner_sheet.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/barra_estado.dart';
import '../../../core/widgets/boton_grande.dart';
import '../../../core/widgets/campo_cantidad.dart';
import '../../../core/widgets/franja_resultado.dart';
import '../../../core/widgets/impresion_resultado_dialog.dart';
import '../../../core/widgets/selector_numerico.dart';
import '../../../core/widgets/tarjeta_info.dart';
import '../../../core/printing/zpl_printer_service.dart';
import '../../../theme/app_theme.dart';
import '../models/recepcion_models.dart';
import '../providers/recepcion_provider.dart';

class _LineaDraft {
  _LineaDraft({this.productoId}) : cantidadCtrl = TextEditingController();

  int? productoId;
  final TextEditingController cantidadCtrl;

  void dispose() => cantidadCtrl.dispose();
}

/// Formulario reutilizable para registrar un bulto (o N idénticos) en un BL EN_RECEPCION.
class RegistrarBultoForm extends StatefulWidget {
  const RegistrarBultoForm({
    super.key,
    required this.recepcion,
    this.palletInicial,
    this.onGuardado,
  });

  final BlRecepcion recepcion;
  final String? palletInicial;
  final VoidCallback? onGuardado;

  @override
  State<RegistrarBultoForm> createState() => _RegistrarBultoFormState();
}

class _RegistrarBultoFormState extends State<RegistrarBultoForm> {
  final _pesoCtrl = TextEditingController();
  final _repetirCtrl = TextEditingController(text: '1');
  final _palletCtrl = TextEditingController();
  final List<_LineaDraft> _lineas = [];

  String? _localError;
  String? _idempotencyKey;

  @override
  void initState() {
    super.initState();
    if (widget.palletInicial != null) {
      _palletCtrl.text = widget.palletInicial!;
    }
    _agregarLinea();
  }

  @override
  void dispose() {
    _pesoCtrl.dispose();
    _repetirCtrl.dispose();
    _palletCtrl.dispose();
    for (final l in _lineas) {
      l.dispose();
    }
    super.dispose();
  }

  void _agregarLinea() {
    final productos = widget.recepcion.productos;
    final usados = _lineas.map((l) => l.productoId).whereType<int>().toSet();
    final disponible =
        productos.where((p) => !usados.contains(p.productoId)).firstOrNull;
    setState(() {
      _lineas.add(_LineaDraft(productoId: disponible?.productoId));
    });
  }

  void _retirarLinea(int index) {
    if (_lineas.length <= 1) return;
    setState(() {
      final removed = _lineas.removeAt(index);
      removed.dispose();
    });
  }

  ProductoManifiesto? _productoDe(int? id) {
    if (id == null) return null;
    for (final p in widget.recepcion.productos) {
      if (p.productoId == id) return p;
    }
    return null;
  }

  Future<void> _guardar() async {
    setState(() => _localError = null);

    final pesoStr = KosmosFormatters.toApiDecimal(_pesoCtrl.text);
    final peso = double.tryParse(pesoStr);
    if (peso == null || peso <= 0) {
      setState(() => _localError = 'Ingrese un peso bruto mayor a 0 kg.');
      return;
    }

    final repetir = int.tryParse(_repetirCtrl.text.trim()) ?? 0;
    if (repetir < 1 || repetir > 50) {
      setState(() => _localError = 'Repeticiones válidas entre 1 y 50.');
      return;
    }

    final ids = <int>{};
    final payloadLineas = <Map<String, dynamic>>[];

    for (var i = 0; i < _lineas.length; i++) {
      final draft = _lineas[i];
      if (draft.productoId == null) {
        setState(
          () => _localError = 'Seleccione el producto de la línea ${i + 1}.',
        );
        return;
      }
      if (!ids.add(draft.productoId!)) {
        setState(
          () => _localError =
              'No puede repetir el mismo producto en el mismo bulto.',
        );
        return;
      }

      final prod = _productoDe(draft.productoId);
      final cantStr = KosmosFormatters.toApiDecimal(draft.cantidadCtrl.text);
      final cant = double.tryParse(cantStr);
      if (cant == null || cant <= 0) {
        setState(
          () => _localError =
              'Ingrese una cantidad mayor a 0 en la línea ${i + 1}.',
        );
        return;
      }
      if (prod != null && prod.esEntero && cant != cant.roundToDouble()) {
        setState(
          () => _localError =
              'El producto ${prod.sku} es UND y solo acepta cantidades enteras.',
        );
        return;
      }

      payloadLineas.add({
        'producto_id': draft.productoId,
        'cantidad': cantStr,
      });
    }

    _idempotencyKey ??= const Uuid().v4();

    final provider = context.read<RecepcionProvider>();
    final printer = context.read<ZplPrinterPort>();

    final outcome = await provider.registrarBultos(
      blId: widget.recepcion.blId,
      pesoBrutoKg: pesoStr,
      lineas: payloadLineas,
      repetir: repetir,
      pallet: _palletCtrl.text.trim().isEmpty ? null : _palletCtrl.text.trim(),
      idempotencyKey: _idempotencyKey,
    );

    if (outcome != null) {
      _idempotencyKey = null;
      _pesoCtrl.clear();
      _repetirCtrl.text = '1';
      for (final l in _lineas) {
        l.cantidadCtrl.clear();
      }

      if (mounted) {
        await ImpresionResultadoDialog.mostrar(
          context,
          titulo: 'Bulto registrado',
          mensajeGuardado: outcome.resultado.bultos.length == 1
              ? 'Se registró el bulto ${outcome.resultado.bultos.first.codigo}.'
              : 'Se registraron ${outcome.resultado.bultos.length} bultos idénticos.',
          etiquetas: outcome.resultado.etiquetas,
          initialPrintResult: outcome.printResult,
          printer: printer,
        );
        widget.onGuardado?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final productos = widget.recepcion.productos;
    final enRecepcion = widget.recepcion.estaEnRecepcion;

    return TarjetaInfo(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Registrar bulto',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: KosmosColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (_localError != null) ...[
            FranjaResultado(
              resultado: ResultadoMensaje.error(_localError!),
              onCerrar: () => setState(() => _localError = null),
            ),
            const SizedBox(height: 10),
          ],
          if (provider.fieldErrors.isNotEmpty) ...[
            FranjaResultado(
              resultado: ResultadoMensaje.error(
                provider.fieldErrors.values.expand((e) => e).join('\n'),
                codigo: 'VALIDACION',
              ),
            ),
            const SizedBox(height: 10),
          ],
          ...List.generate(_lineas.length, (idx) {
            final draft = _lineas[idx];
            final prod = _productoDe(draft.productoId);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KosmosColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: KosmosColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'Línea ${idx + 1}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: KosmosColors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      if (_lineas.length > 1)
                        TextButton.icon(
                          onPressed: provider.isBusy
                              ? null
                              : () => _retirarLinea(idx),
                          icon: const Icon(Icons.remove_circle_outline, size: 18),
                          label: const Text('Quitar'),
                          style: TextButton.styleFrom(
                            foregroundColor: KosmosColors.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    value: draft.productoId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Producto del BL',
                    ),
                    items: productos
                        .map(
                          (p) => DropdownMenuItem<int>(
                            value: p.productoId,
                            child: Text(
                              '${p.sku} · ${p.descripcion} (${p.unidad})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: provider.isBusy
                        ? null
                        : (val) => setState(() => draft.productoId = val),
                  ),
                  const SizedBox(height: 10),
                  CampoCantidad(
                    controller: draft.cantidadCtrl,
                    label: 'Cantidad',
                    entero: prod?.esEntero ?? true,
                    suffixText: prod?.unidad ?? 'UND',
                    enabled: !provider.isBusy && enRecepcion,
                    hintText: prod?.esEntero == true ? 'Ej: 10' : 'Ej: 2.5',
                  ),
                ],
              ),
            );
          }),
          if (_lineas.length < productos.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: provider.isBusy || !enRecepcion ? null : _agregarLinea,
                icon: const Icon(Icons.add),
                label: const Text('Agregar producto (bulto mixto)'),
              ),
            ),
          CampoCantidad(
            controller: _pesoCtrl,
            label: 'Peso bruto (kg)',
            entero: false,
            suffixText: 'kg',
            enabled: !provider.isBusy && enRecepcion,
            hintText: 'Ej: 25.5',
          ),
          const SizedBox(height: 12),
          SelectorNumerico(
            controller: _repetirCtrl,
            label: 'Repetir bulto (×N idénticos)',
            entero: true,
            min: 1,
            max: 50,
            enabled: !provider.isBusy && enRecepcion,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _palletCtrl,
            enabled: !provider.isBusy && enRecepcion,
            textCapitalization: TextCapitalization.characters,
            style: KosmosTypography.mono(fontSize: 15.5),
            decoration: InputDecoration(
              labelText: 'Pallet abierto opcional (PLT-...)',
              hintText: 'Si se deja vacío se arma luego',
              suffixIcon: IconButton(
                tooltip: 'Escanear pallet con cámara',
                onPressed: provider.isBusy || !enRecepcion
                    ? null
                    : () async {
                        final code = await CameraScannerSheet.scan(
                          context,
                          title: 'Escanear pallet abierto',
                        );
                        if (code != null && code.trim().isNotEmpty) {
                          _palletCtrl.text = code.trim().toUpperCase();
                        }
                      },
                icon: const Icon(Icons.photo_camera_outlined),
              ),
            ),
          ),
          const SizedBox(height: 16),
          BotonGrande(
            texto: 'Guardar e imprimir etiqueta',
            icono: Icons.save_outlined,
            loading: provider.isBusy,
            onPressed: isOnline && enRecepcion ? _guardar : null,
          ),
        ],
      ),
    );
  }
}

/// Pantalla dedicada en teléfono para registrar un bulto.
class RegistrarBultoPage extends StatefulWidget {
  const RegistrarBultoPage({super.key, required this.blId});

  final int blId;

  @override
  State<RegistrarBultoPage> createState() => _RegistrarBultoPageState();
}

class _RegistrarBultoPageState extends State<RegistrarBultoPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<RecepcionProvider>();
      if (p.recepcion == null || p.recepcion!.blId != widget.blId) {
        p.cargarRecepcion(widget.blId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RecepcionProvider>();
    final rec = provider.recepcion;

    return KosmosScaffold(
      titulo: 'Registrar bulto',
      subtitulo: rec != null ? 'BL ${rec.numeroBl}' : null,
      body: rec == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (provider.banner != null) ...[
                    FranjaResultado(
                      resultado: provider.banner,
                      onCerrar: provider.clearBanner,
                    ),
                    const SizedBox(height: 12),
                  ],
                  RegistrarBultoForm(
                    recepcion: rec,
                    onGuardado: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
    );
  }
}
