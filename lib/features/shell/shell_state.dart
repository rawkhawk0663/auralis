import 'package:flutter/foundation.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../core/music_source.dart';
import '../../core/youtube/youtube_api.dart';

enum Section { home, search, library, settings }

/// Was gerade zu sehen ist (Bereich, offene Playlist, Suchbegriff).
class ShellState extends ChangeNotifier {
  Section _section = Section.home;
  Playlist? _open;
  String _query = '';
  bool _nowPlayingOpen = true;

  Section get section => _section;
  Playlist? get openPlaylist => _open;
  String get query => _query;
  bool get nowPlayingOpen => _nowPlayingOpen;

  void go(Section s) {
    // Nochmals auf den gewählten Bereich tippen führt zu seiner ersten Seite.
    if (_section == s) _open = null;
    _section = s;
    if (s != Section.library) _open = null;
    notifyListeners();
  }

  void open(Playlist p) {
    _open = p;
    notifyListeners();
  }

  /// Zurück (Escape, Zurück-Taste). true = etwas wurde geschlossen.
  bool back() {
    if (_open != null) {
      _open = null;
      notifyListeners();
      return true;
    }
    if (_section != Section.home) {
      _section = Section.home;
      notifyListeners();
      return true;
    }
    return false;
  }

  void setQuery(String q) {
    _query = q;
    _section = Section.search;
    _open = null;
    notifyListeners();
  }

  void toggleNowPlaying() {
    _nowPlayingOpen = !_nowPlayingOpen;
    notifyListeners();
  }
}

/// Bibliothek: eigene Playlists plus „Lieblingssongs“.
class LibraryState extends ChangeNotifier {
  LibraryState(this.source);
  final MusicSource source;

  List<Playlist> _items = const [];
  bool _loading = false;
  String? _error;

  List<Playlist> get items => _items;
  bool get loading => _loading;
  String? get error => _error;

  static Playlist get liked => Playlist(id: likedPlaylistId, title: tr('Lieblingssongs', 'Liked songs'), owner: 'YouTube');

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _items = [liked, ...await source.playlists()];
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Bibliothek laden');
      _error = tr('Die Bibliothek konnte nicht geladen werden.', 'The library could not be loaded.');
      _items = [liked];
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
