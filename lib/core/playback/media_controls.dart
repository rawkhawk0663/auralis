import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../security/sanitize.dart';
import '../player.dart';

/// Verbindet den Player mit der Windows-Mediensteuerung: Medientasten der
/// Tastatur (Play/Pause, Weiter, Zurück) und die Anzeige von Titel und
/// Interpret neben der Lautstärke. Gegenstück: `windows/runner/media_controls.cpp`.
class MediaControls {
  MediaControls(this.player, {MethodChannel? channel}) : _channel = channel ?? const MethodChannel('auralis/media');

  final PlayerController player;
  final MethodChannel _channel;
  String? _last;
  bool _active = false;

  void start() {
    _channel.setMethodCallHandler(_onCall);
    player.addListener(_sync);
    _sync();
  }

  void dispose() {
    player.removeListener(_sync);
    _channel.setMethodCallHandler(null);
  }

  /// Taste von Windows. Nur bekannte Tasten werden ausgeführt.
  Future<Object?> _onCall(MethodCall call) async {
    if (call.method != 'button') return null;
    handleButton(call.arguments);
    return null;
  }

  @visibleForTesting
  void handleButton(Object? button) {
    switch (button) {
      case 'play':
        if (!player.playing) player.togglePlay();
      case 'pause' || 'stop':
        if (player.playing) player.togglePlay();
      case 'next':
        player.next();
      case 'previous':
        player.previous();
    }
  }

  /// Schickt nur, wenn sich Titel oder Zustand geändert haben (nicht bei
  /// jeder Sekunde der Wiedergabe).
  void _sync() {
    final t = player.current;
    if (t == null) {
      if (_active) {
        _active = false;
        _last = null;
        _send('clear', null);
      }
      return;
    }
    final args = <String, Object>{
      'title': Sanitize.text(t.title, maxLength: 200),
      'artist': Sanitize.text(t.artist, maxLength: 200),
      'playing': player.playing,
      'canPrevious': true,
      'canNext': player.queue.length > 1,
    };
    final key = args.toString();
    if (key == _last) return;
    _last = key;
    _active = true;
    _send('update', args);
  }

  void _send(String method, Object? args) {
    unawaited(_channel.invokeMethod<Object?>(method, args).catchError((Object _) => null));
  }
}
