import 'youtube/youtube_api.dart';

/// Woher die Musik-Daten kommen. Im Betrieb von YouTube ([YouTubeSource]),
/// für Tests und Bildschirmfotos aus erfundenen Daten ([DemoSource]).
abstract class MusicSource {
  Future<List<Playlist>> playlists();
  Future<List<Track>> tracksOf(Playlist p);
  Future<List<Track>> liked();
  Future<List<Track>> search(String query);
}

/// Feste ID der Sammlung „Lieblingssongs“ (Videos mit „Mag ich“).
const likedPlaylistId = 'auralis-liked';

class YouTubeSource implements MusicSource {
  YouTubeSource(this.api);
  final YouTubeApi api;

  @override
  Future<List<Playlist>> playlists() => api.myPlaylists();
  @override
  Future<List<Track>> tracksOf(Playlist p) => p.id == likedPlaylistId ? api.likedTracks() : api.playlistItems(p.id);
  @override
  Future<List<Track>> liked() => api.likedTracks();
  @override
  Future<List<Track>> search(String query) => api.search(query);
}

/// Erfundene Beispieldaten (keine echten Personen oder Titel).
class DemoSource implements MusicSource {
  static const _tracks = [
    Track(id: 'demo0000001', title: 'Nachtzug nach Lissabon', artist: 'Mara Velt', duration: Duration(minutes: 3, seconds: 58)),
    Track(id: 'demo0000002', title: 'Glas & Beton', artist: 'Kollektiv Nord', duration: Duration(minutes: 3, seconds: 21)),
    Track(id: 'demo0000003', title: 'Low Tide', artist: 'Juno Hale', duration: Duration(minutes: 4, seconds: 12)),
    Track(id: 'demo0000004', title: 'Kupferstadt', artist: 'Ella Brandt', duration: Duration(minutes: 2, seconds: 57)),
    Track(id: 'demo0000005', title: 'Satellites', artist: 'The Quiet Hours', duration: Duration(minutes: 3, seconds: 44)),
    Track(id: 'demo0000006', title: 'Sommer in Zeitlupe', artist: 'Finn Larsen', duration: Duration(minutes: 3, seconds: 5)),
    Track(id: 'demo0000007', title: 'Paper Planes Over Bern', artist: 'Lio & Ana', duration: Duration(minutes: 3, seconds: 33)),
    Track(id: 'demo0000008', title: 'Morgengrau', artist: 'Mara Velt', duration: Duration(minutes: 4, seconds: 40)),
  ];

  static const _playlists = [
    Playlist(id: 'demoMix1', title: 'Daily Mix 1', owner: 'YouTube Music', count: 50),
    Playlist(id: 'demoFocus', title: 'Deep Focus', owner: 'YouTube Music', count: 80),
    Playlist(id: 'demoRoad', title: 'Roadtrip 2026', owner: 'Du', count: 41),
    Playlist(id: 'demoEvening', title: 'Abendruhe', owner: 'YouTube Music', count: 36),
    Playlist(id: 'demoLowTide', title: 'Low Tide', owner: 'Juno Hale', count: 11),
  ];

  @override
  Future<List<Playlist>> playlists() async => _playlists;
  @override
  Future<List<Track>> tracksOf(Playlist p) async {
    final shift = p.id.hashCode.abs() % _tracks.length;
    return [..._tracks.skip(shift), ..._tracks.take(shift)];
  }

  @override
  Future<List<Track>> liked() async => _tracks;
  @override
  Future<List<Track>> search(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _tracks.where((t) => '${t.title} ${t.artist}'.toLowerCase().contains(q)).toList();
  }
}
