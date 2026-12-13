import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/music_source.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../../widgets/action_menu.dart';
import '../shell/shell_state.dart';
import 'item_actions.dart';

/// Liste der Bibliothek (Seitenleiste am Computer, eigener Bereich im schmalen Fenster).
class LibraryList extends StatelessWidget {
  const LibraryList({super.key, required this.library, required this.shell, this.dense = false});
  final LibraryState library;
  final ShellState shell;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([library, shell]),
      builder: (context, _) {
        if (library.loading && library.items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            if (library.error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(library.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            for (final p in library.items) _LibraryTile(p: p, selected: shell.openPlaylist?.id == p.id, onTap: () => shell.open(p), dense: dense),
          ],
        );
      },
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({required this.p, required this.selected, required this.onTap, required this.dense});
  final Playlist p;
  final bool selected;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final liked = p.id == likedPlaylistId;
    return ActionMenuArea(
      actions: () => playlistActions(context, p, onOpen: onTap),
      builder: (context, _) => Material(
      color: selected ? c.cardHigh : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              if (liked)
                Container(
                  width: dense ? 48 : 60,
                  height: dense ? 48 : 60,
                  decoration: BoxDecoration(gradient: c.gradient(c.glow), borderRadius: BorderRadius.circular(6)),
                  child: Center(child: AuIconView(AuIcon.heartFilled, size: 22, color: c.onGlow)),
                )
              else
                Cover(title: p.title, image: p.thumbnail, size: dense ? 48 : 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(
                      liked ? tr('Playlist · automatisch', 'Playlist · automatic') : tr('Playlist · ${p.owner}', 'Playlist · ${p.owner}'),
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
    );
  }
}
