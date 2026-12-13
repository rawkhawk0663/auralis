import 'package:auralis/core/net/secure_http.dart';
import 'package:auralis/core/security/pkce.dart';
import 'package:auralis/core/security/redact.dart';
import 'package:auralis/core/security/sanitize.dart';
import 'package:auralis/core/youtube/links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PKCE', () {
    test('Beispiel aus RFC 7636 (Anhang B)', () {
      expect(Pkce.challengeFor('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    });
    test('neuer Verifier: 43 Zeichen, nur erlaubte Zeichen, jedes Mal anders', () {
      final a = Pkce.create(), b = Pkce.create();
      expect(a.verifier.length, 43);
      expect(RegExp(r'^[A-Za-z0-9\-_]+$').hasMatch(a.verifier), isTrue);
      expect(a.verifier, isNot(b.verifier));
      expect(a.method, 'S256');
      expect(a.toString(), isNot(contains(a.verifier)));
    });
    test('zu kurzer Verifier wird abgelehnt', () {
      expect(() => Pkce.challengeFor('kurz'), throwsArgumentError);
    });
    test('Vergleich in gleichbleibender Zeit', () {
      expect(constantTimeEquals('abc', 'abc'), isTrue);
      expect(constantTimeEquals('abc', 'abd'), isFalse);
      expect(constantTimeEquals('abc', 'abcd'), isFalse);
      expect(constantTimeEquals('', ''), isTrue);
    });
  });

  group('Eingaben prüfen', () {
    test('Steuerzeichen und Schreibrichtungs-Tricks werden entfernt', () {
      expect(Sanitize.text('Hal\u0000lo\u202E Welt\n'), 'Hallo Welt');
      expect(Sanitize.text('x' * 500).length, 300);
      expect(Sanitize.text(null), '');
    });
    test('YouTube-IDs', () {
      expect(Sanitize.youtubeId('dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(Sanitize.youtubeId('PL-abc_123'), 'PL-abc_123');
      expect(Sanitize.youtubeId('../etc/passwd'), isNull);
      expect(Sanitize.youtubeId('a b'), isNull);
      expect(Sanitize.youtubeId(''), isNull);
    });
    test('Bildadressen nur https und erlaubte Hosts', () {
      const hosts = {'i.ytimg.com'};
      expect(Sanitize.httpsUrl('https://i.ytimg.com/vi/x/hq.jpg', hosts), isNotNull);
      expect(Sanitize.httpsUrl('http://i.ytimg.com/vi/x/hq.jpg', hosts), isNull);
      expect(Sanitize.httpsUrl('https://evil.example/x.jpg', hosts), isNull);
      expect(Sanitize.httpsUrl('https://user@i.ytimg.com/x.jpg', hosts), isNull);
      expect(Sanitize.httpsUrl('https://i.ytimg.com:8443/x.jpg', hosts), isNull);
      expect(Sanitize.httpsUrl('javascript:alert(1)', hosts), isNull);
    });
  });

  group('Netzwerkregeln', () {
    test('nur HTTPS an erlaubte Hosts', () {
      const hosts = GoogleHttp.allowedHosts;
      expect(() => GoogleHttp.checkAllowed(Uri.parse('https://www.googleapis.com/youtube/v3/x'), hosts), returnsNormally);
      expect(() => GoogleHttp.checkAllowed(Uri.parse('http://www.googleapis.com/x'), hosts), throwsA(isA<BlockedRequestException>()));
      expect(() => GoogleHttp.checkAllowed(Uri.parse('https://example.com/x'), hosts), throwsA(isA<BlockedRequestException>()));
      expect(() => GoogleHttp.checkAllowed(Uri.parse('https://a:b@www.googleapis.com/x'), hosts), throwsA(isA<BlockedRequestException>()));
    });
  });

  group('Geheimnisse im Protokoll', () {
    test('Zugangsschlüssel und Codes werden unkenntlich', () {
      final out = Redact.secrets(
        'Authorization: Bearer ya29.a0AfH6SMBxyz-123 '
        'refresh 1//0gABCDEFGHIJKLMNOPQRSTUVWXYZ '
        '?code=4/0AY0e-g7abc&state=xyz '
        '{"access_token": "geheim123", "client_secret":"GOCSPX-abc"}',
      );
      expect(out, isNot(contains('a0AfH6SMBxyz')));
      expect(out, isNot(contains('0gABCDEFGHIJ')));
      expect(out, isNot(contains('4/0AY0e')));
      expect(out, isNot(contains('geheim123')));
      expect(out, isNot(contains('GOCSPX-abc')));
      expect(out, contains('state=xyz'));
    });
  });
  group('YouTube-Links', () {
    test('nur geprüfte IDs ergeben eine Adresse', () {
      expect(YouTubeLinks.track('dQw4w9WgXcQ').toString(), 'https://music.youtube.com/watch?v=dQw4w9WgXcQ');
      expect(YouTubeLinks.playlist('PLabc_-1').toString(), 'https://music.youtube.com/playlist?list=PLabc_-1');
      expect(YouTubeLinks.track('a&list=x'), isNull);
      expect(YouTubeLinks.track('../x'), isNull);
      expect(YouTubeLinks.playlist(''), isNull);
    });
    test('öffnet nur YouTube-Adressen über https', () {
      expect(YouTubeLinks.open(Uri.parse('http://music.youtube.com/watch?v=a')), isFalse);
      expect(YouTubeLinks.open(Uri.parse('https://music.youtube.com.evil.example/')), isFalse);
      expect(YouTubeLinks.open(Uri.parse('https://user@music.youtube.com/')), isFalse);
      expect(YouTubeLinks.open(Uri.parse('https://music.youtube.com:8443/')), isFalse);
      expect(YouTubeLinks.open(null), isFalse);
    });
  });
}
