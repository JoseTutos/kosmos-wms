import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Franja roja fija cuando no hay conexión efectiva con el servidor.
class BannerSinConexion extends StatelessWidget {
  const BannerSinConexion({
    super.key,
    required this.isOnline,
    this.onRetry,
    this.checking = false,
  });

  final bool isOnline;
  final VoidCallback? onRetry;
  final bool checking;

  @override
  Widget build(BuildContext context) {
    if (isOnline) return const SizedBox.shrink();

    return Material(
      color: KosmosColors.error,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.wifi_off, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Sin conexión: no se registra nada hasta recuperarla',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: checking ? null : onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Reintentar'),
              ),
          ],
        ),
      ),
    );
  }
}
