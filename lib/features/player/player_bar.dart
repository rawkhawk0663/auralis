import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../shell/shell_state.dart';
import 'player_widgets.dart';

/// Player-Leiste unten (Computer): Titel links, Bedienung Mitte, Lautstärke rechts.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.shell});
  final ShellState shell;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final c = context.au;
    return ListenableBuilder(
      listenable: Listenable.merge([s.player, shell]),
      builder: (context, _) {
        final p = s.player;
        final t = p.current;
        return SizedBox(
          height: 100,
          child: Row(
            children: [
              Expanded(
                child: t == null
                    ? const SizedBox.shrink()
                    : Row(
                        children: [
                          const SizedBox(width: 8),
                          Cover(title: t.title, image: t.thumbnail, size: 56, radius: 6),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 13)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (!p.hasSound) const PreviewBadge(),
                        ],
                      ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640, minWidth: 320),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [TransportControls(player: p), ProgressRow(player: p)],
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AuIconButton(
                      AuIcon.nowPlaying,
                      label: tr('Läuft-gerade-Ansicht', 'Now playing view'),
                      active: shell.nowPlayingOpen,
                      onPressed: shell.toggleNowPlaying,
                      size: 20,
                    ),
                    AuIconButton(
                      p.volume == 0 ? AuIcon.volumeOff : AuIcon.volume,
                      label: p.volume == 0 ? tr('Ton an', 'Unmute') : tr('Stumm', 'Mute'),
                      onPressed: () => p.setVolume(p.volume == 0 ? 0.7 : 0),
                      size: 20,
                    ),
                    SizedBox(
                      width: 120,
                      child: Slider(
                        value: p.volume,
                        label: tr('Lautstärke', 'Volume'),
                        semanticFormatterCallback: (v) => '${(v * 100).round()} %',
                        onChanged: p.setVolume,
                        onChangeEnd: s.settings.setVolume,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
