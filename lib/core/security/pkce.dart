import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PKCE nach RFC 7636 für die Anmeldung. Nur die Methode S256, „plain“ bewusst
/// nicht: Sie schützt nicht, wenn jemand den Anmeldecode abfängt.
class Pkce {
  Pkce._(this.verifier, this.challenge);

  /// Geheim. Verlässt das Gerät nur beim Einlösen des Codes direkt bei Google.
  final String verifier;
  final String challenge;
  String get method => 'S256';

  static final _unreserved = RegExp(r'^[A-Za-z0-9\-._~]{43,128}$');

  /// Neues Paar mit 256 Bit Zufall aus der sicheren Quelle des Systems.
  factory Pkce.create() {
    final v = randomUrlSafe(32);
    return Pkce._(v, challengeFor(v));
  }

  static String challengeFor(String verifier) {
    if (!_unreserved.hasMatch(verifier)) {
      throw ArgumentError('PKCE-Verifier muss 43 bis 128 erlaubte Zeichen haben');
    }
    return _b64(sha256.convert(ascii.encode(verifier)).bytes);
  }

  /// Zufälliger Wert gegen untergeschobene Anmeldungen (CSRF), 256 Bit.
  static String newState() => randomUrlSafe(32);

  static String randomUrlSafe(int bytes) {
    final r = Random.secure();
    return _b64(List<int>.generate(bytes, (_) => r.nextInt(256)));
  }

  static String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  @override
  String toString() => 'Pkce(S256, verifier: ***)';
}

/// Vergleich in gleichbleibender Zeit: Die Dauer verrät nicht, ab welchem
/// Zeichen sich zwei Werte unterscheiden.
bool constantTimeEquals(String a, String b) {
  final x = utf8.encode(a), y = utf8.encode(b);
  var diff = x.length ^ y.length;
  final n = max(x.length, y.length);
  for (var i = 0; i < n; i++) {
    diff |= (i < x.length ? x[i] : 0) ^ (i < y.length ? y[i] : 0);
  }
  return diff == 0;
}
