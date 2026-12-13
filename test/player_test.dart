import 'package:auralis/core/device_settings.dart';
import 'package:auralis/core/player.dart';
import 'package:auralis/core/premium.dart';
import 'package:auralis/core/store/json_file.dart';
import 'package:auralis/core/youtube/youtube_api.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _tracks = [
  Track(id: 'a', title: 'A', artist: 'X', duration: Duration(minutes: 3)),
  Track(id: 'b', title: 'B', artist: 'X', duration: Duration(minutes: 3)),
  Track(id: 'c', title: 'C', artist: 'X', duration: Duration(minutes: 3)),
];

void main() {
  group('Player', () {
    test('Abspielen, Weiter, Ende der Liste, Wiederholen', () {
      final p = PlayerController()..playList(_tracks, 1, source: 'Test');
      expect(p.current?.id, 'b');
      expect(p.playing, isTrue);
      expect(p.upNext().map((t) => t.id), ['c']);
      p.next();
      expect(p.current?.id, 'c');
      p.next();
      expect(p.playing, isFalse, reason: 'am Ende hält der Player an');
      p.cycleRepeat(); // alle
      p.next();
      expect(p.current?.id, 'a');
      p.cycleRepeat(); // diesen Titel
      p.next();
      expect(p.current?.id, 'a');
    });
    test('Als Nächstes, Warteschlange, Entfernen', () {
      final p = PlayerController();
      const extra = Track(id: 'x', title: 'Extra', artist: 'Y');
      p.addToQueue([extra]);
      expect(p.current?.id, 'x', reason: 'leere Warteschlange: sofort abspielen');
      p.playList(_tracks, 0);
      p.playNext(extra);
      expect(p.queue.map((t) => t.id), ['a', 'x', 'b', 'c']);
      expect(p.addToQueue(const [Track(id: 'z', title: 'Z', artist: 'Y')]), 1);
      expect(p.queue.last.id, 'z');
      p.next();
      expect(p.current?.id, 'x');
      p.removeFromQueue(0);
      expect(p.current?.id, 'x', reason: 'laufender Titel bleibt');
      expect(p.index, 0);
      p.removeFromQueue(0);
      expect(p.queue.length, 4, reason: 'der laufende Titel lässt sich nicht entfernen');
    });
    test('Zufällig abspielen schaltet Zufall ein; Warteschlange hat eine Grenze', () {
      final p = PlayerController()..playList(_tracks, 0, shuffle: true);
      expect(p.shuffle, isTrue);
      expect(p.current, isNotNull);
      final many = [for (var i = 0; i < PlayerController.maxQueue + 10; i++) Track(id: 't$i', title: '$i', artist: 'Y')];
      p.playList(many, 0);
      expect(p.queue.length, PlayerController.maxQueue);
      expect(p.addToQueue(_tracks), 0);
    });
    test('Zurück: erst an den Anfang, dann zum vorherigen Titel', () {
      final p = PlayerController()..playList(_tracks, 2);
      p.seek(const Duration(seconds: 30));
      p.previous();
      expect(p.current?.id, 'c');
      expect(p.position, Duration.zero);
      p.previous();
      expect(p.current?.id, 'b');
    });
    test('Zufall springt nie auf denselben Titel', () {
      final p = PlayerController()..playList(_tracks, 0)..toggleShuffle();
      for (var i = 0; i < 20; i++) {
        final before = p.current?.id;
        p.next();
        expect(p.current?.id, isNot(before));
      }
    });
    test('Grenzen werden eingehalten', () {
      final p = PlayerController(volume: 5);
      expect(p.volume, 1);
      p.setVolume(-1);
      expect(p.volume, 0);
      p.playList(_tracks, 7);
      expect(p.current, isNull);
      p.playList(_tracks, 0);
      p.seek(const Duration(hours: 9));
      expect(p.position, const Duration(minutes: 3));
    });
  });

  group('Premium', () {
    late Directory tmp;
    late DeviceSettings settings;
    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('auralis-premium');
      settings = DeviceSettings(JsonFile('${tmp.path}/einstellungen.json'));
      await settings.load();
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('gesperrt ohne Bestätigung, offen danach, nach einem Jahr wieder gesperrt', () async {
      final gate = PremiumGate(settings);
      expect(gate.isUnlocked(), isFalse);
      await gate.confirm();
      expect(gate.isUnlocked(), isTrue);
      expect(gate.isUnlocked(DateTime.now().add(const Duration(days: 366))), isFalse);
      await gate.revoke();
      expect(gate.isUnlocked(), isFalse);
    });
    test('Datum in der Zukunft (verstellte Uhr) zählt nicht', () async {
      await settings.setPremiumConfirmed(DateTime.now().add(const Duration(days: 30)));
      expect(PremiumGate(settings).isUnlocked(), isFalse);
    });
    test('Bestätigung bleibt gespeichert', () async {
      await PremiumGate(settings).confirm();
      final again = DeviceSettings(JsonFile('${tmp.path}/einstellungen.json'));
      await again.load();
      expect(PremiumGate(again).isUnlocked(), isTrue);
    });
  });
}
