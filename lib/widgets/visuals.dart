import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'au_icons.dart';

/// Zeichen von Auralis: Kreis im Glut-Verlauf mit fünf Klangstäben.
class AuralisMark extends StatelessWidget {
  const AuralisMark({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return CustomPaint(size: Size.square(size), painter: _MarkPainter(c.glow, c.onGlow));
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.glow, this.ink);
  final List<Color> glow;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final rect = Offset.zero & size;
    canvas.drawCircle(rect.center, r, Paint()..shader = LinearGradient(colors: glow, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(rect));
    final p = Paint()
      ..color = ink
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round;
    const heights = [0.16, 0.34, 0.46, 0.30, 0.12];
    for (var i = 0; i < heights.length; i++) {
      final x = size.width * (0.28 + i * 0.11);
      final h = size.height * heights[i] / 2;
      canvas.drawLine(Offset(x, rect.center.dy - h), Offset(x, rect.center.dy + h), p);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.glow != glow || old.ink != ink;
}

/// Schriftzug mit Zeichen (oben links).
class AuralisWordmark extends StatelessWidget {
  const AuralisWordmark({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const AuralisMark(size: 28),
      const SizedBox(width: 10),
      Text('Auralis', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, fontSize: 20)),
    ],
  );
}

/// Ruhige Farben für Platzhalter-Cover (ohne Bild).
const _coverColors = [
  Color(0xFF7A2E55),
  Color(0xFF8A3B2E),
  Color(0xFF5A3E8C),
  Color(0xFF0E7C66),
  Color(0xFF2B5FA8),
  Color(0xFF8C6A1E),
  Color(0xFF3E5A3C),
  Color(0xFF4C3FD1),
];

Color coverColorFor(String key) => _coverColors[key.hashCode.abs() % _coverColors.length];

String initialsOf(String title) {
  final words = title.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '♪';
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// Cover eines Titels oder einer Playlist: Vorschaubild oder farbige Fläche mit Kürzel.
class Cover extends StatelessWidget {
  const Cover({super.key, required this.title, this.image, this.size = 48, this.round = false, this.radius = 6});
  final String title;
  final Uri? image;
  final double size;
  final bool round;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: coverColorFor(title),
      alignment: Alignment.center,
      child: Text(
        initialsOf(title),
        style: TextStyle(fontFamily: fontDisplay, fontWeight: FontWeight.w700, fontSize: size * 0.34, color: Colors.white),
      ),
    );
    final img = image;
    final child = img == null
        ? placeholder
        : Image.network(img.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder);
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(borderRadius: BorderRadius.circular(round ? size / 2 : radius), child: child),
    );
  }
}

/// Grosser runder Abspielknopf im Glut-Verlauf.
class GlowPlayButton extends StatelessWidget {
  const GlowPlayButton({super.key, required this.playing, required this.onPressed, this.size = 56});
  final bool playing;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.au;
    return Semantics(
      button: true,
      label: playing ? 'Pause' : 'Abspielen',
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: c.gradient(c.glow)),
          child: InkWell(
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Center(child: AuIconView(playing ? AuIcon.pause : AuIcon.play, size: size * 0.42, color: c.onGlow)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Runder Symbol-Knopf mit Beschriftung für Screenreader und Maus-Hinweis.
class AuIconButton extends StatelessWidget {
  const AuIconButton(this.icon, {super.key, required this.label, required this.onPressed, this.color, this.size = 22, this.active = false});
  final AuIcon icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;

  /// Eingeschaltet (z. B. Zufall): in Akzentfarbe mit Punkt darunter.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = active ? scheme.primary : (color ?? context.au.muted);
    return Tooltip(
      message: label,
      child: IconButton(
        onPressed: onPressed,
        isSelected: active,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AuIconView(icon, size: size, color: c, semanticLabel: label),
            if (active) Container(width: 4, height: 4, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          ],
        ),
      ),
    );
  }
}

String formatDuration(Duration? d) {
  if (d == null) return '–:––';
  final m = d.inMinutes, s = d.inSeconds % 60;
  return d.inHours > 0 ? '${d.inHours}:${(m % 60).toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}' : '$m:${s.toString().padLeft(2, '0')}';
}

/// Leerer Zustand mit Symbol, Titel und Erklärung.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final AuIcon icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AuIconView(icon, size: 40, color: context.au.muted),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(text, style: TextStyle(color: context.au.muted, height: 1.5), textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    ),
  );
}
