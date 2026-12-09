import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../scanner/camera_scanner_sheet.dart';
import 'boton_grande.dart';

/// Área unificada de escaneo (pistola HID + ingreso manual + respaldo por cámara).
class AreaEscaneo extends StatefulWidget {
  const AreaEscaneo({
    super.key,
    required this.onSubmitCode,
    this.titulo = 'Escanear código',
    this.hint = 'Escanee con la pistola o digite el código',
    this.enabled = true,
    this.isSending = false,
    this.lastScanFeedback = false,
    this.controller,
    this.onRestoreScannerFocus,
    this.allowManualSubmit = true,
  });

  final ValueChanged<String> onSubmitCode;
  final String titulo;
  final String hint;
  final bool enabled;
  final bool isSending;
  final bool lastScanFeedback;
  final TextEditingController? controller;
  final VoidCallback? onRestoreScannerFocus;
  final bool allowManualSubmit;

  @override
  State<AreaEscaneo> createState() => _AreaEscaneoState();
}

class _AreaEscaneoState extends State<AreaEscaneo> {
  late final TextEditingController _internalController;
  TextEditingController get _ctrl => widget.controller ?? _internalController;

  @override
  void initState() {
    super.initState();
    _internalController = TextEditingController();
  }

  @override
  void dispose() {
    _internalController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.enabled || widget.isSending) return;
    final code = _ctrl.text.trim();
    if (code.isEmpty) return;
    _ctrl.clear();
    FocusScope.of(context).unfocus();
    widget.onRestoreScannerFocus?.call();
    widget.onSubmitCode(code);
  }

  Future<void> _openCamera() async {
    if (!widget.enabled || widget.isSending) return;
    final scanned = await CameraScannerSheet.scan(context, title: widget.titulo);
    widget.onRestoreScannerFocus?.call();
    if (scanned != null && scanned.trim().isNotEmpty) {
      widget.onSubmitCode(scanned.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.lastScanFeedback
              ? KosmosColors.primaryBlue
              : KosmosColors.border,
          width: widget.lastScanFeedback ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                widget.isSending ? Icons.sync : Icons.qr_code_scanner,
                color: widget.enabled
                    ? KosmosColors.primaryBlue
                    : KosmosColors.disabled,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.titulo,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: KosmosColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: widget.isSending
                      ? KosmosColors.warningBg
                      : (widget.enabled
                          ? KosmosColors.infoBg
                          : KosmosColors.background),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  widget.isSending
                      ? 'Enviando...'
                      : (widget.lastScanFeedback
                          ? 'Lectura recibida'
                          : (widget.enabled
                              ? 'Listo para pistola HID'
                              : 'Bloqueado')),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: widget.isSending
                        ? KosmosColors.warning
                        : (widget.enabled
                            ? KosmosColors.infoText
                            : KosmosColors.disabled),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            enabled: widget.enabled && !widget.isSending,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.send,
            style: KosmosTypography.mono(fontSize: 16),
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.barcode_reader),
              suffixIcon: IconButton(
                onPressed: widget.enabled && !widget.isSending ? _submit : null,
                tooltip: 'Enviar código',
                icon: const Icon(Icons.send),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: BotonGrande(
                  texto: 'Usar la cámara',
                  icono: Icons.photo_camera_outlined,
                  variante: BotonVariante.secundario,
                  onPressed:
                      widget.enabled && !widget.isSending ? _openCamera : null,
                ),
              ),
              if (widget.allowManualSubmit) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: BotonGrande(
                    texto: 'Procesar',
                    icono: Icons.check,
                    loading: widget.isSending,
                    onPressed: widget.enabled ? _submit : null,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
