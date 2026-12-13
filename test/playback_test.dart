import 'package:auralis/core/playback/media_controls.dart';
import 'package:auralis/core/playback/player_protocol.dart';
import 'package:flutter/services.dart';
import 'package:auralis/core/player.dart';
import 'package:auralis/core/youtube/youtube_api.dart';
import 'package:flutter_test/flutter_test.dart';

const _tracks = [
  Track(id: 'aaaaaaaaaaa', title: 'Nachtzug', artist: 'Mara Velt'),
  Track(id: 'bbbbbbbbbbb', title: 'Low Tide', artist: 'Juno Hale'),
  Track(id: 'ccccccccccc', title: 'Kupferstadt', artist: 'Ella Brandt'),
];

void main() {
  group('Nachrichten der Player-Seite', () {
    test('gültige Nachrichten', () {
      expect(PlayerMessage.parse('{"t":"ready"}'), isA<PlayerReady>());
      final s = PlayerMessage.parse('{"t":"state","s":1}');
      expect(s, isA<PlayerStateChanged>().having((m) => m.state, 'state', YtState.playing));
      final t = PlayerMessage.parse('{"t":"time","p":12.5,"d":200}') as PlayerTime;
      expect(t.position, const Duration(milliseconds: 12500));
      expect(t.duration, const Duration(seconds: 200));
      expect((PlayerMessage.parse('{"t":"error","c":150}') as PlayerError).notEmbeddable, isTrue);
    });

    test('alles andere wird verworfen', () {
      for (final bad in <Object?>[
        null,
        42,
        '',
        'kein json',
        '[1,2]',
        '{"t":"unbekannt"}',
        '{"t":"state","s":99}',
        '{"t":"state","s":"1"}',
        '{"t":"time","p":-1,"d":5}',
        '{"t":"time","p":1e9,"d":5}',
        '{"t":"time","p":"1","d":5}',
        '{"t":"error","c":-3}',
        '{"t":"ready","a":1,"b":2,"c":3,"d":4}',
        '{"t":"ready","x":"${'a' * 600}"}',
        {'t': 'ready'},
      ]) {
        expect(PlayerMessage.parse(bad), isNull, reason: '$bad');
      }
    });
  });

  group('Befehle an den Player', () {
    test('nur geprüfte Werte', () {
      expect(PlayerCommand.load('dQw4w9WgXcQ'), 'auralis.load("dQw4w9WgXcQ",0.0)');
      expect(PlayerCommand.load('abc', start: const Duration(seconds: 61)), 'auralis.load("abc",61.0)');
      expect(PlayerCommand.seek(const Duration(milliseconds: -5)), 'auralis.seek(0.0)');
      expect(PlayerCommand.volume(1.7), 'auralis.volume(100)');
      expect(PlayerCommand.volume(0.25), 'auralis.volume(25)');
    });

    test('eingeschleuster Text in der ID wird abgelehnt', () {
      for (final evil in ['a");alert(1);("', "a'b", 'a b', '', 'ä', 'x' * 65]) {
        expect(() => PlayerCommand.load(evil), throwsArgumentError, reason: evil);
      }
    });
  });

  group('Player-Seite und erlaubte Adressen', () {
    test('Seite enthält Absender, Inhaltsrichtlinie und Brücke', () {
      final html = playerPageHtml(PlayerBridge.windows);
      expect(html, contains("origin: '$playerOrigin'"));
      expect(html, contains('Content-Security-Policy'));
      expect(html, contains("default-src 'none'"));
      expect(html, contains('window.chrome.webview.postMessage'));
    });

    test('nur die eigene Seite als Hauptseite', () {
      expect(isPlayerPage(Uri.parse('https://app.auralis.auralis/player.html')), isTrue);
      expect(isPlayerPage(Uri.parse('http://app.auralis.auralis/player.html')), isFalse);
      expect(isPlayerPage(Uri.parse('https://www.youtube.com/watch?v=x')), isFalse);
      expect(isPlayerPage(Uri.parse('https://app.auralis.auralis.evil.com/')), isFalse);
    });

    test('Anmeldung: nur Google/YouTube', () {
      expect(isSignInHost(Uri.parse('https://accounts.google.com/x')), isTrue);
      expect(isSignInHost(Uri.parse('https://accounts.google.ch/x')), isTrue);
      expect(isSignInHost(Uri.parse('https://www.youtube.com/')), isTrue);
      expect(isSignInHost(Uri.parse('http://accounts.google.com/x')), isFalse);
      expect(isSignInHost(Uri.parse('https://accounts.google.com.evil.io/x')), isFalse);
      expect(isSignInHost(Uri.parse('https://evil.example/')), isFalse);
    });
  });

  group('Player-Steuerung mit offiziellem Player', () {
    late PlayerController p;
    late List<String> sent;

    setUp(() {
      p = PlayerController(volume: 0.5);
      sent = [];
      p.attachEngine((c) async => sent.add(c));
    });

    test('vor "bereit" geht nichts raus, danach Lautstärke und Titel', () {
      p.playList(_tracks, 1, source: 'Mix');
      expect(sent, isEmpty);
      expect(p.hasSound, isTrue);
      p.handle(const PlayerReady());
      expect(sent, ['auralis.volume(50)', 'auralis.load("bbbbbbbbbbb",0.0)']);
    });

    test('Bedienung wird weitergegeben, Zustand kommt vom Player', () {
      p.handle(const PlayerReady());
      p.playList(_tracks, 0);
      p.handle(const PlayerStateChanged(YtState.playing));
      expect(p.playing, isTrue);
      sent.clear();
      p.togglePlay();
      expect(sent, ['auralis.pause()']);
      p.handle(const PlayerStateChanged(YtState.paused));
      expect(p.playing, isFalse);
      p.togglePlay();
      expect(sent.last, 'auralis.play()');
      p.handle(const PlayerTime(Duration(seconds: 30), Duration(seconds: 200)));
      expect(p.duration, const Duration(seconds: 200));
      p.seek(const Duration(seconds: 90));
      expect(sent.last, 'auralis.seek(90.0)');
      p.next();
      expect(sent.last, 'auralis.load("bbbbbbbbbbb",0.0)');
      p.setVolume(0.8);
      expect(sent.last, 'auralis.volume(80)');
    });

    test('Titel zu Ende: nächster, bei "diesen Titel wiederholen" von vorn', () {
      p.handle(const PlayerReady());
      p.playList(_tracks, 0);
      p.handle(const PlayerStateChanged(YtState.ended));
      expect(p.current!.id, 'bbbbbbbbbbb');
      p.cycleRepeat();
      p.cycleRepeat(); // eins
      sent.clear();
      p.handle(const PlayerStateChanged(YtState.ended));
      expect(p.current!.id, 'bbbbbbbbbbb');
      expect(sent, ['auralis.seek(0.0)', 'auralis.play()']);
    });

    test('gesperrter Titel wird übersprungen, aber nicht endlos', () {
      p.handle(const PlayerReady());
      p.playList(_tracks, 0);
      p.handle(const PlayerError(150));
      expect(p.current!.id, 'bbbbbbbbbbb');
      expect(p.notice, isNotNull);
      p.handle(const PlayerError(150));
      p.handle(const PlayerError(150));
      expect(p.playing, isFalse);
      expect(sent.last, 'auralis.stop()');
    });

    test('neues Laden der Seite setzt an der Stelle fort', () {
      p.handle(const PlayerReady());
      p.playList(_tracks, 2);
      p.handle(const PlayerTime(Duration(seconds: 42), Duration(seconds: 180)));
      sent.clear();
      p.handle(const PlayerReady());
      expect(sent.last, 'auralis.load("ccccccccccc",42.0)');
    });
  });

  group('Windows-Mediensteuerung', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('auralis/media');
    late List<MethodCall> calls;
    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c);
        return true;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    test('meldet Titel und Zustand nur bei Änderungen', () async {
      final p = PlayerController();
      final m = MediaControls(p)..start();
      p.playList(_tracks, 0);
      p.handle(const PlayerTime(Duration(seconds: 1), Duration(seconds: 100)));
      p.handle(const PlayerTime(Duration(seconds: 2), Duration(seconds: 100)));
      await Future<void>.delayed(Duration.zero);
      final updates = calls.where((c) => c.method == 'update').toList();
      expect(updates, hasLength(1), reason: 'Fortschritt allein schickt nichts');
      expect(updates.single.arguments, containsPair('title', 'Nachtzug'));
      expect(updates.single.arguments, containsPair('playing', true));
      p.togglePlay();
      await Future<void>.delayed(Duration.zero);
      expect(calls.last.arguments, containsPair('playing', false));
      m.dispose();
    });

    test('Tasten steuern den Player; Unbekanntes wird ignoriert', () {
      final p = PlayerController()..playList(_tracks, 0);
      final m = MediaControls(p);
      m.handleButton('pause');
      expect(p.playing, isFalse);
      m.handleButton('pause');
      expect(p.playing, isFalse, reason: 'Pause schaltet nicht um');
      m.handleButton('play');
      expect(p.playing, isTrue);
      m.handleButton('next');
      expect(p.current!.id, 'bbbbbbbbbbb');
      m.handleButton('previous');
      expect(p.current!.id, 'aaaaaaaaaaa');
      m.handleButton('rm -rf');
      m.handleButton(42);
      expect(p.current!.id, 'aaaaaaaaaaa');
    });
  });
}
