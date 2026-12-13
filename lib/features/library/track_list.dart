import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/action_menu.dart';
import '../../widgets/visuals.dart';
import 'item_actions.dart';

/// Titelliste (als Sliver). Antippen spielt ab dieser Stelle; Rechtsklick oder
/// langes Drücken öffnet das Kontextmenü.
class TrackList extends StatelessWidget {
  const TrackList({super.key, required this.tracks, required this.source, this.showHeader = true});
  final List<Track> tracks;
  final String source;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return SliverList.builder(
      itemCount: tracks.length + (showHeader ? 1 : 0),
      itemBuilder: (context, i) {
        if (showHeader && i == 0) {
          return Container(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: DefaultTextStyle(
              style: TextStyle(color: c.muted, fontSize: 13),
              child: Row(
                children: [
                  const SizedBox(width: 36, child: Text('#', textAlign: TextAlign.center)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tr('Titel', 'Title'))),
                  SizedBox(width: 60, child: Text(tr('Dauer', 'Time'), textAlign: TextAlign.right)),
                  const SizedBox(width: 44),
                ],
              ),
            ),
          );
        }
        final index = showHeader ? i - 1 : i;
        return TrackRow(track: tracks[index], number: index + 1, onTap: () => AppScope.of(context).player.playList(tracks, index, source: source));
      },
    );
  }
}

class TrackRow extends StatelessWidget {
  const TrackRow({super.key, required this.track, required this.onTap, this.number});
  final Track track;
  final VoidCallback onTap;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final c = context.au;
    final current = s.player.current?.id == track.id;
    final accent = Theme.of(context).colorScheme.primary;
    List<MenuAction> actions() => trackActions(context, track, onPlay: onTap);
    return ActionMenuArea(
      actions: actions,
      builder: (context, hovered) => Row(
        children: [
          Expanded(child: _body(context, current, accent, c, s)),
          MoreButton(actions: actions, visible: hovered, label: tr('Weitere Optionen für ${track.title}', 'More options for ${track.title}')),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, bool current, Color accent, AuralisColors c, AppServices s) {
    return Semantics(
      button: true,
      label: tr('${track.title} von ${track.artist} abspielen', 'Play ${track.title} by ${track.artist}'),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                if (number != null)
                  SizedBox(
                    width: 36,
                    child: Text(
                      current && s.player.playing ? '♪' : '$number',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: current ? accent : c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                if (number != null) const SizedBox(width: 12),
                Cover(title: track.title, image: track.thumbnail, size: 44, radius: 4),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w500, color: current ? accent : null)),
                      const SizedBox(height: 2),
                      Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 13)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 60,
                  child: Text(
                    track.duration == null ? '' : formatDuration(track.duration),
                    textAlign: TextAlign.right,
                    style: TextStyle(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
