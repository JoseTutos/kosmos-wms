import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class IndicadorCarga extends StatelessWidget {
  const IndicadorCarga({
    super.key,
    this.mensaje = 'Cargando información...',
  });

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: KosmosColors.primaryBlue),
            const SizedBox(height: 16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: KosmosColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.icono = Icons.inbox_outlined,
    this.accionTexto,
    this.onAccion,
  });

  final String titulo;
  final String? subtitulo;
  final IconData icono;
  final String? accionTexto;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 52, color: KosmosColors.disabled),
            const SizedBox(height: 12),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: KosmosColors.textPrimary,
              ),
            ),
            if (subtitulo != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitulo!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: KosmosColors.textSecondary,
                ),
              ),
            ],
            if (accionTexto != null && onAccion != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onAccion,
                icon: const Icon(Icons.refresh),
                label: Text(accionTexto!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class DialogoConfirmar {
  static Future<bool> mostrar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    String confirmarTexto = 'Confirmar',
    String cancelarTexto = 'Cancelar',
    bool destructivo = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(
          titulo,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        content: Text(
          mensaje,
          style: const TextStyle(fontSize: 16, color: KosmosColors.textPrimary),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: OutlinedButton.styleFrom(minimumSize: const Size(96, 48)),
            child: Text(cancelarTexto),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(110, 48),
              backgroundColor:
                  destructivo ? KosmosColors.error : KosmosColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            child: Text(confirmarTexto),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
