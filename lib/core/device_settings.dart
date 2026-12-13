import 'package:material_ui/material_ui.dart';

import '../app/l10n.dart';
import 'store/json_file.dart';

/// Einstellungen nur für dieses Gerät: Darstellung, Sprache, Premium-Bestätigung,
/// Lautstärke. Hier stehen bewusst KEINE Zugangsschlüssel – die liegen
/// verschlüsselt im [SecretStore] bzw. bei den Google Play-Diensten.
class DeviceSettings {
  DeviceSettings(this._file);

  final JsonFile _file;
  Map<String, dynamic> _data = {};

  Future<void> load() async => _data = await _file.read();

  Future<void> _save() => _file.write(_data);

  ThemeMode get themeMode => switch (_data['themeMode']) {
    'light' => ThemeMode.light,
    'system' => ThemeMode.system,
    _ => ThemeMode.dark, // Musik-Apps starten dunkel
  };

  Future<void> setThemeMode(ThemeMode m) {
    _data['themeMode'] = switch (m) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _save();
  }

  /// Gewählte Sprache (null = wie das System).
  AppLanguage? get language => AppLanguage.fromCode(_data['language'] as String?);

  Future<void> setLanguage(AppLanguage? l) {
    if (l == null) {
      _data.remove('language');
    } else {
      _data['language'] = l.name;
    }
    return _save();
  }

  /// Wann bestätigt wurde, dass ein YouTube-Premium-Abo besteht (UTC, ISO).
  String? get premiumConfirmedAt => _data['premiumConfirmedAt'] as String?;

  Future<void> setPremiumConfirmed(DateTime? at) {
    if (at == null) {
      _data.remove('premiumConfirmedAt');
    } else {
      _data['premiumConfirmedAt'] = at.toUtc().toIso8601String();
    }
    return _save();
  }

  /// War jemand angemeldet? (Android: dann beim Start still erneuern.)
  bool get wasSignedIn => _data['wasSignedIn'] == true;

  Future<void> setWasSignedIn(bool v) {
    _data['wasSignedIn'] = v;
    return _save();
  }

  /// Lautstärke 0..1.
  double get volume => ((_data['volume'] as num?)?.toDouble() ?? 0.7).clamp(0.0, 1.0);

  Future<void> setVolume(double v) {
    _data['volume'] = v.clamp(0.0, 1.0);
    return _save();
  }
}
