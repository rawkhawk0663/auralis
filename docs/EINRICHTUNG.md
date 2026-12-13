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

## 2. Update-Unterschrift (Windows)

Der öffentliche Teil steckt schon in der App. Den geheimen Teil als **Secret**
`AURALIS_UPDATE_KEY` hinterlegen (und zusätzlich im Passwort-Manager aufbewahren).
Ohne ihn sucht die App zwar Updates, öffnet für die Installation aber nur die Download-Seite.

## 3. Im GitHub-Projekt einschalten

*Settings → Code security*: **Dependabot alerts**, **Dependabot security updates**,
**Secret scanning** und **Private vulnerability reporting** einschalten.
