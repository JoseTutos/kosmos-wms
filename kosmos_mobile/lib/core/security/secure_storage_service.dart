import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacenamiento cifrado exclusivo para secretos (token Sanctum, PIN técnico, certificado CA público).
/// Nunca utiliza SharedPreferences para credenciales o tokens.
abstract class SecureStoragePort {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();

  Future<String?> readTechnicalPin();
  Future<void> writeTechnicalPin(String pin);

  Future<String?> readCaPem();
  Future<void> writeCaPem(String? pem);
}

class SecureStorageService implements SecureStoragePort {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  static const _keyToken = 'kosmos_sanctum_token';
  static const _keyTechPin = 'kosmos_technical_pin';
  static const _keyCaPem = 'kosmos_ca_public_pem';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _keyToken);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _keyToken, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _keyToken);

  @override
  Future<String?> readTechnicalPin() => _storage.read(key: _keyTechPin);

  @override
  Future<void> writeTechnicalPin(String pin) =>
      _storage.write(key: _keyTechPin, value: pin);

  @override
  Future<String?> readCaPem() => _storage.read(key: _keyCaPem);

  @override
  Future<void> writeCaPem(String? pem) {
    if (pem == null || pem.trim().isEmpty) {
      return _storage.delete(key: _keyCaPem);
    }
    return _storage.write(key: _keyCaPem, value: pem.trim());
  }
}
