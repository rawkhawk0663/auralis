import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../security/sanitize.dart';

/// Adressen zu YouTube Music (zum Öffnen im Browser oder Kopieren).
/// IDs werden geprüft; ungültige IDs ergeben keine Adresse.
class YouTubeLinks {
  YouTubeLinks._();

  /// Adressen, die Auralis im Browser öffnen darf.
  static const allowedHosts = {'www.youtube.com', 'youtube.com', 'm.youtube.com', 'music.youtube.com', 'youtu.be'};

  /// „Mag ich“-Sammlung in YouTube Music.
  static const likedPlaylist = 'LM';

  static Uri? track(String id) {
    final v = Sanitize.youtubeId(id);
    return v == null ? null : Uri.https('music.youtube.com', '/watch', {'v': v});
  }

  static Uri? playlist(String id) {
    final v = Sanitize.youtubeId(id);
    return v == null ? null : Uri.https('music.youtube.com', '/playlist', {'list': v});
  }

  /// Öffnet eine YouTube-Adresse im Standard-Browser; alles andere wird ignoriert.
  static bool open(Uri? u) {
    if (u == null || u.scheme != 'https' || u.userInfo.isNotEmpty || u.hasPort) return false;
    if (!allowedHosts.contains(u.host.toLowerCase())) return false;
    unawaited(launchUrl(u, mode: LaunchMode.externalApplication).catchError((Object _) => false));
    return true;
  }
}
