import 'dart:math';

import 'package:flutter/foundation.dart';

import '../app/l10n.dart';
import 'playback/player_protocol.dart';
import 'youtube/youtube_api.dart';

enum LoopMode { off, all, one }

/// Schickt einen geprüften Befehl ([PlayerCommand]) an den offiziellen Player.
typedef EngineSend = Future<void> Function(String command);

/// Warteschlange und Bedienung des Players.
///
/// Den Ton liefert der offizielle YouTube-Player (Player-Fenster, siehe
/// `features/player/player_stage.dart`). Er meldet sich mit [attachEngine] an
/// und schickt seine Nachrichten an [handle]. Ohne Player (Tests, Vorschau
/// mit erfundenen Daten) funktioniert die Bedienung, nur ohne Ton.
class PlayerController extends ChangeNotifier {
  PlayerController({double volume = 0.7}) : _volume = volume.clamp(0.0, 1.0);

  List<Track> _queue = const [];
  int _index = -1;
  bool _playing = false;
  bool _shuffle = false;
  LoopMode _repeat = LoopMode.off;
  double _volume;
  Duration _position = Duration.zero;
  Duration? _engineDuration;
  String? _sourceTitle;
  String? _notice;
  int _failedInRow = 0;
  final _random = Random();

  EngineSend? _send;
  bool _engineReady = false;
  String? _loadedId;

  List<Track> get queue => _queue;
  int get index => _index;
  Track? get current => _index >= 0 && _index < _queue.length ? _queue[_index] : null;
  bool get playing => _playing;
  bool get shuffle => _shuffle;
  LoopMode get repeat => _repeat;
  double get volume => _volume;
  Duration get position => _position;

  /// Länge des Titels: vom Player, sonst aus der Bibliothek.
  Duration? get duration => _engineDuration ?? current?.duration;

  /// Ist der offizielle Player verbunden (also mit Ton)?
  bool get hasSound => _send != null;

  /// Hinweis für die Oberfläche, z. B. wenn ein Titel nicht abgespielt werden darf.
  String? get notice => _notice;

  /// Woher die Warteschlange kommt (z. B. Name der Playlist).
  String? get sourceTitle => _sourceTitle;

  /// Die nächsten Titel (für „Als Nächstes“).
  List<Track> upNext([int n = 5]) =>
      _index < 0 ? const [] : _queue.skip(_index + 1).take(n).toList();

  // ---------------------------------------------------------------- Player

  void attachEngine(EngineSend send) {
    _send = send;
    _engineReady = false;
    _loadedId = null;
    notifyListeners();
  }

  void detachEngine(EngineSend send) {
    if (!identical(_send, send)) return;
    _send = null;
    _engineReady = false;
    _loadedId = null;
    _playing = false;
    notifyListeners();
  }

  void _command(String cmd) {
    final s = _send;
    if (s == null || !_engineReady) return;
    s(cmd).catchError((Object _) {});
  }

  /// Lädt den aktuellen Titel in den Player (nur wenn er gewechselt hat).
  void _syncTrack({bool force = false}) {
    final t = current;
    if (_send == null || !_engineReady) return;
    if (t == null || !_playing) {
      if (_loadedId != null && !_playing) _command(PlayerCommand.pause());
      return;
    }
    if (!force && _loadedId == t.id) {
      _command(PlayerCommand.play());
      return;
    }
    try {
      _command(PlayerCommand.load(t.id, start: _position));
      _loadedId = t.id;
      _engineDuration = null;
    } on ArgumentError {
      _skipBroken();
    }
  }

  /// Nachricht vom Player (bereits geprüft, siehe [PlayerMessage.parse]).
  void handle(PlayerMessage m) {
    switch (m) {
      case PlayerReady():
        _engineReady = true;
        _loadedId = null;
        _command(PlayerCommand.volume(_volume));
        _syncTrack(force: true);
      case PlayerStateChanged(:final state):
        switch (state) {
          case YtState.playing:
            _playing = true;
            _failedInRow = 0;
            _notice = null;
          case YtState.paused:
            _playing = false;
          case YtState.ended:
            _onEnded();
            return;
          case YtState.unstarted || YtState.buffering || YtState.cued:
            break;
        }
      case PlayerTime(:final position, :final duration):
        if (position == _position && (duration == Duration.zero || duration == _engineDuration)) return;
        _position = position;
        if (duration > Duration.zero) _engineDuration = duration;
      case PlayerError(:final notEmbeddable):
        _notice = notEmbeddable
            ? tr('Dieser Titel darf nur direkt auf YouTube abgespielt werden – weiter zum nächsten.',
                'This song can only be played on YouTube itself – skipping to the next one.')
            : tr('Dieser Titel lässt sich gerade nicht abspielen – weiter zum nächsten.',
                'This song can’t be played right now – skipping to the next one.');
        _skipBroken();
        return;
    }
    notifyListeners();
  }

  void _onEnded() {
    if (_repeat == LoopMode.one) {
      _position = Duration.zero;
      _command(PlayerCommand.seek(Duration.zero));
      _command(PlayerCommand.play());
      notifyListeners();
      return;
    }
    _advance();
  }

  /// Nach einem Fehler zum nächsten Titel, aber nicht endlos im Kreis.
  void _skipBroken() {
    _failedInRow++;
    if (_failedInRow >= _queue.length) {
      _playing = false;
      _command(PlayerCommand.stop());
      notifyListeners();
      return;
    }
    _advance(wrap: true);
  }

  // -------------------------------------------------------------- Bedienung

  /// Höchstens so viele Titel in der Warteschlange (Schutz vor übergrossen Listen).
  static const maxQueue = 5000;

  /// Spielt [tracks] ab Stelle [start]. Mit [shuffle] wird die Zufallswiedergabe
  /// eingeschaltet und ein zufälliger Titel gewählt.
  void playList(List<Track> tracks, int start, {String? source, bool shuffle = false}) {
    if (tracks.isEmpty || start < 0 || start >= tracks.length) return;
    if (shuffle) {
      _shuffle = true;
      start = _random.nextInt(tracks.length);
    }
    _queue = List.unmodifiable(tracks.length > maxQueue ? tracks.take(maxQueue) : tracks);
    if (start >= _queue.length) start = 0;
    _index = start;
    _sourceTitle = source;
    _position = Duration.zero;
    _engineDuration = null;
    _playing = true;
    _notice = null;
    _failedInRow = 0;
    _syncTrack(force: true);
    notifyListeners();
  }

  /// „Als Nächstes abspielen“: direkt nach dem laufenden Titel einreihen.
  /// Läuft nichts, beginnt der Titel sofort.
  void playNext(Track t) {
    if (current == null) {
      playList([t], 0);
      return;
    }
    if (_queue.length >= maxQueue) return;
    _queue = List.unmodifiable([..._queue]..insert(_index + 1, t));
    notifyListeners();
  }

  /// „Zur Warteschlange hinzufügen“: hinten anhängen. Läuft nichts, beginnt
  /// die Wiedergabe mit dem ersten Titel. Gibt zurück, wie viele dazukamen.
  int addToQueue(List<Track> tracks) {
    if (tracks.isEmpty) return 0;
    if (current == null) {
      playList(tracks, 0);
      return _queue.length;
    }
    final room = maxQueue - _queue.length;
    if (room <= 0) return 0;
    final add = tracks.take(room).toList();
    _queue = List.unmodifiable([..._queue, ...add]);
    notifyListeners();
    return add.length;
  }

  /// Entfernt einen Titel aus der Warteschlange (nicht den laufenden).
  void removeFromQueue(int i) {
    if (i < 0 || i >= _queue.length || i == _index) return;
    _queue = List.unmodifiable([..._queue]..removeAt(i));
    if (i < _index) _index--;
    notifyListeners();
  }

  void togglePlay() {
    if (current == null) return;
    _playing = !_playing;
    if (_playing && _loadedId != current!.id) {
      _syncTrack(force: true);
    } else {
      _command(_playing ? PlayerCommand.play() : PlayerCommand.pause());
    }
    notifyListeners();
  }

  void next() {
    if (_queue.isEmpty) return;
    if (_repeat == LoopMode.one) {
      _position = Duration.zero;
      _command(PlayerCommand.seek(Duration.zero));
      notifyListeners();
      return;
    }
    _advance();
  }

  void _advance({bool wrap = false}) {
    if (_queue.isEmpty) return;
    if (_shuffle && _queue.length > 1) {
      var i = _index;
      while (i == _index) {
        i = _random.nextInt(_queue.length);
      }
      _index = i;
    } else if (_index + 1 < _queue.length) {
      _index++;
    } else if (_repeat == LoopMode.all || wrap) {
      _index = 0;
    } else {
      _playing = false;
      _command(PlayerCommand.pause());
    }
    _position = Duration.zero;
    _engineDuration = null;
    _syncTrack(force: true);
    notifyListeners();
  }

  /// Zurück: nach den ersten 3 Sekunden zum Anfang des Titels, sonst zum vorherigen.
  void previous() {
    if (_queue.isEmpty) return;
    if (_position > const Duration(seconds: 3) || _index == 0) {
      _position = Duration.zero;
      _command(PlayerCommand.seek(Duration.zero));
    } else {
      _index--;
      _position = Duration.zero;
      _engineDuration = null;
      _syncTrack(force: true);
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
    final d = duration;
    if (d == null) return;
    _position = to < Duration.zero ? Duration.zero : (to > d ? d : to);
    _command(PlayerCommand.seek(_position));
    notifyListeners();
  }

  void setVolume(double v) {
    _volume = v.clamp(0.0, 1.0);
    _command(PlayerCommand.volume(_volume));
    notifyListeners();
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }
}
