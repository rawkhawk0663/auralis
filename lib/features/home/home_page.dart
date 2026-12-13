import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/music_source.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../../widgets/action_menu.dart';
import '../library/item_actions.dart';
import '../shell/shell_state.dart';

/// Startseite: Begrüssung, Schnellzugriff, eigene Playlists.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.library, required this.shell, this.leading});
  final LibraryState library;
  final ShellState shell;

  /// Im schmalen Fenster: Profil-Knopf oben links.
  final Widget? leading;

  static String greeting(DateTime now) {
    final h = now.hour;
    if (h < 11) return tr('Guten Morgen', 'Good morning');
    if (h < 18) return tr('Guten Tag', 'Good afternoon');
    return tr('Guten Abend', 'Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final items = library.items;
        final quick = items.take(6).toList();
        final mixes = items.where((p) => p.id != likedPlaylistId).toList();
        return ListView(
          padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 20, wide ? 24 : 16, 32),
          children: [
            Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(child: Text(greeting(DateTime.now()), style: text.headlineMedium)),
              ],
            ),
            const SizedBox(height: 20),
            if (library.loading && items.isEmpty) const Center(child: CircularProgressIndicator()),
            LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth >= 900 ? 3 : 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in quick)
                      SizedBox(width: (box.maxWidth - 8 * (cols - 1)) / cols, child: _QuickTile(p: p, onTap: () => shell.open(p))),
                  ],
                );
              },
            ),
            if (mixes.isNotEmpty) ...[
              const SizedBox(height: 32),
              Text(tr('Deine Playlists', 'Your playlists'), style: text.headlineSmall),
              const SizedBox(height: 12),
              SizedBox(
                height: wide ? 240 : 210,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: mixes.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => _PlaylistCard(p: mixes[i], size: wide ? 170 : 140, onTap: () => shell.open(mixes[i])),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.p, required this.onTap});
  final Playlist p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final liked = p.id == likedPlaylistId;
    return ActionMenuArea(
      actions: () => playlistActions(context, p, onOpen: onTap),
      builder: (context, _) => Material(
      color: c.cardHigh,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              liked
                  ? Container(width: 56, height: 56, decoration: BoxDecoration(gradient: c.gradient(c.glow)), child: Center(child: AuIconView(AuIcon.heartFilled, size: 20, color: c.onGlow)))
                  : Cover(title: p.title, image: p.thumbnail, size: 56, radius: 0),
              const SizedBox(width: 12),
              Expanded(child: Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({required this.p, required this.size, required this.onTap});
  final Playlist p;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return ActionMenuArea(
      actions: () => playlistActions(context, p, onOpen: onTap),
      builder: (context, _) => InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          width: size,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Cover(title: p.title, image: p.thumbnail, size: size, radius: 8),
              const SizedBox(height: 8),
              Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(p.owner, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 13)),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
