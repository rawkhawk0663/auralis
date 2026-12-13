import 'dart:io';

import 'package:auralis/core/auth/google_auth.dart';
import 'package:auralis/core/net/secure_http.dart';
import 'package:auralis/core/security/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Simuliert den Browser: ruft die Rückleitung mit [query] auf.
Future<int> _browserCallback(Uri authUrl, Map<String, String> Function(Map<String, String> q) query) async {
  final q = authUrl.queryParameters;
  final redirect = Uri.parse(q['redirect_uri']!).replace(queryParameters: query(q));
  final client = HttpClient();
  try {
    final res = await (await client.getUrl(redirect)).close();
    await res.drain<void>();
    return res.statusCode;
  } finally {
    client.close(force: true);
  }
}

void main() {
  group('Antwort des Token-Endpunkts', () {
    test('gültige Antwort', () {
      final t = Tokens.fromResponse({'access_token': 'ya29.x', 'token_type': 'Bearer', 'expires_in': 3599, 'refresh_token': '1//r', 'scope': GoogleEndpoints.scopeReadonly});
      expect(t.accessToken, 'ya29.x');
      expect(t.refreshToken, '1//r');
      expect(t.expired, isFalse);
      expect(t.toString(), isNot(contains('ya29')));
    });
    test('falscher Typ, unplausible Laufzeit, fehlende Berechtigung werden abgelehnt', () {
      expect(() => Tokens.fromResponse({'access_token': 'x', 'token_type': 'mac', 'expires_in': 3600}), throwsA(isA<AuthException>()));
      expect(() => Tokens.fromResponse({'access_token': 'x', 'token_type': 'Bearer', 'expires_in': 10}), throwsA(isA<AuthException>()));
      expect(() => Tokens.fromResponse({'access_token': 'x', 'token_type': 'Bearer', 'expires_in': 3600, 'scope': 'email'}), throwsA(isA<AuthException>()));
      expect(() => Tokens.fromResponse({'token_type': 'Bearer', 'expires_in': 3600}), throwsA(isA<AuthException>()));
    });
  });

  group('Anmeldung am Computer (Browser + 127.0.0.1 + PKCE)', () {
    late MemorySecretStore secrets;
    late FakeHttp http;

    setUp(() {
      secrets = MemorySecretStore();
      http = FakeHttp((method, url, headers, form) {
        if (url == GoogleEndpoints.token && form?['grant_type'] == 'authorization_code') {
          return const HttpReply(200, '{"access_token":"ya29.neu","token_type":"Bearer","expires_in":3600,"refresh_token":"1//dauer"}');
        }
        if (url == GoogleEndpoints.token && form?['grant_type'] == 'refresh_token') {
          return const HttpReply(200, '{"access_token":"ya29.erneuert","token_type":"Bearer","expires_in":3600}');
        }
        if (url == GoogleEndpoints.revoke) return const HttpReply(200, '');
        return const HttpReply(404, '');
      });
    });

    test('vollständiger Ablauf: Adresse, Rückmeldung, Code einlösen, Schlüssel sicher ablegen', () async {
      late Uri opened;
      final auth = DesktopGoogleAuth(http: http, secrets: secrets, clientId: 'test-client', clientSecret: '', openBrowser: (u) async {
        opened = u;
        // Erst eine untergeschobene Antwort mit falschem „state“ – muss ignoriert werden …
        expect(await _browserCallback(u, (q) => {'code': 'boese', 'state': 'falsch'}), 200);
        // … dann die echte.
        await _browserCallback(u, (q) => {'code': '4/echt', 'state': q['state']!});
      });
      await auth.signIn();

      expect(opened.host, 'accounts.google.com');
      expect(opened.queryParameters['code_challenge_method'], 'S256');
      expect(opened.queryParameters['scope'], GoogleEndpoints.scopeReadonly);
      expect(opened.queryParameters['redirect_uri'], startsWith('http://127.0.0.1:'));
      expect(opened.queryParameters['state']!.length, greaterThanOrEqualTo(43));

      final exchange = http.calls.single;
      expect(exchange.$4!['code'], '4/echt');
      expect(exchange.$4!['code_verifier']!.length, 43);
      expect(auth.status, AuthStatus.signedIn);
      expect(await secrets.read('google_refresh_token'), '1//dauer');
      expect(await auth.accessToken(), 'ya29.neu');
    });

    test('Abbruch im Browser', () async {
      final auth = DesktopGoogleAuth(http: http, secrets: secrets, clientId: 'test-client', clientSecret: '', openBrowser: (u) async {
        await _browserCallback(u, (q) => {'error': 'access_denied', 'state': q['state']!});
      });
      await expectLater(auth.signIn(), throwsA(isA<AuthException>()));
      expect(auth.status, AuthStatus.signedOut);
      expect(await secrets.read('google_refresh_token'), isNull);
    });

    test('Wiederherstellen, Erneuern und Abmelden mit Widerruf', () async {
      await secrets.write('google_refresh_token', '1//alt');
      final auth = DesktopGoogleAuth(http: http, secrets: secrets, clientId: 'test-client', clientSecret: '');
      await auth.restore();
      expect(auth.status, AuthStatus.signedIn);
      expect(await auth.accessToken(), 'ya29.erneuert');
      await auth.signOut();
      expect(auth.status, AuthStatus.signedOut);
      expect(await secrets.read('google_refresh_token'), isNull);
      expect(http.calls.last.$2, GoogleEndpoints.revoke);
      expect(http.calls.last.$4!['token'], '1//alt');
    });

    test('Fehlertext von Google wird nicht weitergereicht', () async {
      final bad = FakeHttp((m, u, h, f) => const HttpReply(400, '{"error":"invalid_grant","refresh":"1//geheim"}'));
      await secrets.write('google_refresh_token', '1//alt');
      final auth = DesktopGoogleAuth(http: bad, secrets: secrets, clientId: 'test-client', clientSecret: '');
      await auth.restore();
      try {
        await auth.accessToken();
        fail('hätte werfen sollen');
      } on AuthException catch (e) {
        expect(e.message, isNot(contains('geheim')));
      }
      // Abgelaufener Zugang: lokal gelöscht.
      expect(await secrets.read('google_refresh_token'), isNull);
      expect(auth.status, AuthStatus.signedOut);
    });

    test('ohne eingebaute Client-ID ist die Anmeldung aus', () {
      final auth = DesktopGoogleAuth(http: http, secrets: secrets, clientId: '');
      expect(auth.available, isFalse);
    });
  });
}
