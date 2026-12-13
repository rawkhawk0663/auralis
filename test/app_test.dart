import 'dart:io';

import 'package:auralis/core/app_scope.dart';
import 'package:auralis/core/auth/google_auth.dart';
import 'package:auralis/core/device_settings.dart';
import 'package:auralis/core/music_source.dart';
import 'package:auralis/core/net/secure_http.dart';
import 'package:auralis/core/player.dart';
import 'package:auralis/core/premium.dart';
import 'package:auralis/core/security/secret_store.dart';
import 'package:auralis/core/store/json_file.dart';
import 'package:auralis/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

Future<AppServices> _services(Directory tmp, {bool demo = true}) async {
  final settings = DeviceSettings(JsonFile('${tmp.path}/einstellungen.json'));
  await settings.load();
  final http = FakeHttp((m, u, h, f) => const HttpReply(500, ''));
  return AppServices(
    settings: settings,
    auth: DesktopGoogleAuth(http: http, secrets: MemorySecretStore(), clientId: ''),
    premium: PremiumGate(settings),
    source: DemoSource(),
    player: PlayerController(),
    demo: demo,
  );
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('auralis-app'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<void> size(WidgetTester t, double w, double h) async {
    t.view.physicalSize = Size(w, h);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('Computer: Premium bestätigen, Playlist öffnen, Titel abspielen', (t) async {
    await size(t, 1400, 900);
    final s = await t.runAsync(() => _services(tmp));
    await t.pumpWidget(AuralisApp(services: s!));
    await t.pumpAndSettle();

    expect(find.text('Nur mit YouTube Premium'), findsOneWidget);
    final weiter = find.widgetWithText(FilledButton, 'Weiter');
    expect(t.widget<FilledButton>(weiter).onPressed, isNull, reason: 'erst nach dem Häkchen');
    await t.tap(find.byType(Checkbox));
    await t.pump();
    expect(t.widget<FilledButton>(weiter).onPressed, isNotNull);
    // Der Knopf ruft confirm() auf; das schreibt eine echte Datei, darum hier
    // ausserhalb der simulierten Zeit.
    await t.runAsync(() => s.premium.confirm());
    await t.pumpAndSettle();

    expect(find.text('Deine Bibliothek'), findsOneWidget);
    expect(find.text('Daily Mix 1'), findsWidgets);

    await t.tap(find.text('Roadtrip 2026').first);
    await t.pumpAndSettle();
    expect(find.text('Titel'), findsOneWidget);

    await t.tap(find.text('Low Tide').last);
    await t.pumpAndSettle();
    expect(s.player.current?.title, 'Low Tide');
    expect(s.player.sourceTitle, 'Roadtrip 2026');
    expect(find.text('Als Nächstes'), findsOneWidget);
    expect(find.text('Vorschau ohne Ton'), findsOneWidget);

    // Leertaste = Pause
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(s.player.playing, isFalse);

    // Rechtsklick auf einen Titel: Kontextmenü, „Als Nächstes abspielen“
    final before = s.player.queue.length;
    await t.tap(find.text('Satellites').first, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(find.text('Zur Warteschlange hinzufügen'), findsOneWidget);
    expect(find.text('Link kopieren'), findsOneWidget);
    await t.tap(find.text('Als Nächstes abspielen'));
    await t.pumpAndSettle();
    expect(s.player.queue.length, before + 1);
    expect(s.player.queue[s.player.index + 1].title, 'Satellites');
    expect(find.text('Kommt als Nächstes.'), findsOneWidget);

    // Rechtsklick auf eine Playlist in der Bibliothek: zur Warteschlange
    await t.tap(find.text('Abendruhe').first, buttons: kSecondaryButton, kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    await t.tap(find.text('Zur Warteschlange hinzufügen'));
    await t.pumpAndSettle();
    expect(s.player.queue.length, before + 1 + 8);
  });

  testWidgets('Schmales Fenster: Tab-Leiste, Suche, Mini-Player', (t) async {
    await size(t, 400, 860);
    final s = await t.runAsync(() => _services(tmp));
    await t.runAsync(() => s!.premium.confirm());
    await t.pumpWidget(AuralisApp(services: s!));
    await t.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    await t.tap(find.text('Suche').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'mara');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    expect(find.text('Nachtzug nach Lissabon'), findsOneWidget);

    await t.tap(find.text('Nachtzug nach Lissabon'));
    await t.pumpAndSettle();
    expect(s.player.current?.artist, 'Mara Velt');
    // Mini-Player zeigt den Titel; Antippen öffnet den grossen Player.
    await t.tap(find.text('Nachtzug nach Lissabon').last);
    await t.pumpAndSettle();
    expect(find.text('Wiedergabe aus'), findsOneWidget);
  });

  testWidgets('Ohne Demo und ohne Anmeldung: Anmeldeseite', (t) async {
    await size(t, 1200, 800);
    final s = await t.runAsync(() => _services(tmp, demo: false));
    await t.runAsync(() => s!.premium.confirm());
    await t.pumpWidget(AuralisApp(services: s!));
    await t.pumpAndSettle();
    expect(find.text('Mit Google anmelden'), findsOneWidget);
    expect(find.textContaining('nicht eingerichtet'), findsOneWidget);
  });
}
