import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart' as wf;
import 'package:webview_flutter_android/webview_flutter_android.dart' as wfa;
import 'package:webview_flutter_windows/webview_flutter_windows.dart' as ww;

import '../../app/error_log.dart';
import 'player_protocol.dart';

/// Das Fenster mit dem offiziellen YouTube-Player (Windows: WebView2,
/// Android: WebView). Es zeigt nur die eigene Player-Seite; jede andere
/// Hauptseite wird blockiert und – wenn es eine YouTube-Adresse ist – im
/// Browser geöffnet. Nachrichten werden nur von der Player-Seite angenommen
/// und streng geprüft ([PlayerMessage.parse]).
abstract class PlayerSurface {
  PlayerSurface({required this.onMessage});

  final void Function(PlayerMessage message) onMessage;

  /// Gibt es auf diesem Gerät einen eingebetteten Player?
  static bool get supported => Platform.isWindows || Platform.isAndroid;

  static PlayerSurface create({required void Function(PlayerMessage) onMessage}) =>
      Platform.isWindows ? WindowsPlayerSurface(onMessage: onMessage) : AndroidPlayerSurface(onMessage: onMessage);

  /// Fertig zum Anzeigen?
  final ready = ValueNotifier<bool>(false);

  /// Läuft gerade die Anmeldung bei YouTube im Player-Fenster?
  final signingIn = ValueNotifier<bool>(false);

  /// Kann man sich im Player-Fenster bei YouTube anmelden? (Android: nein,
  /// Google sperrt Anmeldungen in App-Fenstern.)
  bool get canSignIn => false;

  Future<void> start();
  Future<void> send(String command);
  Widget build(BuildContext context);
  Future<void> startSignIn() async {}
  Future<void> endSignIn() async {}
  Future<void> signOutYouTube() async {}
  void dispose() {
    ready.dispose();
    signingIn.dispose();
  }

  /// Fremde YouTube-Adressen (z. B. Klick auf das Logo im Player) im Browser öffnen.
  static void openExternally(Uri? u) {
    if (u == null || u.scheme != 'https') return;
    final h = u.host.toLowerCase();
    if (h == 'www.youtube.com' || h == 'youtube.com' || h == 'm.youtube.com' || h == 'music.youtube.com' || h == 'youtu.be') {
      unawaited(launchUrl(u, mode: LaunchMode.externalApplication).catchError((Object _) => false));
    }
  }
}

// ------------------------------------------------------------------ Windows

class WindowsPlayerSurface extends PlayerSurface {
  WindowsPlayerSurface({required super.onMessage});

  final _c = ww.WebviewController();
  final _subs = <StreamSubscription<Object?>>[];
  Uri? _url;
  static final _pageUrl = '$playerOrigin/$playerPageName';

  @override
  bool get canSignIn => true;

  @override
  Future<void> start() async {
    try {
      final support = await getApplicationSupportDirectory();
      // Eigener Speicherort für das Player-Fenster (Cookies der YouTube-Anmeldung).
      await ww.WebviewController.initializeEnvironment(
        userDataPath: p.join(support.path, 'player-webview'),
        additionalArguments: '--autoplay-policy=no-user-gesture-required',
      );
      // Die Seite wird bei jedem Start neu geschrieben (kein veralteter Stand).
      final dir = Directory(p.join(support.path, 'player'));
      await dir.create(recursive: true);
      await File(p.join(dir.path, playerPageName)).writeAsString(playerPageHtml(PlayerBridge.windows));
      await _c.initialize();
      await _c.setPopupWindowPolicy(ww.WebviewPopupWindowPolicy.deny);
      await _c.setBackgroundColor(Colors.black);
      await _c.addVirtualHostNameMapping(playerHost, dir.path, ww.WebviewHostResourceAccessKind.deny);
      _subs.add(_c.url.listen(_onUrl));
      _subs.add(_c.webMessage.listen(_onWebMessage, onError: (Object _) {}));
      await _c.loadUrl(_pageUrl);
      ready.value = true;
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Player-Fenster (Windows)');
    }
  }

  void _onUrl(String raw) {
    final u = Uri.tryParse(raw);
    _url = u;
    if (u == null) return;
    if (signingIn.value) {
      if (!isSignInHost(u)) {
        unawaited(endSignIn());
      } else if (u.host == 'www.youtube.com' && (u.path.isEmpty || u.path == '/')) {
        // Fertig angemeldet: YouTube leitet auf die Startseite weiter.
        unawaited(endSignIn());
      }
      return;
    }
    if (!isPlayerPage(u)) {
      PlayerSurface.openExternally(u);
      unawaited(_c.loadUrl(_pageUrl));
    }
  }

  void _onWebMessage(Object? raw) {
    final u = _url;
    if (signingIn.value || u == null || !isPlayerPage(u)) return;
    final m = PlayerMessage.parse(raw);
    if (m != null) onMessage(m);
  }

  @override
  Future<void> send(String command) async {
    if (!ready.value || signingIn.value) return;
    await _c.executeScript(command);
  }

  @override
  Future<void> startSignIn() async {
    if (!ready.value) return;
    signingIn.value = true;
    await _c.loadUrl(youtubeSignInUrl.toString());
  }

  @override
  Future<void> endSignIn() async {
    if (!signingIn.value) return;
    signingIn.value = false;
    await _c.loadUrl(_pageUrl);
  }

  @override
  Future<void> signOutYouTube() async {
    if (!ready.value) return;
    await _c.clearCookies();
    await _c.loadUrl(_pageUrl);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: ready,
        builder: (context, ok, _) => ok
            ? ww.Webview(_c, permissionRequested: (url, kind, user) => ww.WebviewPermissionDecision.deny)
            : const ColoredBox(color: Colors.black),
      );

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _c.dispose();
    super.dispose();
  }
}

// ------------------------------------------------------------------ Android

class AndroidPlayerSurface extends PlayerSurface {
  AndroidPlayerSurface({required super.onMessage});

  late final wf.WebViewController _c;
  Uri? _url;

  @override
  Future<void> start() async {
    try {
      _c = wf.WebViewController();
      await _c.setJavaScriptMode(wf.JavaScriptMode.unrestricted);
      await _c.setBackgroundColor(Colors.black);
      await _c.addJavaScriptChannel('AuralisBridge', onMessageReceived: (m) {
        final u = _url;
        if (u == null || !isPlayerPage(u)) return;
        final msg = PlayerMessage.parse(m.message);
        if (msg != null) onMessage(msg);
      });
      await _c.setNavigationDelegate(wf.NavigationDelegate(
        onNavigationRequest: (r) {
          if (!r.isMainFrame) return wf.NavigationDecision.navigate;
          final u = Uri.tryParse(r.url);
          if (u != null && isPlayerPage(u)) return wf.NavigationDecision.navigate;
          PlayerSurface.openExternally(u);
          return wf.NavigationDecision.prevent;
        },
        onPageStarted: (url) => _url = Uri.tryParse(url),
      ));
      final a = _c.platform;
      if (a is wfa.AndroidWebViewController) {
        await a.setMediaPlaybackRequiresUserGesture(false);
        await a.setAllowFileAccess(false);
        await a.setAllowContentAccess(false);
        await a.setGeolocationEnabled(false);
        await a.setOnPlatformPermissionRequest((r) => r.deny());
      }
      _url = Uri.parse('$playerOrigin/');
      await _c.loadHtmlString(playerPageHtml(PlayerBridge.android), baseUrl: '$playerOrigin/');
      ready.value = true;
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Player-Fenster (Android)');
    }
  }

  @override
  Future<void> send(String command) async {
    if (!ready.value) return;
    await _c.runJavaScript(command);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: ready,
        builder: (context, ok, _) => ok ? wf.WebViewWidget(controller: _c) : const ColoredBox(color: Colors.black),
      );
}
