# Auralis

**[English](README.en.md)**

Auralis ist ein Musik-Player für **YouTube Premium** – für Windows 10/11.
Bibliothek links, Inhalt in der Mitte, Player-Leiste unten; im schmalen Fenster unten
Start / Suche / Bibliothek und ein Mini-Player.

> Auralis ist **nur für Mitglieder von YouTube Premium** gedacht. Es umgeht
> nichts: Werbefreiheit und Hintergrundwiedergabe kommen vom Premium-Abo.
> Auralis ist kein Produkt von Google oder YouTube.

## Stand

- [x] Grundgerüst, Design (hell und dunkel), Deutsch und Englisch
- [x] Premium-Bestätigung, Anmeldung mit Google (nur Leserechte)
- [x] Bibliothek (Playlists, „Mag ich“), Suche, Warteschlange, Tastenkürzel
- [x] Updates in der App (unterschrieben)
- [x] **Wiedergabe** über den offiziellen YouTube-Player. Ohne Werbung nur, wenn man im Player bei YouTube angemeldet ist (*Einstellungen → Player*).
- [x] **Kontextmenüs** (Rechtsklick, langes Drücken oder „…“): als Nächstes abspielen, zur Warteschlange, in YouTube Music öffnen, Link kopieren
- [x] **Medientasten** der Tastatur und Windows-Mediensteuerung (Titel neben der Lautstärke-Anzeige)
- [ ] Playlists bearbeiten, „Mag ich“ setzen

## Installieren

Unter [Releases](../../releases/latest):
- **Windows:** `Auralis-Setup.exe` herunterladen und starten.

Echtheit prüfen: `gh attestation verify <datei> --repo rawkhawk0663/auralis`.

## Sicherheit

Siehe [SECURITY.md](SECURITY.md) und das [Bedrohungsmodell](docs/THREAT_MODEL.md).

## Tastenkürzel (Computer)

| Taste | Wirkung |
|---|---|
| Leertaste | Abspielen / Pause |
| Strg + K | Suche |
| Strg + ← / → | Vorheriger / nächster Titel |
| Escape | Seite schliessen |

## Lizenz

GPL-3.0, siehe [LICENSE](LICENSE).
