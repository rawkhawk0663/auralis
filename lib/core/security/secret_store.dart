import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Ablage für Geheimnisse (der dauerhafte Zugang unter Windows).
/// Verschlüsselt mit Mitteln des Betriebssystems: Windows DPAPI (an das
/// Windows-Konto gebunden), Android Keystore.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class OsSecretStore implements SecretStore {
  OsSecretStore();
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Nur im Arbeitsspeicher (Tests, und wenn das System keinen sicheren Speicher hat).
class MemorySecretStore implements SecretStore {
  final _map = <String, String>{};
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
  @override
  Future<void> delete(String key) async => _map.remove(key);
}
