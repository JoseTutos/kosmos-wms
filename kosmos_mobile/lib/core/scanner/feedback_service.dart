import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// Retroalimentación sonora y háptica diferenciada para confirmaciones y rechazos del servidor.
/// Los sonidos se precargan al iniciar para evitar retrasos.
abstract class FeedbackPort {
  Future<void> preload();
  Future<void> playSuccess();
  Future<void> playError();
  void dispose();
}

class FeedbackService implements FeedbackPort {
  FeedbackService({
    AudioPlayer? okPlayer,
    AudioPlayer? errorPlayer,
  })  : _okPlayer = okPlayer,
        _errorPlayer = errorPlayer;

  AudioPlayer? _okPlayer;
  AudioPlayer? _errorPlayer;
  bool _preloaded = false;
  bool? _hasVibrator;

  @override
  Future<void> preload() async {
    if (_preloaded) return;
    _preloaded = true;
    try {
      _okPlayer ??= AudioPlayer();
      _errorPlayer ??= AudioPlayer();
      await _okPlayer!.setReleaseMode(ReleaseMode.stop);
      await _errorPlayer!.setReleaseMode(ReleaseMode.stop);
      await _okPlayer!.setSource(AssetSource('sounds/beep_ok.wav'));
      await _errorPlayer!.setSource(AssetSource('sounds/beep_error.wav'));
    } catch (_) {
      // En entorno de pruebas o sin audio disponible no debe fallar.
    }

    try {
      _hasVibrator = await Vibration.hasVibrator();
    } catch (_) {
      _hasVibrator = false;
    }
  }

  @override
  Future<void> playSuccess() async {
    await preload();
    try {
      await _okPlayer?.stop();
      await _okPlayer?.play(AssetSource('sounds/beep_ok.wav'));
    } catch (_) {}

    try {
      if (_hasVibrator == true) {
        await Vibration.vibrate(duration: 70, amplitude: 96);
      } else {
        await HapticFeedback.lightImpact();
      }
    } catch (_) {}
  }

  @override
  Future<void> playError() async {
    await preload();
    try {
      await _errorPlayer?.stop();
      await _errorPlayer?.play(AssetSource('sounds/beep_error.wav'));
    } catch (_) {}

    try {
      if (_hasVibrator == true) {
        await Vibration.vibrate(duration: 300, amplitude: 220);
      } else {
        await HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _okPlayer?.dispose();
    _errorPlayer?.dispose();
  }
}
