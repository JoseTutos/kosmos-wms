import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Captura códigos de pistola Bluetooth en modo teclado HID (terminador Enter).
///
/// - Diferencia ritmo de escaneo (< 50 ms entre caracteres) de digitación manual.
/// - Mantiene el foco en un nodo sin teclado virtual cuando el operario no edita otro campo.
/// - No procesa códigos duplicados mientras [isBusy] es true.
/// - Permite recuperar el foco tras cerrar diálogos o completar operaciones.
class HidScannerListener extends StatefulWidget {
  const HidScannerListener({
    super.key,
    required this.onScan,
    required this.child,
    this.enabled = true,
    this.isBusy = false,
    this.maxInterKeyDelayMs = 50,
    this.minBarcodeLength = 3,
    this.focusNode,
    this.onScanReceivedFeedback,
  });

  final ValueChanged<String> onScan;
  final Widget child;
  final bool enabled;
  final bool isBusy;
  final int maxInterKeyDelayMs;
  final int minBarcodeLength;
  final FocusNode? focusNode;
  final VoidCallback? onScanReceivedFeedback;

  @override
  State<HidScannerListener> createState() => HidScannerListenerState();
}

class HidScannerListenerState extends State<HidScannerListener> {
  late final FocusNode _internalFocusNode;
  final StringBuffer _buffer = StringBuffer();
  DateTime? _lastKeyTime;
  String? _lastCode;
  DateTime? _lastEmitTime;

  FocusNode get _effectiveFocusNode => widget.focusNode ?? _internalFocusNode;

  @override
  void initState() {
    super.initState();
    _internalFocusNode = FocusNode(debugLabel: 'HidScannerFocus');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      requestScannerFocus();
    });
  }

  @override
  void didUpdateWidget(covariant HidScannerListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isBusy && !widget.isBusy && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        requestScannerFocus();
      });
    }
  }

  /// Recupera el foco para continuar escaneando sin abrir el teclado virtual.
  void requestScannerFocus() {
    if (!mounted || !widget.enabled) return;
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || primary == FocusManager.instance.rootScope) {
      _effectiveFocusNode.requestFocus();
    }
  }

  /// Fuerza el foco de escaneo incluso después de cerrar diálogos o enviar formularios.
  void forceScannerFocus() {
    if (!mounted || !widget.enabled) return;
    _effectiveFocusNode.requestFocus();
  }

  void _resetBuffer() {
    _buffer.clear();
    _lastKeyTime = null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled || widget.isBusy) {
      return KeyEventResult.ignored;
    }

    // Si hay un EditableText enfocado (cantidades, pesos, observaciones, etc.), no interferir.
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null &&
        primary != _effectiveFocusNode &&
        primary.context?.widget is EditableText) {
      return KeyEventResult.ignored;
    }

    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final now = DateTime.now();

    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      final code = _buffer.toString().trim();
      _resetBuffer();
      if (code.length >= widget.minBarcodeLength) {
        _emit(code);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    final char = event.character;
    if (char == null || char.isEmpty || char == '\n' || char == '\r') {
      return KeyEventResult.ignored;
    }

    final codeUnit = char.codeUnitAt(0);
    if (codeUnit < 32) {
      return KeyEventResult.ignored;
    }

    if (_lastKeyTime != null) {
      final deltaMs = now.difference(_lastKeyTime!).inMilliseconds;
      if (deltaMs > widget.maxInterKeyDelayMs) {
        _buffer.clear();
      }
    }

    _buffer.write(char);
    _lastKeyTime = now;
    return KeyEventResult.handled;
  }

  void _emit(String code) {
    final now = DateTime.now();
    // Evita doble disparo inmediato de la misma etiqueta (< 600 ms).
    if (_lastCode == code &&
        _lastEmitTime != null &&
        now.difference(_lastEmitTime!).inMilliseconds < 600) {
      return;
    }
    _lastCode = code;
    _lastEmitTime = now;
    widget.onScanReceivedFeedback?.call();
    widget.onScan(code);
  }

  @override
  void dispose() {
    _internalFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _effectiveFocusNode,
      autofocus: widget.enabled,
      onKeyEvent: _handleKeyEvent,
      child: widget.child,
    );
  }
}
