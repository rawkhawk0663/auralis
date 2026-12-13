/// Macht Geheimnisse in Texten unkenntlich, bevor sie in ein Protokoll oder
/// auf den Bildschirm kommen.
class Redact {
  Redact._();

  static final _patterns = <RegExp>[
    // Zugangsschlüssel von Google (beginnen mit „ya29.“) und Refresh-Tokens („1//“).
    RegExp(r'ya29\.[0-9A-Za-z_\-\.]+'),
    RegExp(r'1//[0-9A-Za-z_\-]{20,}'),
    // Werte in Adressen und Formularen: code=…, access_token=…, refresh_token=…, code_verifier=…
    RegExp(r'((?:access_token|refresh_token|id_token|code_verifier|client_secret|code|token)["\x27]?\s*[=:]\s*["\x27]?)[^&\s"\x27,}]+', caseSensitive: false),
    // Kopfzeile „Authorization: Bearer …“
    RegExp(r'(Bearer\s+)[0-9A-Za-z_\-\.~+/=]+', caseSensitive: false),
  ];

  static String secrets(String text) {
    var out = text;
    for (final re in _patterns) {
      out = out.replaceAllMapped(re, (m) => m.groupCount >= 1 && m.group(1) != null ? '${m.group(1)}***' : '***');
    }
    return out;
  }
}
