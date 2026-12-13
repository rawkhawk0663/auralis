import 'dart:convert';

import '../security/sanitize.dart';

/// Absender, mit dem sich Auralis beim offiziellen YouTube-Player ausweist.
///
/// YouTube verlangt von Apps mit eingebettetem Player eine https-Adresse mit
/// der App-Kennung als „Referer“ (sonst Fehler 153). Die Player-Seite wird
/// deshalb unter genau dieser Adresse geladen.
const playerOrigin = 'https://app.auralis.auralis';
const playerHost = 'app.auralis.auralis';
const playerPageName = 'player.html';

/// Wie die Player-Seite Nachrichten an die App schickt.
enum PlayerBridge {
  /// Windows (WebView2): `window.chrome.webview.postMessage`.
  windows('window.chrome.webview.postMessage'),

  /// Android (WebView): JavaScript-Kanal `AuralisBridge`.
  android('AuralisBridge.postMessage');

  const PlayerBridge(this.call);
  final String call;
}

/// Zustand des YouTube-Players (Werte der IFrame-API).
enum YtState {
  unstarted(-1),
  ended(0),
  playing(1),
  paused(2),
  buffering(3),
  cued(5);

  const YtState(this.code);
  final int code;

  static YtState? of(int code) {
    for (final s in values) {
      if (s.code == code) return s;
    }
    return null;
  }
}

/// Nachricht der Player-Seite an die App. Alles, was nicht genau passt, wird
/// verworfen: Die Seite läuft zwar mit eigenem Inhalt, lädt aber fremden Code
/// (den Player von YouTube).
sealed class PlayerMessage {
  const PlayerMessage();

  static const maxLength = 512;

  static PlayerMessage? parse(Object? raw) {
    if (raw is! String || raw.isEmpty || raw.length > maxLength) return null;
    final Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    if (data is! Map || data.length > 4) return null;
    switch (data['t']) {
      case 'ready':
        return const PlayerReady();
      case 'state':
        final s = data['s'];
        final state = s is int ? YtState.of(s) : null;
        return state == null ? null : PlayerStateChanged(state);
      case 'time':
        final p = _seconds(data['p']);
        final d = _seconds(data['d']);
        return p == null || d == null ? null : PlayerTime(p, d);
      case 'error':
        final c = data['c'];
        return c is int && c >= 0 && c < 1000 ? PlayerError(c) : null;
    }
    return null;
  }

  /// Sekunden als Zahl zwischen 0 und 24 Stunden.
  static Duration? _seconds(Object? v) {
    if (v is! num || v.isNaN || v.isInfinite || v < 0 || v > 86400) return null;
    return Duration(milliseconds: (v * 1000).round());
  }
}

class PlayerReady extends PlayerMessage {
  const PlayerReady();
}

class PlayerStateChanged extends PlayerMessage {
  const PlayerStateChanged(this.state);
  final YtState state;
}

class PlayerTime extends PlayerMessage {
  const PlayerTime(this.position, this.duration);
  final Duration position;
  final Duration duration;
}

class PlayerError extends PlayerMessage {
  const PlayerError(this.code);
  final int code;

  /// 101/150: Der Besitzer erlaubt das Abspielen ausserhalb von YouTube nicht.
  bool get notEmbeddable => code == 101 || code == 150;
}

/// Befehle der App an die Player-Seite. Es werden nur geprüfte Werte in den
/// JavaScript-Text eingesetzt (keine freien Zeichenketten).
class PlayerCommand {
  PlayerCommand._();

  static String load(String videoId, {Duration start = Duration.zero}) {
    final id = Sanitize.youtubeId(videoId);
    if (id == null) throw ArgumentError('Ungültige Video-ID');
    return 'auralis.load(${jsonEncode(id)},${_sec(start)})';
  }

  static String play() => 'auralis.play()';
  static String pause() => 'auralis.pause()';
  static String stop() => 'auralis.stop()';
  static String seek(Duration to) => 'auralis.seek(${_sec(to)})';
  static String volume(double v) => 'auralis.volume(${(v.clamp(0.0, 1.0) * 100).round()})';

  static String _sec(Duration d) => (d.isNegative ? 0 : d.inMilliseconds / 1000).toStringAsFixed(1);
}

/// Die Seite mit dem offiziellen Player. Sie enthält nur festen Text; Befehle
/// kommen über [PlayerCommand]. Die Inhaltsrichtlinie (CSP) erlaubt nur Skripte
/// und Rahmen von YouTube.
String playerPageHtml(PlayerBridge bridge) => '''<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' https://www.youtube.com https://s.ytimg.com; frame-src https://www.youtube.com https://www.youtube-nocookie.com; style-src 'unsafe-inline'; img-src data: https://i.ytimg.com; base-uri 'none'; form-action 'none'">
<meta name="referrer" content="strict-origin-when-cross-origin">
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;width:100%;height:100%;background:#000;overflow:hidden}#p{width:100%;height:100%;border:0}</style>
</head>
<body>
<div id="p"></div>
<script>
(function () {
  'use strict';
  function send(o) { try { ${bridge.call}(JSON.stringify(o)); } catch (e) {} }
  var player = null, ready = false, queue = [];
  function run(f) { if (ready) { try { f(); } catch (e) {} } else { queue.push(f); } }
  window.onYouTubeIframeAPIReady = function () {
    player = new YT.Player('p', {
      width: '100%', height: '100%',
      playerVars: { playsinline: 1, controls: 0, rel: 0, fs: 0, iv_load_policy: 3, disablekb: 1, origin: '$playerOrigin' },
      events: {
        onReady: function () { ready = true; send({ t: 'ready' }); var q = queue; queue = []; q.forEach(function (f) { try { f(); } catch (e) {} }); },
        onStateChange: function (e) { send({ t: 'state', s: e.data }); },
        onError: function (e) { send({ t: 'error', c: e.data }); }
      }
    });
    setInterval(function () {
      if (!ready || !player.getCurrentTime) return;
      send({ t: 'time', p: player.getCurrentTime() || 0, d: player.getDuration() || 0 });
    }, 500);
  };
  Object.defineProperty(window, 'auralis', { configurable: false, writable: false, value: Object.freeze({
    load: function (id, start) { run(function () { player.loadVideoById({ videoId: id, startSeconds: start }); }); },
    play: function () { run(function () { player.playVideo(); }); },
    pause: function () { run(function () { player.pauseVideo(); }); },
    stop: function () { run(function () { player.stopVideo(); }); },
    seek: function (s) { run(function () { player.seekTo(s, true); }); },
    volume: function (v) { run(function () { player.setVolume(v); }); }
  }) });
  var s = document.createElement('script');
  s.src = 'https://www.youtube.com/iframe_api';
  document.head.appendChild(s);
})();
</script>
</body>
</html>
''';

/// Hosts, die das Player-Fenster als Hauptseite zeigen darf. Alles andere
/// (z. B. ein Klick auf das YouTube-Logo) wird im Browser geöffnet.
bool isPlayerPage(Uri u) => u.scheme == 'https' && u.host == playerHost;

/// Hosts, die während der YouTube-Anmeldung im Player-Fenster erlaubt sind.
bool isSignInHost(Uri u) {
  if (u.scheme != 'https') return false;
  final h = u.host.toLowerCase();
  return h == 'accounts.google.com' ||
      h == 'accounts.youtube.com' ||
      h == 'www.youtube.com' ||
      h == 'm.youtube.com' ||
      h == 'consent.youtube.com' ||
      h == 'consent.google.com' ||
      h == 'myaccount.google.com' ||
      RegExp(r'^accounts\.google\.[a-z]{2,3}(\.[a-z]{2})?$').hasMatch(h) ||
      h == playerHost;
}

/// Adresse zum Anmelden bei YouTube im Player-Fenster.
final youtubeSignInUrl = Uri.parse(
  'https://accounts.google.com/ServiceLogin?service=youtube&continue=${Uri.encodeComponent('https://www.youtube.com/')}',
);
