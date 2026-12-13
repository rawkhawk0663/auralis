import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../core/app_scope.dart';
import '../../core/music_source.dart';
import '../../core/youtube/links.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/action_menu.dart';
import '../../widgets/au_icons.dart';

/// Einträge im Kontextmenü eines Titels. [onPlay] fehlt, wo „Abspielen“ nichts
/// Neues wäre; [queueIndex] ergänzt „Aus der Warteschlange entfernen“.
List<MenuAction> trackActions(BuildContext context, Track t, {VoidCallback? onPlay, int? queueIndex}) {
  final s = AppScope.of(context);
  final link = YouTubeLinks.track(t.id);
  return [
    if (onPlay != null) MenuAction(AuIcon.play, tr('Abspielen', 'Play'), onPlay),
    MenuAction(AuIcon.playNext, tr('Als Nächstes abspielen', 'Play next'), () {
      s.player.playNext(t);
      showNote(context, tr('Kommt als Nächstes.', 'Playing next.'));
    }),
    if (queueIndex == null)
      MenuAction(AuIcon.queue, tr('Zur Warteschlange hinzufügen', 'Add to queue'), () {
        s.player.addToQueue([t]);
        showNote(context, tr('Zur Warteschlange hinzugefügt.', 'Added to queue.'));
      })
    else
      MenuAction(AuIcon.remove, tr('Aus der Warteschlange entfernen', 'Remove from queue'), () => s.player.removeFromQueue(queueIndex)),
    if (link != null) ...[
      MenuAction(AuIcon.external, tr('In YouTube Music öffnen', 'Open in YouTube Music'), () => YouTubeLinks.open(link)),
      MenuAction(AuIcon.link, tr('Link kopieren', 'Copy link'), () => _copy(context, link)),
    ],
  ];
}

/// Einträge im Kontextmenü einer Playlist. [onOpen] fehlt, wenn sie schon offen ist.
List<MenuAction> playlistActions(BuildContext context, Playlist p, {VoidCallback? onOpen}) {
  final link = p.id == likedPlaylistId ? YouTubeLinks.playlist(YouTubeLinks.likedPlaylist) : YouTubeLinks.playlist(p.id);
  return [
    if (onOpen != null) MenuAction(AuIcon.library, tr('Öffnen', 'Open'), onOpen),
    MenuAction(AuIcon.play, tr('Abspielen', 'Play'), () => _withTracks(context, p, (s, tracks) => s.player.playList(tracks, 0, source: p.title))),
    MenuAction(AuIcon.shuffle, tr('Zufällig abspielen', 'Shuffle play'),
        () => _withTracks(context, p, (s, tracks) => s.player.playList(tracks, 0, source: p.title, shuffle: true))),
    MenuAction(AuIcon.queue, tr('Zur Warteschlange hinzufügen', 'Add to queue'), () {
      _withTracks(context, p, (s, tracks) {
        final n = s.player.addToQueue(tracks);
        if (context.mounted) showNote(context, tr('$n Titel zur Warteschlange hinzugefügt.', 'Added $n songs to the queue.'));
      });
    }),
    if (link != null) ...[
      MenuAction(AuIcon.external, tr('In YouTube Music öffnen', 'Open in YouTube Music'), () => YouTubeLinks.open(link)),
      if (p.id != likedPlaylistId) MenuAction(AuIcon.link, tr('Link kopieren', 'Copy link'), () => _copy(context, link)),
    ],
  ];
}

Future<void> _copy(BuildContext context, Uri link) async {
  await Clipboard.setData(ClipboardData(text: link.toString()));
  if (context.mounted) showNote(context, tr('Link kopiert.', 'Link copied.'));
}

/// Lädt die Titel einer Playlist und führt dann [then] aus.
Future<void> _withTracks(BuildContext context, Playlist p, void Function(AppServices s, List<Track> tracks) then) async {
  final s = AppScope.of(context);
  try {
    final tracks = await s.source.tracksOf(p);
    if (tracks.isEmpty) {
      if (context.mounted) showNote(context, tr('Diese Playlist ist leer.', 'This playlist is empty.'));
      return;
    }
    then(s, tracks);
  } catch (e, st) {
    ErrorLog.record(e, st, where: 'Playlist für Kontextmenü laden');
    if (context.mounted) showNote(context, tr('Die Playlist konnte nicht geladen werden.', 'The playlist could not be loaded.'));
  }
}
