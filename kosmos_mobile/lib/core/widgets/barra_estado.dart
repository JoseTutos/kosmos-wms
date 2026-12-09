import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shared/providers/session_provider.dart';
import '../../theme/app_theme.dart';
import '../network/connectivity_service.dart';
import 'banner_sin_conexion.dart';

/// Cabecera oscura estándar de Kosmos WMS con estado de conexión, escáner, operario y salida.
class BarraEstado extends StatelessWidget implements PreferredSizeWidget {
  const BarraEstado({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.showBack = true,
    this.showLogout = false,
    this.scannerReady = true,
    this.isSending = false,
    this.extraActions,
    this.onBack,
  });

  final String titulo;
  final String? subtitulo;
  final bool showBack;
  final bool showLogout;
  final bool scannerReady;
  final bool isSending;
  final List<Widget>? extraActions;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityService?>();
    final session = context.watch<SessionProvider?>();
    final isOnline = connectivity?.isOnline ?? true;
    final operatorName = session?.usuario?.nombre;

    return AppBar(
      backgroundColor: KosmosColors.headerDark,
      foregroundColor: Colors.white,
      toolbarHeight: 64,
      automaticallyImplyLeading: false,
      leading: showBack
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Volver',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            )
          : null,
      titleSpacing: showBack ? 4 : 16,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitulo != null && subtitulo!.isNotEmpty)
            Text(
              subtitulo!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFD1D5DB),
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
      actions: [
        _StatusChip(
          icon: isOnline ? Icons.cloud_done_outlined : Icons.cloud_off,
          label: isOnline ? 'En línea' : 'Sin red',
          color: isOnline ? KosmosColors.success : KosmosColors.error,
        ),
        const SizedBox(width: 6),
        if (MediaQuery.sizeOf(context).width >= 520) ...[
          _StatusChip(
            icon: isSending ? Icons.sync : Icons.qr_code_scanner,
            label: isSending
                ? 'Enviando'
                : (scannerReady ? 'Captura HID' : 'Sin captura'),
            color: isSending
                ? KosmosColors.warning
                : (scannerReady ? KosmosColors.primaryBlue : KosmosColors.disabled),
          ),
          const SizedBox(width: 6),
        ],
        if (operatorName != null && MediaQuery.sizeOf(context).width >= 680) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: Text(
                operatorName,
                style: const TextStyle(
                  color: Color(0xFFE5E7EB),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
        ...?extraActions,
        if (showLogout && session != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => session.logout(),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Salir'),
            ),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Scaffold unificado con BarraEstado + franja automática de sin conexión.
class KosmosScaffold extends StatelessWidget {
  const KosmosScaffold({
    super.key,
    required this.titulo,
    required this.body,
    this.subtitulo,
    this.showBack = true,
    this.showLogout = false,
    this.scannerReady = true,
    this.isSending = false,
    this.extraActions,
    this.onBack,
    this.bottomBar,
    this.floatingActionButton,
  });

  final String titulo;
  final String? subtitulo;
  final Widget body;
  final bool showBack;
  final bool showLogout;
  final bool scannerReady;
  final bool isSending;
  final List<Widget>? extraActions;
  final VoidCallback? onBack;
  final Widget? bottomBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityService?>();
    final isOnline = connectivity?.isOnline ?? true;
    final checking = connectivity?.checking ?? false;

    return Scaffold(
      backgroundColor: KosmosColors.background,
      appBar: BarraEstado(
        titulo: titulo,
        subtitulo: subtitulo,
        showBack: showBack,
        showLogout: showLogout,
        scannerReady: scannerReady,
        isSending: isSending,
        extraActions: extraActions,
        onBack: onBack,
      ),
      body: Column(
        children: [
          BannerSinConexion(
            isOnline: isOnline,
            checking: checking,
            onRetry: connectivity == null ? null : () => connectivity.checkNow(),
          ),
          Expanded(child: body),
        ],
      ),
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
    );
  }
}
