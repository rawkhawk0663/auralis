import 'dart:convert';

import 'package:auralis/core/auth/google_auth.dart';
import 'package:auralis/core/net/secure_http.dart';
import 'package:auralis/core/security/secret_store.dart';
import 'package:auralis/core/youtube/youtube_api.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

Future<(YouTubeApi, FakeHttp)> _api(Map<String, dynamic> Function(Uri url) answer, {int status = 200}) async {
  final http = FakeHttp((m, url, h, f) {
    if (url == GoogleEndpoints.token) {
      return const HttpReply(200, '{"access_token":"ya29.t","token_type":"Bearer","expires_in":3600}');
    }
    return HttpReply(status, jsonEncode(answer(url)));
  });
  final secrets = MemorySecretStore();
  await secrets.write('google_refresh_token', '1//r');
  final auth = DesktopGoogleAuth(http: http, secrets: secrets, clientId: 'c', clientSecret: '');
  await auth.restore();
  return (YouTubeApi(http: http, auth: auth), http);
}

void main() {
  test('Playlists: geprüft, bereinigt, ungültige verworfen', () async {
    final (api, http) = await _api((url) => {
      'items': [
        {
          'id': 'PLgut1',
          'snippet': {
            'title': 'Abend\u202E mix',
            'channelTitle': 'Ich',
            'thumbnails': {'high': {'url': 'https://i.ytimg.com/vi/a/hq.jpg'}},
          },
          'contentDetails': {'itemCount': 12},
        },
        {'id': '../../boese', 'snippet': {'title': 'X'}},
        {'id': 'PLohneTitel', 'snippet': {'title': ''}},
        {
          'id': 'PLbild',
          'snippet': {'title': 'Fremdes Bild', 'thumbnails': {'high': {'url': 'https://evil.example/x.jpg'}}},
        },
        'kein Objekt',
      ],
    });
    final list = await api.myPlaylists();
    expect(list.map((p) => p.id), ['PLgut1', 'PLbild']);
    expect(list.first.title, 'Abend mix');
    expect(list.first.count, 12);
    expect(list.first.thumbnail?.host, 'i.ytimg.com');
    expect(list.last.thumbnail, isNull);
    final get = http.calls.last;
    expect(get.$2.host, 'www.googleapis.com');
    expect(get.$2.queryParameters['mine'], 'true');
    expect(get.$3['Authorization'], 'Bearer ya29.t');
  });

  test('Suche: nur Musik, Begriff gekürzt, „ - Topic“ entfernt', () async {
    final (api, http) = await _api((url) => {
      'items': [
        {
          'id': {'videoId': 'abcdefghijk'},
          'snippet': {'title': 'Low Tide', 'channelTitle': 'Juno Hale - Topic'},
        },
      ],
    });
    final r = await api.search('${'x' * 300}\u0000');
    expect(r.single.artist, 'Juno Hale');
    final q = http.calls.last.$2.queryParameters;
    expect(q['videoCategoryId'], '10');
    expect(q['q']!.length, 100);
  });

  test('leere Suche fragt YouTube gar nicht', () async {
    final (api, http) = await _api((url) => {});
    expect(await api.search('   '), isEmpty);
    expect(http.calls.where((c) => c.$2.host == 'www.googleapis.com'), isEmpty);
  });

  test('ungültige Playlist-ID wird nicht gesendet', () async {
    final (api, _) = await _api((url) => {});
    expect(() => api.playlistItems('a/b?c'), throwsA(isA<YouTubeException>()));
  });

  test('Fehler von YouTube', () async {
    final (api, _) = await _api((url) => {'error': 'quota'}, status: 403);
    expect(api.myPlaylists(), throwsA(isA<YouTubeException>().having((e) => e.statusCode, 'status', 403)));
  });

  test('Dauer im ISO-Format', () {
    expect(YouTubeApi.parseDuration('PT3M58S'), const Duration(minutes: 3, seconds: 58));
    expect(YouTubeApi.parseDuration('PT1H2M'), const Duration(hours: 1, minutes: 2));
    expect(YouTubeApi.parseDuration('P1D'), isNull);
    expect(YouTubeApi.parseDuration(42), isNull);
  });
}
