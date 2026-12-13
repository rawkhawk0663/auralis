# Sicherheit / Security

## Lücke melden / Reporting a vulnerability

Bitte **nicht** als öffentliches Issue. Nutze „Report a vulnerability“ unter
*Security → Advisories* in diesem Projekt (private Meldung). Wir melden uns
innert 7 Tagen.

Please do **not** open a public issue. Use "Report a vulnerability" under
*Security → Advisories* in this repository (private report). We aim to reply
within 7 days.

## Unterstützte Versionen / Supported versions

Nur die jeweils neueste Version unter *Releases*. / Only the latest release.

## Kurzüberblick / At a glance

- Anmeldung bei Google mit OAuth 2.0 + PKCE über den System-Browser (Windows)
  bzw. die Google-Play-Dienste (Android). Auralis sieht nie ein Passwort.
- Nur Leserechte (`youtube.readonly`).
- Dauerhafter Zugang nur im Schlüsselspeicher des Systems
  (Windows: DPAPI / Anmeldeinformationen, Android: Keystore). Kurzlebige
  Zugänge nur im Arbeitsspeicher.
- Verbindungen nur zu einer festen Liste von Google-Adressen, nur über HTTPS,
  nur mit Zertifikaten der Google-Stammzertifizierungsstellen (Pinning).
- Updates für Windows sind mit Ed25519 unterschrieben; die App installiert nur
  unterschriebene, neuere Versionen.
- Jede Release-Datei hat einen Herkunftsnachweis von GitHub (Attestation).

Details: [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md)
