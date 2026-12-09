import 'dart:async';

import 'package:flutter/widgets.dart';

/// Temporizador configurable de cierre de sesión por inactividad (15 min por defecto).
class InactivityTracker {
  InactivityTracker({
    required Duration timeout,
    required VoidCallback onTimeout,
  })  : _timeout = timeout,
        _onTimeout = onTimeout;

  Duration _timeout;
  final VoidCallback _onTimeout;
  Timer? _timer;
  bool _active = false;

  Duration get timeout => _timeout;
  bool get isActive => _active;

  void updateTimeout(Duration nextTimeout) {
    _timeout = nextTimeout;
    if (_active) {
      reset();
    }
  }

  void start() {
    _active = true;
    reset();
  }

  void stop() {
    _active = false;
    _timer?.cancel();
    _timer = null;
  }

  void recordActivity() {
    if (!_active) return;
    reset();
  }

  void reset() {
    _timer?.cancel();
    if (!_active) return;
    _timer = Timer(_timeout, () {
      if (_active) {
        _onTimeout();
      }
    });
  }

  void dispose() {
    stop();
  }
}

/// Envuelve la aplicación para registrar actividad táctil o de teclado del operario.
class InactivityDetector extends StatelessWidget {
  const InactivityDetector({
    super.key,
    required this.tracker,
    required this.child,
  });

  final InactivityTracker tracker;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => tracker.recordActivity(),
      onPointerSignal: (_) => tracker.recordActivity(),
      child: child,
    );
  }
}
