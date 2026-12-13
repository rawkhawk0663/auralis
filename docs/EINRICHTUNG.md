# Einrichtung (einmalig)

Damit Anmeldung und Updates funktionieren, braucht es ein paar Schlüssel.
Sie gehören **nie** in den Code, sondern als Geheimnis ins GitHub-Projekt:
*Settings → Secrets and variables → Actions*.

## 1. Google Cloud (Anmeldung)

1. <https://console.cloud.google.com/> → neues Projekt „Auralis“.
2. *APIs & Services → Library* → **YouTube Data API v3** aktivieren.
3. *OAuth consent screen* (Google Auth Platform): Typ „External“, App-Name „Auralis“,
   Berechtigung `.../auth/youtube.readonly`. Solange die App im Modus „Testing“ ist,
   unter *Audience → Test users* die eigene Google-Adresse eintragen.
4. *Clients → Create client*:
   - **Desktop app** → Client-ID und Client-Secret als Geheimnisse
     `GOOGLE_DESKTOP_CLIENT_ID` und `GOOGLE_DESKTOP_CLIENT_SECRET` hinterlegen.
   - **Android** → Paketname `app.auralis.auralis`, dazu der SHA-1-Fingerabdruck
     des Signier-Schlüssels (siehe 3.). Für Android gibt es kein Geheimnis.

## 2. Update-Unterschrift (Windows)

Einmal ausführen (Claude kann das übernehmen):

```bash
dart run tool/update_key.dart
```

- `AURALIS_UPDATE_KEY` → als **Secret** (geheim, zusätzlich im Passwort-Manager aufbewahren).
- `AURALIS_UPDATE_PUBKEY` → als **Variable** (öffentlich, wird in die App eingebaut).

Geht der private Schlüssel verloren, braucht es einen neuen und eine Neuinstallation.

## 3. Android-Signier-Schlüssel

```bash
keytool -genkeypair -v -keystore auralis.jks -alias auralis -keyalg RSA -keysize 4096 -validity 10000
```

- Datei als Base64 → Secret `AURALIS_KEYSTORE` (`base64 -w0 auralis.jks`).
- Passwort → Secret `AURALIS_KEYSTORE_PASSWORD` (gleich für Datei und Schlüssel).
- SHA-1 für Google (Schritt 1): `keytool -list -v -keystore auralis.jks -alias auralis`.
- Die Datei danach nur im Passwort-Manager aufbewahren, nie im Projekt.

## 4. Im GitHub-Projekt einschalten

*Settings → Code security*: **Dependabot alerts**, **Dependabot security updates**,
**Secret scanning** und **Private vulnerability reporting** einschalten.
