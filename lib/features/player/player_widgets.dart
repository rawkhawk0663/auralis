import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/player.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';

/// Zufall, Zurück, Abspielen, Weiter, Wiederholen.
class TransportControls extends StatelessWidget {
  const TransportControls({super.key, required this.player, this.big = false});
  final PlayerController player;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final has = player.current != null;
    final repeatLabel = switch (player.repeat) {
      LoopMode.off => tr('Wiederholen: aus', 'Repeat: off'),
      LoopMode.all => tr('Wiederholen: alle', 'Repeat: all'),
      LoopMode.one => tr('Wiederholen: diesen Titel', 'Repeat: this song'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AuIconButton(AuIcon.shuffle, label: tr('Zufallswiedergabe', 'Shuffle'), active: player.shuffle, onPressed: player.toggleShuffle, size: big ? 26 : 20),
        SizedBox(width: big ? 12 : 4),
        AuIconButton(AuIcon.previous, label: tr('Vorheriger Titel', 'Previous'), color: ink, onPressed: has ? player.previous : null, size: big ? 32 : 22),
        SizedBox(width: big ? 16 : 8),
        big
            ? GlowPlayButton(playing: player.playing, onPressed: has ? player.togglePlay : null, size: 68)
            : _SmallPlay(player: player),
        SizedBox(width: big ? 16 : 8),
        AuIconButton(AuIcon.next, label: tr('Nächster Titel', 'Next'), color: ink, onPressed: has ? player.next : null, size: big ? 32 : 22),
        SizedBox(width: big ? 12 : 4),
        Stack(
          alignment: Alignment.center,
          children: [
            AuIconButton(AuIcon.repeat, label: repeatLabel, active: player.repeat != LoopMode.off, onPressed: player.cycleRepeat, size: big ? 26 : 20),
            if (player.repeat == LoopMode.one)
              Positioned(
                top: 8,
                right: 8,
                child: Text('1', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
              ),
          ],
        ),
      ],
    );
  }
}

class _SmallPlay extends StatelessWidget {
  const _SmallPlay({required this.player});
  final PlayerController player;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: player.playing ? tr('Pause (Leertaste)', 'Pause (Space)') : tr('Abspielen (Leertaste)', 'Play (Space)'),
      child: IconButton.filled(
        onPressed: player.current == null ? null : player.togglePlay,
        style: IconButton.styleFrom(backgroundColor: scheme.onSurface, foregroundColor: scheme.surface, minimumSize: const Size(40, 40)),
        icon: AuIconView(player.playing ? AuIcon.pause : AuIcon.play, size: 20, color: scheme.surface, semanticLabel: player.playing ? tr('Pause', 'Pause') : tr('Abspielen', 'Play')),
      ),
    );
  }
}

/// Fortschritt mit Zeiten links und rechts.
class ProgressRow extends StatelessWidget {
  const ProgressRow({super.key, required this.player});
  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    final d = player.current?.duration;
    final max = (d?.inSeconds ?? 0).toDouble();
    final pos = player.position.inSeconds.toDouble().clamp(0.0, max == 0 ? 0.0 : max);
    final style = TextStyle(color: c.muted, fontSize: 12, fontFeatures: const [FontFeature.tabularFigures()]);
    return Row(
      children: [
        SizedBox(width: 42, child: Text(formatDuration(player.position), textAlign: TextAlign.right, style: style)),
        Expanded(
          child: Slider(
            value: pos,
            max: max == 0 ? 1 : max,
            semanticFormatterCallback: (v) => formatDuration(Duration(seconds: v.round())),
            onChanged: max == 0 ? null : (v) => player.seek(Duration(seconds: v.round())),
          ),
        ),
        SizedBox(width: 42, child: Text(formatDuration(d), style: style)),
      ],
    );
  }
}

/// Hinweis bis Paket 2: Die Bedienung ist da, der Ton kommt noch.
class PreviewBadge extends StatelessWidget {
  const PreviewBadge({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Tooltip(
      message: tr(
        'Paket 1: Bedienung fertig. Den Ton liefert ab Paket 2 der offizielle YouTube-Player.',
        'Package 1: controls are done. Sound comes with the official YouTube player in package 2.',
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: c.line)),
        child: Text(tr('Vorschau ohne Ton', 'Preview, no sound'), style: TextStyle(fontSize: 11, color: c.muted)),
      ),
    );
  }
}
