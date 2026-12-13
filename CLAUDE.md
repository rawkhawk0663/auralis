# Auralis – Hinweise für die Entwicklung

Auralis ist ein Musik-Player für YouTube Premium (Windows und Android), Flutter.
Hauptgeräte des Besitzers: Windows-Surface und ein Android-Handy. Der Besitzer
programmiert nicht selbst: Änderungen in einfacher Sprache erklären, ohne Fachjargon.

Phasen: **1** Grundgerüst, Sicherheit, Anmeldung, Bibliothek, Suche (fertig) ·
**2** Wiedergabe über den offiziellen YouTube-Player (fertig) · **3** Kontextmenüs, Playlists bearbeiten, Medientasten, Mitteilungen.

## Grundsätze (nie brechen)
- **Sicherheit zuerst** (Wunsch des Besitzers: „MUSS sicher gegen Hacker sein“).
  Jede Änderung gegen [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) prüfen und dort nachführen.
  - Netzwerk nur über `GoogleHttp` (`lib/core/net/secure_http.dart`): feste Adressliste,
    Zertifikats-Pinning, keine Weiterleitungen. Neue Adressen nur bewusst ergänzen.
  - Tokens nie in Dateien, Logs, `toString` oder Fehlermeldungen. Refresh-Token nur in
    `SecretStore`. Fehlertexte von Servern nie anzeigen.
  - Alles von aussen (YouTube-Antworten, Eingaben) durch `Sanitize`.
  - Updates nur mit gültiger Ed25519-Unterschrift (`update_signature.dart`).
  - Nur Berechtigung `youtube.readonly`, solange nichts anderes nötig ist.
  - GitHub Actions immer auf Commit-Kennung pinnen; Rechte so knapp wie möglich.
- **Nur für YouTube Premium** (`lib/core/premium.dart`): Bestätigung einmal im Jahr.
  Nichts einbauen, das Werbung oder Einschränkungen von YouTube umgeht. Nur offizielle
  Schnittstellen (YouTube Data API v3, offizieller Player).
- **Keine persönlichen Daten im Projekt** (öffentlich). Tests und Bildschirmfotos nur mit
  erfundenen Daten (`DemoSource`, Start mit `--dart-define=AURALIS_DEMO=true`).
- **Keine Hinweise auf andere Apps** in Kommentaren, Tests und Doku. Dienste, mit denen
  Auralis arbeitet (YouTube, Google), dürfen genannt werden.

## Sprache
- Oberfläche Deutsch (Schweizer Schreibweise, „ss“ statt „ß“) und Englisch. **Jeder sichtbare
  Text** als `tr('Deutsch', 'English')` (`lib/app/l10n.dart`), kein `const` um `tr(...)`.
- Code-Kommentare deutsch, Bezeichner englisch.
- `README.md` / `README.en.md` bei sichtbaren Änderungen nachführen.

## Technik
- Flutter 3.50.3. **`package:material_ui/material_ui.dart`** statt `package:flutter/material.dart`.
- Design: dunkle Karten `#18191D` auf `#0D0E11`, Schriften Sora (Titel) und IBM Plex Sans.
  Farben in `AuralisColors` (`lib/app/theme.dart`, `context.au`): **Glut** (Gelb → Orange)
  für Abspielen/Hauptknöpfe/Logo, **Himmel** (Türkis → Blau) für Hinweise, **Mint** für „Mag ich“.
  Eigene Symbole in `lib/widgets/au_icons.dart` (SVG, `AuIconView`).
- Aufbau: `lib/features/shell/home_shell.dart`. Ab 900 Punkten Breite Bibliothek links,
  Inhalt Mitte, ab 1240 rechts „Läuft gerade“, unten `PlayerBar`. Darunter `NavigationBar`
  + `MiniPlayer`. Tasten: Leertaste, Strg+K, Strg+←/→, Escape.
- Fenster ohne Windows-Titelleiste, drei runde Knöpfe (`lib/app/window_buttons.dart`).
- Anmeldung: Windows über System-Browser + `127.0.0.1` (`DesktopGoogleAuth`),
  Android über Play-Dienste (`AndroidGoogleAuth` ↔ Kanal `auralis/auth` in `MainActivity.kt`).
- **Ton (Phase 2):** offizieller YouTube-Player (IFrame-API) in einem eingebetteten Fenster:
  Windows `webview_flutter_windows` (WebView2, feste Version), Android `webview_flutter`.
  `lib/core/playback/player_protocol.dart` (Seite, geprüfte Nachrichten/Befehle, Absender
  `https://app.auralis.auralis`), `player_surface.dart` (Fenster je Gerät),
  `features/player/player_stage.dart` (ein Fenster über der App, wandert zum sichtbaren
  `PlayerSlot`, sonst 200 × 200 unten rechts). `PlayerController` bekommt die Nachrichten
  über `handle`. YouTube-Regeln: Player sichtbar und ≥ 200 × 200, Android kein Hintergrund-Ton.
  YouTube-Anmeldung im Player nur unter Windows (Einstellungen → Player).
- Daten: `<ApplicationSupport>/einstellungen.json` (Darstellung, Sprache, Premium-Datum,
  Lautstärke), `fehler.log` (geschwärzt), `update.log`.
- Einrichtung der Schlüssel: [docs/EINRICHTUNG.md](docs/EINRICHTUNG.md).

## Bauen und Prüfen
- `flutter analyze` und `flutter test` müssen sauber sein.
- Releases baut `.github/workflows/build.yml` bei jedem Push auf `main`
  (Version `0.1.<Laufnummer>`). `security.yml`: OSV-Scanner und Gitleaks.
- Android-Release wird verkleinert (R8). Nach neuen Android-Bausteinen einen Release-Build testen.
