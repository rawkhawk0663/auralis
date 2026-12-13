/// Alles, was von aussen kommt (Antworten von YouTube, Eingaben, Links), läuft
/// hier durch, bevor es angezeigt oder weiterverwendet wird.
class Sanitize {
  Sanitize._();

  static final _youtubeId = RegExp(r'^[A-Za-z0-9_\-]{1,64}$');

  static bool _drop(int c) =>
      c < 0x20 || (c >= 0x7F && c < 0xA0) || // Steuerzeichen
      (c >= 0x202A && c <= 0x202E) || (c >= 0x2066 && c <= 0x2069) || // Schreibrichtung umkehren
      c == 0x200E || c == 0x200F || c == 0xFEFF;

  /// Ohne Steuerzeichen und Schreibrichtungs-Tricks, höchstens [maxLength] Zeichen.
  static String text(String? input, {int maxLength = 300}) {
    if (input == null || input.isEmpty) return '';
    final b = StringBuffer();
    var n = 0;
    for (final r in input.runes) {
      if (n >= maxLength) break;
      if (_drop(r)) continue;
      b.writeCharCode(r);
      n++;
    }
    return b.toString().trim();
  }

  /// Video- oder Playlist-ID; alles andere wird verworfen.
  static String? youtubeId(String? input) => input != null && _youtubeId.hasMatch(input) ? input : null;

  /// Suchbegriff: höchstens 100 Zeichen.
  static String searchQuery(String input) => text(input, maxLength: 100);

  /// Nur https-Adressen zu ausdrücklich erlaubten Hosts, ohne Zugangsdaten und Ports.
  static Uri? httpsUrl(String? input, Set<String> allowedHosts) {
    if (input == null || input.length > 2048) return null;
    final u = Uri.tryParse(input);
    if (u == null || u.scheme != 'https' || u.userInfo.isNotEmpty || u.hasPort) return null;
    return allowedHosts.contains(u.host.toLowerCase()) ? u : null;
  }
}
