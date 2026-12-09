import 'dart:convert';
import 'dart:io';

import '../config/config_service.dart';
import 'etiqueta_model.dart';

class PrintResult {
  const PrintResult({
    required this.success,
    required this.message,
    this.printedCount = 0,
  });

  final bool success;
  final String message;
  final int printedCount;
}

abstract class ZplPrinterPort {
  Future<PrintResult> printLabel(EtiquetaZpl etiqueta);
  Future<PrintResult> printLabels(List<EtiquetaZpl> etiquetas);
  Future<PrintResult> printRawZpl(String zpl, {String? description});
}

/// Envía etiquetas ZPL (4×2 in, 203 dpi) generadas por Laravel vía socket TCP (puerto 9100).
/// Nunca genera códigos de identificación ni ZPL propios.
class ZplPrinterService implements ZplPrinterPort {
  ZplPrinterService({required ConfigService configService})
      : _configService = configService;

  final ConfigService _configService;

  @override
  Future<PrintResult> printLabel(EtiquetaZpl etiqueta) {
    return printLabels([etiqueta]);
  }

  @override
  Future<PrintResult> printLabels(List<EtiquetaZpl> etiquetas) async {
    if (etiquetas.isEmpty) {
      return const PrintResult(
        success: false,
        message: 'No hay etiquetas para imprimir.',
      );
    }

    final cfg = _configService.config;
    final ip = cfg.printerIp.trim();
    final port = cfg.printerPort;

    if (ip.isEmpty || port <= 0) {
      return const PrintResult(
        success: false,
        message:
            'Impresora ZPL no configurada. Revise la IP y el puerto en Configuración técnica.',
      );
    }

    Socket? socket;
    try {
      socket = await Socket.connect(
        ip,
        port,
        timeout: const Duration(seconds: 5),
      );
      var sent = 0;
      for (final etiqueta in etiquetas) {
        if (etiqueta.contenido.trim().isEmpty) continue;
        socket.add(utf8.encode(etiqueta.contenido));
        sent++;
      }
      await socket.flush();
      await socket.close();

      return PrintResult(
        success: true,
        printedCount: sent,
        message: sent == 1
            ? 'Etiqueta ${etiquetas.first.codigo} enviada a $ip:$port.'
            : '$sent etiquetas enviadas a $ip:$port.',
      );
    } on SocketException catch (e) {
      return PrintResult(
        success: false,
        message:
            'No se pudo conectar con la impresora ($ip:$port): ${e.message}',
      );
    } catch (e) {
      return PrintResult(
        success: false,
        message: 'Error al imprimir en $ip:$port: $e',
      );
    } finally {
      try {
        socket?.destroy();
      } catch (_) {}
    }
  }

  @override
  Future<PrintResult> printRawZpl(String zpl, {String? description}) {
    return printLabel(
      EtiquetaZpl(
        tipo: 'zpl',
        codigo: description ?? 'ETIQUETA',
        formato: 'ZPL',
        contenido: zpl,
      ),
    );
  }
}
