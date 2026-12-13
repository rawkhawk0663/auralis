import 'package:flutter/foundation.dart';

import 'device_settings.dart';

/// Auralis ist nur für Mitglieder von YouTube Premium gedacht.
///
/// Wichtig: Die offizielle YouTube-Schnittstelle verrät nicht, ob ein Konto
/// Premium hat. Deshalb bestätigt man es einmal selbst, und die Bestätigung
/// wird jährlich erneuert. Unabhängig davon spielt der offizielle YouTube-
/// Player (Paket 2) Werbung, wenn kein Premium besteht – Auralis umgeht nichts.
class PremiumGate extends ChangeNotifier {
  PremiumGate(this._settings);

  final DeviceSettings _settings;

  /// Nach dieser Zeit wird nochmals nachgefragt.
  static const validity = Duration(days: 365);

  /// Seite, auf der man sein Abo prüfen kann.
  static final membershipPage = Uri.parse('https://www.youtube.com/paid_memberships');

  DateTime? get confirmedAt => DateTime.tryParse(_settings.premiumConfirmedAt ?? '');

  bool isUnlocked([DateTime? now]) {
    final at = confirmedAt;
    if (at == null) return false;
    final t = (now ?? DateTime.now()).toUtc();
    // Ein Datum in der Zukunft (verstellte Uhr) gilt nicht.
    if (at.isAfter(t.add(const Duration(days: 1)))) return false;
    return t.difference(at) < validity;
  }

  Future<void> confirm() async {
    await _settings.setPremiumConfirmed(DateTime.now());
    notifyListeners();
  }

  Future<void> revoke() async {
    await _settings.setPremiumConfirmed(null);
    notifyListeners();
  }
}
