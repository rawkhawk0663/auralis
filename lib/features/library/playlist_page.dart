import 'package:material_ui/material_ui.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../core/music_source.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../../widgets/action_menu.dart';
import 'item_actions.dart';
import 'track_list.dart';

/// Eine Playlist: Kopf mit Cover, Abspielen, Titelliste.
class PlaylistPage extends StatefulWidget {
  const PlaylistPage({super.key, required this.playlist, this.onBack});
  final Playlist playlist;
  final VoidCallback? onBack;

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  Future<List<Track>>? _tracks;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tracks ??= _load();
  }

  @override
  void didUpdateWidget(PlaylistPage old) {
    super.didUpdateWidget(old);
    if (old.playlist.id != widget.playlist.id) _tracks = _load();
  }

  Future<List<Track>> _load() async {
    try {
      return await AppScope.of(context).source.tracksOf(widget.playlist);
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Playlist laden');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final c = context.au;
    final p = widget.playlist;
    final text = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final liked = p.id == likedPlaylistId;
    return FutureBuilder<List<Track>>(
      future: _tracks,
      builder: (context, snap) {
        final tracks = snap.data ?? const <Track>[];
        return ListenableBuilder(
          listenable: s.player,
          builder: (context, _) {
            final playingHere = s.player.sourceTitle == p.title && s.player.playing;
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [(liked ? c.glow.last : coverColorFor(p.title)).withValues(alpha: 0.45), Colors.transparent],
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.onBack != null)
                          AuIconButton(AuIcon.chevronLeft, label: tr('Zurück', 'Back'), onPressed: widget.onBack, color: Theme.of(context).colorScheme.onSurface),
                        const SizedBox(height: 8),
                        Flex(
                          direction: wide ? Axis.horizontal : Axis.vertical,
                          crossAxisAlignment: wide ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            liked
                                ? Container(
                                    width: wide ? 200 : 160,
                                    height: wide ? 200 : 160,
                                    decoration: BoxDecoration(gradient: c.gradient(c.glow), borderRadius: BorderRadius.circular(8)),
                                    child: Center(child: AuIconView(AuIcon.heartFilled, size: 64, color: c.onGlow)),
                                  )
                                : Cover(title: p.title, image: p.thumbnail, size: wide ? 200 : 160, radius: 8),
                            SizedBox(width: wide ? 24 : 0, height: wide ? 0 : 16),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tr('Playlist', 'Playlist'), style: text.labelLarge),
                                  const SizedBox(height: 6),
                                  Text(p.title, style: (wide ? text.displaySmall : text.headlineMedium)?.copyWith(height: 1.05)),
                                  const SizedBox(height: 8),
                                  Text(
                                    snap.hasData ? '${p.owner} · ${tr('${tracks.length} Songs', '${tracks.length} songs')}' : p.owner,
                                    style: TextStyle(color: c.muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 16, vertical: 4),
                    child: Row(
                      children: [
                        GlowPlayButton(
                          playing: playingHere,
                          onPressed: tracks.isEmpty
                              ? null
                              : () => playingHere ? s.player.togglePlay() : s.player.playList(tracks, 0, source: p.title),
                        ),
                        const SizedBox(width: 12),
                        AuIconButton(
                          AuIcon.shuffle,
                          label: tr('Zufallswiedergabe', 'Shuffle'),
                          active: s.player.shuffle,
                          size: 26,
                          onPressed: s.player.toggleShuffle,
                        ),
                        const SizedBox(width: 4),
                        MoreButton(actions: () => playlistActions(context, p), label: tr('Weitere Optionen für ${p.title}', 'More options for ${p.title}')),
                      ],
                    ),
                  ),
                ),
                if (snap.connectionState != ConnectionState.done)
                  const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
                else if (snap.hasError)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: AuIcon.note,
                      title: tr('Konnte nicht geladen werden', 'Could not be loaded'),
                      text: tr('Prüfe die Internetverbindung und versuche es nochmals.', 'Check your internet connection and try again.'),
                      action: OutlinedButton(onPressed: () => setState(() => _tracks = _load()), child: Text(tr('Nochmals', 'Retry'))),
                    ),
                  )
                else if (tracks.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(icon: AuIcon.note, title: tr('Noch leer', 'Still empty'), text: tr('In dieser Playlist sind noch keine Titel.', 'This playlist has no songs yet.')),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(wide ? 16 : 8, 8, wide ? 16 : 8, 32),
                    sliver: TrackList(tracks: tracks, source: p.title, showHeader: wide),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
