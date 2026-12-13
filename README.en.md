# Auralis

**[Deutsch](README.md)**

Auralis is a music player for **YouTube Premium** – for Windows 10/11 and Android.
Library on the left, content in the middle, player bar at the bottom; on phones
Home / Search / Library at the bottom plus a mini player.

> Auralis is **for YouTube Premium members only**. It circumvents nothing:
> ad-free and background playback come from the Premium subscription.
> Auralis is not a Google or YouTube product.

## Status

- [x] Foundation, design (light and dark), German and English
- [x] Premium confirmation, Google sign-in (read-only)
- [x] Library (playlists, "Liked"), search, queue, keyboard shortcuts
- [x] In-app updates (signed)
- [x] **Playback** via the official YouTube player. Ad-free only when signed in to YouTube in the player (Windows: *Settings → Player*; Google blocks this on Android). On Android, sound only plays while Auralis is open.
- [ ] Context menus, editing playlists, media keys

## Install

From [Releases](../../releases/latest):
- **Windows:** download and run `Auralis-Setup.exe`.
- **Android:** open `Auralis-Android.apk` on your phone.

Verify: `gh attestation verify <file> --repo rawkhawk0663/auralis`.

## Security

See [SECURITY.md](SECURITY.md) and the [threat model](docs/THREAT_MODEL.md).

## Keyboard shortcuts (desktop)

| Key | Action |
|---|---|
| Space | Play / pause |
| Ctrl + K | Search |
| Ctrl + ← / → | Previous / next track |
| Escape | Close page |

## Licence

GPL-3.0, see [LICENSE](LICENSE).
