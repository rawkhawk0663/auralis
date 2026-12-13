import '../auth/google_auth.dart';
import '../net/secure_http.dart';
import '../security/sanitize.dart';

/// Bildadressen nur von diesen Hosts.
const imageHosts = {'i.ytimg.com', 'yt3.ggpht.com', 'lh3.googleusercontent.com', 'yt3.googleusercontent.com'};

class Track {
  const Track({required this.id, required this.title, required this.artist, this.thumbnail, this.duration});
  final String id;
  final String title;
  final String artist;
  final Uri? thumbnail;
  final Duration? duration;
}

class Playlist {
  const Playlist({required this.id, required this.title, required this.owner, this.thumbnail, this.count = 0});
  final String id;
  final String title;
  final String owner;
  final Uri? thumbnail;
  final int count;
}

class YouTubeException implements Exception {
  YouTubeException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// Zugriff auf die offizielle YouTube Data API v3 (nur lesen).
/// Jede Antwort wird geprüft; ungültige Einträge werden still verworfen.
class YouTubeApi {
  YouTubeApi({required this.http, required this.auth});

  final HttpTransport http;
  final GoogleAuth auth;

  static const _base = 'https://www.googleapis.com/youtube/v3';

  Future<Map<String, dynamic>> _get(String path, Map<String, String> query) async {
    final token = await auth.accessToken();
    final url = Uri.parse('$_base/$path').replace(queryParameters: query);
    final reply = await http.get(url, headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'});
    if (!reply.ok) {
      throw YouTubeException('YouTube antwortet mit ${reply.statusCode}', statusCode: reply.statusCode);
    }
    return reply.json();
  }

  /// Eigene Playlists.
  Future<List<Playlist>> myPlaylists() async {
    final j = await _get('playlists', {'part': 'snippet,contentDetails', 'mine': 'true', 'maxResults': '50'});
    return _items(j).map(_playlist).whereType<Playlist>().toList();
  }

  /// Titel einer Playlist.
  Future<List<Track>> playlistItems(String playlistId) async {
    final id = Sanitize.youtubeId(playlistId);
    if (id == null) throw YouTubeException('Ungültige Playlist');
    final j = await _get('playlistItems', {'part': 'snippet,contentDetails', 'playlistId': id, 'maxResults': '50'});
    return _items(j).map((e) {
      final s = _map(e['snippet']);
      final c = _map(e['contentDetails']);
      return _track(id: c['videoId'] ?? _map(s['resourceId'])['videoId'], snippet: s, artistKey: 'videoOwnerChannelTitle');
    }).whereType<Track>().toList();
  }

  /// Mit „Mag ich“ markierte Videos (Lieblingssongs).
  Future<List<Track>> likedTracks() async {
    final j = await _get('videos', {'part': 'snippet,contentDetails', 'myRating': 'like', 'maxResults': '50'});
    return _items(j)
        .map((e) => _track(id: e['id'], snippet: _map(e['snippet']), duration: _map(e['contentDetails'])['duration']))
        .whereType<Track>()
        .toList();
  }

  /// Suche in der Kategorie Musik.
  Future<List<Track>> search(String query) async {
    final q = Sanitize.searchQuery(query);
    if (q.isEmpty) return const [];
    final j = await _get('search', {'part': 'snippet', 'type': 'video', 'videoCategoryId': '10', 'maxResults': '25', 'q': q});
    return _items(j).map((e) => _track(id: _map(e['id'])['videoId'], snippet: _map(e['snippet']))).whereType<Track>().toList();
  }

  static List<Map<String, dynamic>> _items(Map<String, dynamic> j) =>
      (j['items'] is List ? j['items'] as List : const []).whereType<Map<String, dynamic>>().take(200).toList();

  static Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};

  static Uri? _thumb(Map<String, dynamic> snippet) {
    final t = _map(snippet['thumbnails']);
    for (final size in ['high', 'medium', 'default']) {
      final u = Sanitize.httpsUrl(_map(t[size])['url'] as String?, imageHosts);
      if (u != null) return u;
    }
    return null;
  }

  static Track? _track({Object? id, required Map<String, dynamic> snippet, String artistKey = 'channelTitle', Object? duration}) {
    final vid = Sanitize.youtubeId(id is String ? id : null);
    final title = Sanitize.text(snippet['title'] as String?, maxLength: 200);
    if (vid == null || title.isEmpty) return null;
    var artist = Sanitize.text(snippet[artistKey] as String? ?? snippet['channelTitle'] as String?, maxLength: 120);
    // Kanäle von YouTube Music heissen „Name - Topic“.
    if (artist.endsWith(' - Topic')) artist = artist.substring(0, artist.length - 8);
    return Track(id: vid, title: title, artist: artist, thumbnail: _thumb(snippet), duration: parseDuration(duration));
  }

  static Playlist? _playlist(Map<String, dynamic> e) {
    final id = Sanitize.youtubeId(e['id'] as String?);
    final s = _map(e['snippet']);
    final title = Sanitize.text(s['title'] as String?, maxLength: 150);
    if (id == null || title.isEmpty) return null;
    final count = _map(e['contentDetails'])['itemCount'];
    return Playlist(
      id: id,
      title: title,
      owner: Sanitize.text(s['channelTitle'] as String?, maxLength: 120),
      thumbnail: _thumb(s),
      count: count is int && count >= 0 ? count : 0,
    );
  }

  /// ISO-8601-Dauer wie „PT3M58S“.
  static Duration? parseDuration(Object? v) {
    if (v is! String || v.length > 32) return null;
    final m = RegExp(r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$').firstMatch(v);
    if (m == null) return null;
    int g(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
    return Duration(hours: g(1), minutes: g(2), seconds: g(3));
  }
}
