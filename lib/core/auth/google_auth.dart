import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../app/l10n.dart';
import '../net/secure_http.dart';
import '../security/pkce.dart';
import '../security/secret_store.dart';

/// Anmeldedaten der Google-Cloud-App „Auralis (Desktop)“. Werden beim Bauen
/// eingesetzt (Geheimnisse im GitHub-Projekt). Bei Desktop-Apps ist das
/// „Client-Secret“ laut Google kein echtes Geheimnis; geschützt wird die
/// Anmeldung durch PKCE.
const googleDesktopClientId = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID');
const googleDesktopClientSecret = String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_SECRET');

class GoogleEndpoints {
  GoogleEndpoints._();
  static final authorize = Uri.parse('https://accounts.google.com/o/oauth2/v2/auth');
  static final token = Uri.parse('https://oauth2.googleapis.com/token');
  static final revoke = Uri.parse('https://oauth2.googleapis.com/revoke');

  /// Geringste nötige Berechtigung: nur lesen.
  static const scopeReadonly = 'https://www.googleapis.com/auth/youtube.readonly';
  static const scopes = [scopeReadonly];
}

class AuthException implements Exception {
  AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Zugang zu YouTube. [toString] verrät nie den Inhalt.
class Tokens {
  Tokens({required this.accessToken, required this.expiresAt, this.refreshToken});
  final String accessToken;
  final DateTime expiresAt;
  final String? refreshToken;

  bool get expired => DateTime.now().add(const Duration(minutes: 1)).isAfter(expiresAt);

  /// Prüft die Antwort des Token-Endpunkts streng.
  static Tokens fromResponse(Map<String, dynamic> j, {String? previousRefreshToken}) {
    final access = j['access_token'];
    final type = j['token_type'];
    final expiresIn = j['expires_in'];
    final refresh = j['refresh_token'];
    if (access is! String || access.isEmpty || access.length > 4096) throw AuthException('Antwort ohne gültigen Zugang');
    if (type is! String || type.toLowerCase() != 'bearer') throw AuthException('Unerwarteter Token-Typ');
    if (expiresIn is! num || expiresIn < 60 || expiresIn > 86400) throw AuthException('Unplausible Ablaufzeit');
    if (refresh != null && (refresh is! String || refresh.length > 4096)) throw AuthException('Ungültiger Refresh-Token');
    final scope = j['scope'];
    if (scope is String && scope.isNotEmpty && !scope.split(' ').contains(GoogleEndpoints.scopeReadonly)) {
      throw AuthException(tr('Die nötige YouTube-Berechtigung wurde nicht erteilt.', 'The required YouTube permission was not granted.'));
    }
    return Tokens(
      accessToken: access,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn.toInt())),
      refreshToken: (refresh as String?) ?? previousRefreshToken,
    );
  }

  @override
  String toString() => 'Tokens(***)';
}

enum AuthStatus { signedOut, working, signedIn }

/// Anmeldung bei Google. Plattform je nach Gerät:
/// - Windows/Linux: [DesktopGoogleAuth] (Browser + Rückmeldung an 127.0.0.1 + PKCE)
/// - Android: [AndroidGoogleAuth] (Google Play-Dienste; Auralis speichert keine Schlüssel)
abstract class GoogleAuth extends ChangeNotifier {
  GoogleAuth();

  AuthStatus _status = AuthStatus.signedOut;
  AuthStatus get status => _status;
  String? _error;
  String? get error => _error;

  @protected
  void setStatus(AuthStatus s, {String? error}) {
    _status = s;
    _error = error;
    notifyListeners();
  }

  /// Ist die Anmeldung in dieser Ausgabe eingerichtet?
  bool get available;

  /// Beim Start: frühere Anmeldung wiederherstellen (ohne Fenster).
  Future<void> restore();
  Future<void> signIn();
  Future<void> signOut();

  /// Gültiger Zugang; erneuert ihn bei Bedarf. Nie speichern oder protokollieren.
  Future<String> accessToken();

  factory GoogleAuth.forPlatform({required HttpTransport http, required SecretStore secrets}) =>
      Platform.isAndroid ? AndroidGoogleAuth(http: http) : DesktopGoogleAuth(http: http, secrets: secrets);
}

/// Windows (und Linux zum Testen): Anmeldung im Standard-Browser nach RFC 8252.
class DesktopGoogleAuth extends GoogleAuth {
  DesktopGoogleAuth({
    required this.http,
    required this.secrets,
    this.clientId = googleDesktopClientId,
    this.clientSecret = googleDesktopClientSecret,
    this.openBrowser,
  });

  final HttpTransport http;
  final SecretStore secrets;
  final String clientId;
  final String clientSecret;

  /// Öffnet eine Adresse im Standard-Browser (Tests setzen hier eine Attrappe).
  Future<void> Function(Uri url)? openBrowser;

  static const _refreshKey = 'google_refresh_token';
  Tokens? _tokens;

  @override
  bool get available => clientId.isNotEmpty;

  @override
  Future<void> restore() async {
    final r = await secrets.read(_refreshKey);
    if (r == null) return;
    _tokens = Tokens(accessToken: '', expiresAt: DateTime(2000), refreshToken: r);
    setStatus(AuthStatus.signedIn);
  }

  @override
  Future<void> signIn() async {
    if (!available) {
      throw AuthException(tr('Die Anmeldung ist in dieser Ausgabe nicht eingerichtet.', 'Sign-in is not set up in this build.'));
    }
    setStatus(AuthStatus.working);
    try {
      final pkce = Pkce.create();
      final state = Pkce.newState();
      final receiver = await LoopbackReceiver.start(state);
      try {
        final url = GoogleEndpoints.authorize.replace(queryParameters: {
          'client_id': clientId,
          'redirect_uri': receiver.redirectUri,
          'response_type': 'code',
          'scope': GoogleEndpoints.scopes.join(' '),
          'code_challenge': pkce.challenge,
          'code_challenge_method': pkce.method,
          'state': state,
          'access_type': 'offline',
          'prompt': 'consent',
        });
        await (openBrowser ?? _defaultOpen)(url);
        final code = await receiver.code;
        final reply = await http.postForm(GoogleEndpoints.token, {
          'grant_type': 'authorization_code',
          'code': code,
          'code_verifier': pkce.verifier,
          'redirect_uri': receiver.redirectUri,
          'client_id': clientId,
          if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
        });
        _tokens = _parse(reply, null);
        final refresh = _tokens!.refreshToken;
        if (refresh == null) {
          throw AuthException(tr('Google hat keinen dauerhaften Zugang erteilt.', 'Google did not grant lasting access.'));
        }
        await secrets.write(_refreshKey, refresh);
        setStatus(AuthStatus.signedIn);
      } finally {
        await receiver.close();
      }
    } catch (e) {
      _tokens = null;
      setStatus(AuthStatus.signedOut, error: e.toString());
      rethrow;
    }
  }

  @override
  Future<String> accessToken() async {
    final t = _tokens;
    if (t == null) throw AuthException(tr('Nicht angemeldet.', 'Not signed in.'));
    if (!t.expired) return t.accessToken;
    final refresh = t.refreshToken;
    if (refresh == null) throw AuthException(tr('Bitte neu anmelden.', 'Please sign in again.'));
    final reply = await http.postForm(GoogleEndpoints.token, {
      'grant_type': 'refresh_token',
      'refresh_token': refresh,
      'client_id': clientId,
      if (clientSecret.isNotEmpty) 'client_secret': clientSecret,
    });
    if (reply.statusCode == 400 || reply.statusCode == 401) {
      // Zugang widerrufen oder abgelaufen: sauber abmelden.
      await _forget();
      throw AuthException(tr('Die Anmeldung ist abgelaufen. Bitte neu anmelden.', 'Your sign-in has expired. Please sign in again.'));
    }
    _tokens = _parse(reply, refresh);
    return _tokens!.accessToken;
  }

  @override
  Future<void> signOut() async {
    final refresh = _tokens?.refreshToken;
    // Zuerst lokal löschen, dann bei Google widerrufen (Fehler dort egal).
    await _forget();
    if (refresh != null) {
      try {
        await http.postForm(GoogleEndpoints.revoke, {'token': refresh});
      } catch (_) {}
    }
  }

  Future<void> _forget() async {
    _tokens = null;
    await secrets.delete(_refreshKey);
    setStatus(AuthStatus.signedOut);
  }

  Tokens _parse(HttpReply reply, String? previousRefresh) {
    if (!reply.ok) {
      // Antworttext absichtlich nicht weitergeben: er könnte Teile von Schlüsseln enthalten.
      throw AuthException(tr('Anmeldung bei Google fehlgeschlagen (${reply.statusCode}).', 'Google sign-in failed (${reply.statusCode}).'));
    }
    return Tokens.fromResponse(reply.json(), previousRefreshToken: previousRefresh);
  }

  static Future<void> _defaultOpen(Uri url) async {
    // Bewusst der Standard-Browser, nie ein eingebettetes Fenster: So sieht
    // Auralis das Google-Passwort nie, und der Browser zeigt die echte Adresse.
    if (Platform.isWindows) {
      await Process.run('rundll32', ['url.dll,FileProtocolHandler', url.toString()]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [url.toString()]);
    } else if (Platform.isMacOS) {
      await Process.run('open', [url.toString()]);
    }
  }
}

/// Kleiner Empfänger auf 127.0.0.1 (nur dieses Gerät), der die Rückmeldung
/// des Browsers nach der Anmeldung entgegennimmt. Zufälliger Anschluss,
/// eine einzige gültige Antwort, nach 5 Minuten Schluss.
class LoopbackReceiver {
  LoopbackReceiver._(this._server, this._state);

  final HttpServer _server;
  final String _state;
  final _done = Completer<String>();

  String get redirectUri => 'http://127.0.0.1:${_server.port}';

  Future<String> get code => _done.future.timeout(
    const Duration(minutes: 5),
    onTimeout: () => throw AuthException(tr('Zeit abgelaufen. Bitte nochmals anmelden.', 'Timed out. Please sign in again.')),
  );

  static Future<LoopbackReceiver> start(String state) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final r = LoopbackReceiver._(server, state);
    // Ein Abbruch kann eintreffen, bevor jemand auf [code] wartet.
    r._done.future.ignore();
    server.listen(r._handle, onError: (_) {});
    return r;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    // Nur GET auf „/“; alles andere (z. B. favicon) ignorieren.
    if (req.method != 'GET' || req.uri.path != '/' || _done.isCompleted) {
      res.statusCode = HttpStatus.notFound;
      await res.close();
      return;
    }
    final q = req.uri.queryParameters;
    final stateOk = q['state'] != null && constantTimeEquals(q['state']!, _state);
    final code = q['code'];
    final ok = stateOk && code != null && code.isNotEmpty && code.length <= 2048;
    res.headers
      ..contentType = ContentType.html
      ..set('Content-Security-Policy', "default-src 'none'; style-src 'unsafe-inline'")
      ..set('Referrer-Policy', 'no-referrer')
      ..set('Cache-Control', 'no-store');
    res.write(_page(ok));
    await res.close();
    if (ok) {
      _done.complete(code);
    } else if (stateOk && q.containsKey('error')) {
      _done.completeError(AuthException(tr('Die Anmeldung wurde abgebrochen.', 'Sign-in was cancelled.')));
    }
    // Sonst (fremde oder untergeschobene Antwort): ablehnen, weiter auf die echte warten.
  }

  static String _page(bool ok) =>
      '<!doctype html><meta charset="utf-8"><title>Auralis</title>'
      '<body style="font-family:sans-serif;background:#0D0E11;color:#F3F4F6;display:grid;place-items:center;height:90vh">'
      '<div style="text-align:center"><h1 style="color:#FFB347">Auralis</h1><p>'
      '${ok ? 'Angemeldet – du kannst dieses Fenster schliessen.<br>Signed in – you can close this window.' : 'Die Anmeldung hat nicht geklappt. / Sign-in failed.'}'
      '</p></div></body>';

  Future<void> close() => _server.close(force: true);
}

/// Android: Anmeldung über die Google Play-Dienste (AuthorizationClient).
/// Google verwaltet den dauerhaften Zugang selbst; Auralis bekommt nur einen
/// kurzlebigen Zugangsschlüssel und hält ihn im Arbeitsspeicher.
class AndroidGoogleAuth extends GoogleAuth {
  AndroidGoogleAuth({required this.http});
  final HttpTransport http;

  static const _channel = MethodChannel('auralis/auth');
  Tokens? _tokens;

  @override
  bool get available => true;

  Future<Tokens?> _authorize({required bool interactive}) async {
    final r = await _channel.invokeMapMethod<String, dynamic>('authorize', {
      'scopes': GoogleEndpoints.scopes,
      'interactive': interactive,
    });
    final token = r?['accessToken'];
    if (token is! String || token.isEmpty || token.length > 4096) return null;
    final granted = (r?['grantedScopes'] as List?)?.whereType<String>().toSet() ?? const <String>{};
    if (!granted.contains(GoogleEndpoints.scopeReadonly)) {
      throw AuthException(tr('Die nötige YouTube-Berechtigung wurde nicht erteilt.', 'The required YouTube permission was not granted.'));
    }
    // Die Play-Dienste nennen keine Ablaufzeit; Google-Zugänge gelten eine Stunde.
    return Tokens(accessToken: token, expiresAt: DateTime.now().add(const Duration(minutes: 50)));
  }

  @override
  Future<void> restore() async {
    try {
      _tokens = await _authorize(interactive: false);
      if (_tokens != null) setStatus(AuthStatus.signedIn);
    } catch (_) {}
  }

  @override
  Future<void> signIn() async {
    setStatus(AuthStatus.working);
    try {
      _tokens = await _authorize(interactive: true);
      if (_tokens == null) throw AuthException(tr('Die Anmeldung wurde abgebrochen.', 'Sign-in was cancelled.'));
      setStatus(AuthStatus.signedIn);
    } on PlatformException catch (e) {
      setStatus(AuthStatus.signedOut, error: e.message);
      throw AuthException(tr('Anmeldung fehlgeschlagen.', 'Sign-in failed.'));
    } catch (e) {
      setStatus(AuthStatus.signedOut, error: e.toString());
      rethrow;
    }
  }

  @override
  Future<String> accessToken() async {
    final t = _tokens;
    if (t != null && !t.expired) return t.accessToken;
    _tokens = await _authorize(interactive: false);
    if (_tokens == null) {
      setStatus(AuthStatus.signedOut);
      throw AuthException(tr('Bitte neu anmelden.', 'Please sign in again.'));
    }
    return _tokens!.accessToken;
  }

  @override
  Future<void> signOut() async {
    final t = _tokens?.accessToken;
    _tokens = null;
    setStatus(AuthStatus.signedOut);
    if (t != null) {
      // Widerruft die Freigabe für Auralis bei Google.
      try {
        await http.postForm(GoogleEndpoints.revoke, {'token': t});
      } catch (_) {}
    }
    try {
      await _channel.invokeMethod<void>('clearToken', {'token': t});
    } catch (_) {}
  }
}
