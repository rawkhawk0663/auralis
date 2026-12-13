# Bedrohungsmodell Auralis

Stand: Phase 2 (Grundgerüst, Anmeldung, Bibliothek, Suche, Wiedergabe über den offiziellen Player).
Methode: STRIDE pro Bereich. Jede Massnahme nennt die Stelle im Code.

## Was schützen wir?

| Wert | Warum wichtig |
|---|---|
| Google-Zugang (Refresh-Token) | Damit könnte jemand dauerhaft die YouTube-Daten lesen. |
| Zugangsschlüssel (Access-Token, 1 h) | Kurzzeitiger Zugriff auf die YouTube-Daten. |
| Die App selbst (Programmdateien) | Eine untergeschobene Fassung hätte vollen Zugriff auf den Benutzer. |
| Bibliothek, Suchverlauf | Privatsphäre. |

## Angreifer

1. **Im Netz** (öffentliches WLAN, falsches Zertifikat, umgeleitete DNS).
2. **Andere Programme auf dem gleichen Gerät** (Schadsoftware ohne Admin-Rechte, fremde Apps auf Android).
3. **Gefälschte Updates** (übernommenes Download-Konto, manipulierte Datei).
4. **Bösartige Inhalte** von YouTube (Titel mit Steuerzeichen, präparierte Bild-Adressen).
5. **Lieferkette** (verseuchte Bausteine, Actions, durchgesickerte Schlüssel im Code).

Ausserhalb: Ein Angreifer mit Admin-/Root-Rechten auf dem Gerät oder mit dem entsperrten Handy in der Hand.

## STRIDE

### Anmeldung (`lib/core/auth/google_auth.dart`, `MainActivity.kt`)
| Bedrohung | Massnahme |
|---|---|
| **S**poofing: fremdes Programm fängt den Anmelde-Code ab | PKCE S256 (`lib/core/security/pkce.dart`); Rückleitung nur an `127.0.0.1` auf zufälligem Port (RFC 8252); `state` mit 256 Bit Zufall, Vergleich in konstanter Zeit. |
| Spoofing: gefälschte Anmeldeseite | System-Browser statt eingebetteter Ansicht; Android über Google-Play-Dienste. |
| **T**ampering: manipulierte Antwort des Token-Servers | Nur HTTPS mit Pinning; strenge Prüfung (`Tokens.fromResponse`: Typ, Länge, Ablauf, Bearer, Berechtigung). |
| **I**nformation disclosure: Token im Log | `Redact.secrets` vor jedem Eintrag in `fehler.log`; `Tokens.toString` ohne Inhalt; Fehlertexte des Servers werden nie angezeigt. |
| Information disclosure: Token auf der Festplatte | Refresh-Token nur im System-Schlüsselspeicher (`OsSecretStore`); Android speichert gar nichts. Keine Android-Sicherung (`allowBackup=false`, `data_extraction_rules.xml`). |
| **E**levation: mehr Rechte als nötig | Nur `youtube.readonly`; Android filtert die Berechtigung zusätzlich in Kotlin. |
| Missbrauch nach Abmeldung | Abmelden widerruft den Zugang bei Google (`revoke`) und löscht ihn lokal. |

### Netzwerk (`lib/core/net/secure_http.dart`)
| Bedrohung | Massnahme |
|---|---|
| Mitlesen/Verändern (MITM) | Eigener `SecurityContext` **ohne** System-Zertifikate, nur Google Trust Services R1–R4 und GlobalSign R4 (`assets/certs/`). Ein vom Benutzer oder einer Firma installiertes Zertifikat reicht nicht. |
| Anfragen an fremde Server | Feste Liste erlaubter Adressen; keine Weiterleitungen; nur `https`. |
| Speicher fluten | Antworten höchstens 4 MB; Zeitlimits. |
| Android-Teile (spätere Player-Ansicht) | `network_security_config.xml`: kein `http`, keine Benutzer-Zertifikate. |

### Inhalte von YouTube (`lib/core/security/sanitize.dart`, `youtube_api.dart`)
| Bedrohung | Massnahme |
|---|---|
| Steuer-/Bidi-Zeichen in Titeln (Täuschung) | Werden entfernt, Länge begrenzt. |
| Bilder von fremden Servern (Tracking) | Nur `https` und nur `i.ytimg.com`, `yt3.ggpht.com`, `yt3.googleusercontent.com`, `lh3.googleusercontent.com`. |
| Ungültige IDs in Adressen | IDs nur aus `[A-Za-z0-9_-]`, höchstens 64 Zeichen. |
| Suche als Angriffsweg | Länge begrenzt, Steuerzeichen raus, sauber kodiert. |

### Player-Fenster (`lib/core/playback/`, `lib/features/player/player_stage.dart`)
Der Ton kommt vom offiziellen YouTube-Player in einem eingebetteten Browser-Fenster
(Windows: WebView2, Android: WebView). Dort läuft fremder Code (der Player von YouTube).
| Bedrohung | Massnahme |
|---|---|
| Player-Code greift auf Zugänge der App zu | Das Fenster bekommt nie einen Token. Die App spricht mit ihm nur über eine Nachrichten-Brücke. |
| Gefälschte Nachrichten aus dem Fenster | `PlayerMessage.parse`: nur vier bekannte Nachrichten, feste Felder, Zahlen mit Grenzen, höchstens 512 Zeichen. Nachrichten werden nur angenommen, solange die eigene Player-Seite angezeigt wird. Auf Android ist die Brücke technisch auch im YouTube-Rahmen sichtbar; sie kann dort aber nur diese geprüften Nachrichten auslösen. |
| Eingeschleuster Code über Befehle | `PlayerCommand`: Video-IDs nur aus `[A-Za-z0-9_-]`, Zahlen formatiert, keine freien Texte. |
| Umleitung auf fremde Seiten | Als Hauptseite nur `https://app.auralis.auralis/` (eigene Seite). Andere YouTube-Adressen gehen in den Browser, alles andere wird blockiert. Keine Popups, keine Berechtigungen (Kamera, Mikrofon, Ort), kein Dateizugriff (Android). |
| Fremde Skripte in der Seite | Inhaltsrichtlinie (CSP): Skripte und Rahmen nur von `www.youtube.com`/`s.ytimg.com`, keine Formulare, kein `base`. |
| YouTube-Anmeldung im Player (nur Windows, freiwillig) | Eigener Speicherort für das Player-Fenster (`player-webview`), getrennt von allem anderen. Während der Anmeldung sind nur Google-/YouTube-Adressen erlaubt. „Im Player abmelden“ löscht die Cookies. |
| Regeln von YouTube | Absender (`Referer`) mit App-Kennung, Player immer sichtbar und mindestens 200 × 200 Punkte, auf Android kein Ton im Hintergrund. |

### Updates (`lib/app/updater.dart`, `lib/app/update_signature.dart`)
| Bedrohung | Massnahme |
|---|---|
| Untergeschobene ZIP-Datei | Ed25519-Unterschrift über `auralis-update-v1\n<tag>\n<sha256>`; öffentlicher Schlüssel fest im Programm, privater nur als GitHub-Geheimnis. Ohne gültige Unterschrift keine Installation. |
| Ältere, verwundbare Version (Rollback) | Nur neuere Versionen; Versionsnummer ist Teil der Unterschrift. |
| Pfade ausserhalb des Ordners (Zip-Slip) | `extractZipSafely`: keine absoluten Pfade, kein `..`, kein `:`, Grössenlimit. |
| Umleitung auf fremde Server | Nur GitHub-Adressen, Weiterleitungen werden einzeln geprüft. |
| Android | Signiert mit festem Schlüssel; Android installiert ein Update nur mit gleichem Schlüssel. |

### Gerät (Android/Windows)
| Bedrohung | Massnahme |
|---|---|
| Tapjacking (Fenster über der App) | `filterTouchesWhenObscured` in `MainActivity.kt`. |
| Fremde Apps rufen Teile von Auralis auf | Nur die Startseite ist `exported`. Einzige Berechtigung: Internet. |
| Auseinandernehmen | R8 (Android), `--obfuscate` für den Dart-Code. |
| Installation | Windows: nur für den eigenen Benutzer, keine Admin-Rechte. |

### Lieferkette (`.github/`)
| Bedrohung | Massnahme |
|---|---|
| Verseuchte Bausteine | `pubspec.lock` fest (`--enforce-lockfile`); OSV-Scanner bei jeder Änderung und wöchentlich; Dependabot. |
| Übernommene GitHub Actions | Auf feste Commit-Kennungen gepinnt. |
| Schlüssel im Code | Gitleaks bei jeder Änderung; `.gitignore` für Schlüsseldateien. |
| Zu viele Rechte im Build | Standard nur „lesen“, schreiben nur pro Schritt; Geheimnisse nur über Umgebungsvariablen. |
| Gefälschte Downloads | Herkunftsnachweis (`gh attestation verify`) und `SHA256SUMS.txt`. |

## Bekannte Grenzen

- **Premium lässt sich nicht prüfen.** Die offizielle Schnittstelle verrät nicht, ob ein Konto Premium hat. Auralis fragt deshalb einmal im Jahr nach. Werbefreiheit setzt der offizielle Player selbst durch – nur wenn man im Player-Fenster bei YouTube angemeldet ist (Windows, wenn Google es zulässt; Android: Google sperrt Anmeldungen in App-Fenstern).
- **Der eingebettete Browser (WebView2 / Android-WebView)** wird vom Betriebssystem bzw. Google Play aktualisiert, nicht von Auralis. Der Windows-Baustein dafür (`webview_flutter_windows`) ist auf eine feste Version gepinnt.
- **Desktop-Client-Geheimnis:** Google behandelt es bei Desktop-Apps ausdrücklich als nicht geheim; die Sicherheit kommt von PKCE und der Rückleitung auf `127.0.0.1`.
- **Windows-Programm ist nicht mit einem Code-Signing-Zertifikat signiert** (kostenpflichtig). Daher die SmartScreen-Warnung beim ersten Start. Echtheit über Attestation/SHA-256 prüfbar.
- **Zertifikats-Pinning auf Stammzertifikate:** Wechselt Google die Stammzertifizierungsstelle, braucht es ein Update. Die Liste deckt alle heute von Google genutzten Stämme ab.
