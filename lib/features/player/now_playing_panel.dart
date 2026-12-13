import 'package:material_ui/material_ui.dart';

import 'player_stage.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../../widgets/action_menu.dart';
import '../library/item_actions.dart';
import '../shell/shell_state.dart';

/// Spalte rechts (Computer): grosses Cover, Titel, „Als Nächstes“.
class NowPlayingPanel extends StatelessWidget {
  const NowPlayingPanel({super.key, required this.shell});
  final ShellState shell;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final c = context.au;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final p = s.player;
        final t = p.current;
        // Das Player-Fenster liegt oben fest und blättert nicht mit (es wird
        // über die App gelegt und würde sonst über andere Teile rutschen).
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.sourceTitle ?? tr('Läuft gerade', 'Now playing'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                      ),
                      AuIconButton(
                        AuIcon.close,
                        label: tr('Seitenleiste schliessen', 'Close side panel'),
                        onPressed: shell.toggleNowPlaying,
                        size: 18,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (t != null)
                    LayoutBuilder(
                      builder: (context, box) => PlayerSlot(
                        size: Size.square(box.maxWidth),
                        fallback: Cover(title: t.title, image: t.thumbnail, size: box.maxWidth, radius: 10),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (t == null)
                    EmptyState(
                      icon: AuIcon.note,
                      title: tr('Noch nichts gewählt', 'Nothing chosen yet'),
                      text: tr('Wähle links eine Playlist und tippe einen Titel an.', 'Pick a playlist on the left and tap a song.'),
                    )
                  else ...[
                    Text(t.title, style: text.titleLarge),
                    const SizedBox(height: 4),
                    Text(t.artist, style: TextStyle(color: c.muted)),
                    if (p.notice != null) ...[
                      const SizedBox(height: 10),
                      Text(p.notice!, style: TextStyle(color: c.sky.first, fontSize: 13)),
                    ],
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(color: c.cardHigh, borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Als Nächstes', 'Up next'), style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          if (p.upNext().isEmpty) Text(tr('Danach ist Schluss.', 'Nothing after this.'), style: TextStyle(color: c.muted)),
                          for (final (i, n) in p.upNext(4).indexed)
                            ActionMenuArea(
                              actions: () => trackActions(context, n, onPlay: () => p.playList(p.queue, p.index + 1 + i, source: p.sourceTitle), queueIndex: p.index + 1 + i),
                              builder: (context, hovered) => Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                    borderRadius: BorderRadius.circular(6),
                                    onTap: () => p.playList(p.queue, p.index + 1 + i, source: p.sourceTitle),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Row(
                                        children: [
                                          Cover(title: n.title, image: n.thumbnail, size: 40, radius: 4),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  n.title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontWeight: FontWeight.w500),
                                                ),
                                                Text(
                                                  n.artist,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(color: c.muted, fontSize: 13),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  ),
                                  MoreButton(
                                    visible: hovered,
                                    actions: () => trackActions(context, n, onPlay: () => p.playList(p.queue, p.index + 1 + i, source: p.sourceTitle), queueIndex: p.index + 1 + i),
                                    label: tr('Weitere Optionen für ${n.title}', 'More options for ${n.title}'),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
