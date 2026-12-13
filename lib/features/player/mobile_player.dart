import 'package:material_ui/material_ui.dart';

import 'player_stage.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import 'player_widgets.dart';

/// Mini-Player über der Tab-Leiste (schmales Fenster). Anklicken öffnet den Vollbild-Player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.player,
      builder: (context, _) {
        final p = s.player;
        final t = p.current;
        if (t == null) return const SizedBox.shrink();
        final base = coverColorFor(t.title);
        final d = p.duration?.inMilliseconds ?? 0;
        final progress = d == 0 ? 0.0 : (p.position.inMilliseconds / d).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Material(
            color: Color.lerp(base, Colors.black, 0.35),
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const FullPlayer())),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Cover(title: t.title, image: t.thumbnail, size: 44, radius: 4),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
                              Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFDADDE3), fontSize: 12.5)),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: p.togglePlay,
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: AuIconView(p.playing ? AuIcon.pause : AuIcon.play, size: 26, color: Colors.white, semanticLabel: p.playing ? tr('Pause', 'Pause') : tr('Abspielen', 'Play')),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(value: progress, minHeight: 2, color: Colors.white, backgroundColor: Colors.white24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Vollbild-Player (schmales Fenster). Wischen nach unten / Zurück schliesst ihn.
class FullPlayer extends StatelessWidget {
  const FullPlayer({super.key});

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
        final base = t == null ? c.background : coverColorFor(t.title);
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(base, Colors.black, 0.2)!, c.background]),
            ),
            child: SafeArea(
              child: GestureDetector(
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AuIconButton(AuIcon.chevronDown, label: tr('Player schliessen', 'Close player'), color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
                          Expanded(
                            child: Column(
                              children: [
                                Text(tr('Wiedergabe aus', 'Playing from'), style: text.labelSmall?.copyWith(color: const Color(0xFFDADDE3))),
                                Text(p.sourceTitle ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                      const Spacer(),
                      if (t != null)
                        LayoutBuilder(builder: (context, box) {
                          final w = box.maxWidth.clamp(0.0, 420.0);
                          return PlayerSlot(size: Size.square(w), fallback: Cover(title: t.title, image: t.thumbnail, size: w, radius: 10));
                        }),
                      const Spacer(),
                      if (t != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title, style: text.headlineSmall?.copyWith(color: Colors.white)),
                              const SizedBox(height: 4),
                              Text(t.artist, style: const TextStyle(color: Color(0xFFDADDE3), fontSize: 16)),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      ProgressRow(player: p),
                      const SizedBox(height: 8),
                      TransportControls(player: p, big: true),
                      const SizedBox(height: 16),
                      if (!p.hasSound) const PreviewBadge(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
