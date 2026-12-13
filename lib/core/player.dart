import 'dart:math';

import 'package:flutter/foundation.dart';

import 'youtube/youtube_api.dart';

enum LoopMode { off, all, one }

/// Warteschlange und Bedienung des Players.
///
/// Paket 1: Die Bedienung (Warteschlange, Weiter/Zurück, Zufall, Wiederholen,
/// Lautstärke) ist fertig. Den Ton liefert in Paket 2 der offizielle
/// YouTube-Player; bis dahin läuft die Zeit nicht mit.
class PlayerController extends ChangeNotifier {
  PlayerController({double volume = 0.7}) : _volume = volume.clamp(0.0, 1.0);

  List<Track> _queue = const [];
  int _index = -1;
  bool _playing = false;
  bool _shuffle = false;
  LoopMode _repeat = LoopMode.off;
  double _volume;
  Duration _position = Duration.zero;
  String? _sourceTitle;
  final _random = Random();

  List<Track> get queue => _queue;
  int get index => _index;
  Track? get current => _index >= 0 && _index < _queue.length ? _queue[_index] : null;
  bool get playing => _playing;
  bool get shuffle => _shuffle;
  LoopMode get repeat => _repeat;
  double get volume => _volume;
  Duration get position => _position;

  /// Woher die Warteschlange kommt (z. B. Name der Playlist).
  String? get sourceTitle => _sourceTitle;

  /// Die nächsten Titel (für „Als Nächstes“).
  List<Track> upNext([int n = 5]) =>
      _index < 0 ? const [] : _queue.skip(_index + 1).take(n).toList();

  void playList(List<Track> tracks, int start, {String? source}) {
    if (tracks.isEmpty || start < 0 || start >= tracks.length) return;
    _queue = List.unmodifiable(tracks);
    _index = start;
    _sourceTitle = source;
    _position = Duration.zero;
    _playing = true;
    notifyListeners();
  }

  void togglePlay() {
    if (current == null) return;
    _playing = !_playing;
    notifyListeners();
  }

  void next() {
    if (_queue.isEmpty) return;
    if (_repeat == LoopMode.one) {
      _position = Duration.zero;
    } else if (_shuffle && _queue.length > 1) {
      var i = _index;
      while (i == _index) {
        i = _random.nextInt(_queue.length);
      }
      _index = i;
    } else if (_index + 1 < _queue.length) {
      _index++;
    } else if (_repeat == LoopMode.all) {
      _index = 0;
    } else {
      _playing = false;
    }
    _position = Duration.zero;
    notifyListeners();
  }

  /// Zurück: nach den ersten 3 Sekunden zum Anfang des Titels, sonst zum vorherigen.
  void previous() {
    if (_queue.isEmpty) return;
    if (_position > const Duration(seconds: 3) || _index == 0) {
      _position = Duration.zero;
    } else {
      _index--;
      _position = Duration.zero;
    }
    notifyListeners();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    notifyListeners();
  }

  void cycleRepeat() {
    _repeat = LoopMode.values[(_repeat.index + 1) % LoopMode.values.length];
    notifyListeners();
  }

  void seek(Duration to) {
    final d = current?.duration;
    if (d == null) return;
    _position = to < Duration.zero ? Duration.zero : (to > d ? d : to);
    notifyListeners();
  }

  void setVolume(double v) {
    _volume = v.clamp(0.0, 1.0);
    notifyListeners();
  }
}
