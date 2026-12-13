import 'package:material_ui/material_ui.dart';

import 'window_buttons.dart';

/// Farben von Auralis, im Stil der App-Familie: dunkle Karten mit leuchtenden
/// Verläufen, dazu ein gleichwertiger heller Modus. Die Verläufe haben eine
/// feste Bedeutung:
/// - Glut (Bernstein → Koralle): Abspielen, Hauptknöpfe, laufender Titel, App-Symbol
/// - Türkis-Blau: Hinweise, Verbindung
/// - Mint-Blau: erledigt, verbunden, Premium bestätigt
@immutable
class AuralisColors extends ThemeExtension<AuralisColors> {
  const AuralisColors({
    required this.background,
    required this.card,
    required this.cardHigh,
    required this.line,
    required this.muted,
    required this.glow,
    required this.sky,
    required this.mint,
    required this.onGlow,
    required this.track,
  });

  final Color background;
  final Color card;
  final Color cardHigh;
  final Color line;
  final Color muted;
  final List<Color> glow;
  final List<Color> sky;
  final List<Color> mint;

  /// Schrift und Zeichen auf dem Glut-Verlauf.
  final Color onGlow;

  /// Hintergrund von Fortschrittsbalken.
  final Color track;

  static const dark = AuralisColors(
    background: Color(0xFF0D0E11),
    card: Color(0xFF18191D),
    cardHigh: Color(0xFF202126),
    line: Color(0xFF2A2C32),
    muted: Color(0xFF9399A3),
    glow: [Color(0xFFFFC145), Color(0xFFFF6A3D)],
    sky: [Color(0xFF5FE3E0), Color(0xFF5B8CFF)],
    mint: [Color(0xFF6EF0B5), Color(0xFF4C7CF0)],
    onGlow: Color(0xFF1A0E06),
    track: Color(0xFF2A2C32),
  );

  static const light = AuralisColors(
    background: Color(0xFFF1F2F6),
    card: Color(0xFFFFFFFF),
    cardHigh: Color(0xFFF6F7FA),
    line: Color(0xFFE2E4EA),
    muted: Color(0xFF5F6470),
    glow: [Color(0xFFF59E0B), Color(0xFFE5482A)],
    sky: [Color(0xFF34D6E0), Color(0xFF3F6FF0)],
    mint: [Color(0xFF29D398), Color(0xFF3F6FF0)],
    onGlow: Color(0xFF1A0E06),
    track: Color(0xFFE2E4EA),
  );

  LinearGradient gradient(List<Color> c, {Alignment begin = Alignment.topLeft, Alignment end = Alignment.bottomRight}) =>
      LinearGradient(colors: c, begin: begin, end: end);

  @override
  AuralisColors copyWith() => this;

  @override
  AuralisColors lerp(ThemeExtension<AuralisColors>? other, double t) {
    if (other is! AuralisColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> l(List<Color> a, List<Color> b) => [c(a[0], b[0]), c(a[1], b[1])];
    return AuralisColors(
      background: c(background, other.background),
      card: c(card, other.card),
      cardHigh: c(cardHigh, other.cardHigh),
      line: c(line, other.line),
      muted: c(muted, other.muted),
      glow: l(glow, other.glow),
      sky: l(sky, other.sky),
      mint: l(mint, other.mint),
      onGlow: c(onGlow, other.onGlow),
      track: c(track, other.track),
    );
  }
}

extension AuralisThemeX on BuildContext {
  AuralisColors get au => Theme.of(this).extension<AuralisColors>()!;
}

const fontBody = 'Plex';
const fontDisplay = 'Sora';

ThemeData buildAuralisTheme(Brightness b) {
  final c = b == Brightness.dark ? AuralisColors.dark : AuralisColors.light;
  final dark = b == Brightness.dark;
  final ink = dark ? const Color(0xFFF3F4F6) : const Color(0xFF16171C);
  final scheme = ColorScheme(
    brightness: b,
    primary: dark ? const Color(0xFFFFB347) : const Color(0xFFB4470F),
    onPrimary: dark ? const Color(0xFF1A0E06) : Colors.white,
    primaryContainer: dark ? const Color(0xFF3A2413) : const Color(0xFFFFE6D2),
    onPrimaryContainer: dark ? const Color(0xFFFFDCC2) : const Color(0xFF3A1600),
    secondary: dark ? const Color(0xFF5FE3E0) : const Color(0xFF1B8FA0),
    onSecondary: dark ? const Color(0xFF00201F) : Colors.white,
    tertiary: dark ? const Color(0xFF6EF0B5) : const Color(0xFF0E9A6A),
    onTertiary: Colors.black,
    error: dark ? const Color(0xFFFF6E7A) : const Color(0xFFC62839),
    onError: dark ? Colors.black : Colors.white,
    surface: c.card,
    onSurface: ink,
    onSurfaceVariant: c.muted,
    surfaceContainerLowest: c.background,
    surfaceContainerLow: c.card,
    surfaceContainer: c.card,
    surfaceContainerHigh: c.cardHigh,
    surfaceContainerHighest: c.cardHigh,
    outline: c.line,
    outlineVariant: c.line,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: fontBody, brightness: b);
  final text = base.textTheme.copyWith(
    displaySmall: base.textTheme.displaySmall?.copyWith(fontFamily: fontDisplay, fontWeight: FontWeight.w700, letterSpacing: -0.5),
    headlineMedium: base.textTheme.headlineMedium?.copyWith(fontFamily: fontDisplay, fontWeight: FontWeight.w700),
    headlineSmall: base.textTheme.headlineSmall?.copyWith(fontFamily: fontDisplay, fontWeight: FontWeight.w700),
    titleLarge: base.textTheme.titleLarge?.copyWith(fontFamily: fontDisplay, fontWeight: FontWeight.w600),
    titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelSmall: base.textTheme.labelSmall?.copyWith(letterSpacing: 1.0, fontWeight: FontWeight.w500),
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.background,
    textTheme: text,
    extensions: [c],
    // Hinweise nur beim Darüberfahren mit der Maus, damit langes Drücken frei bleibt.
    tooltipTheme: const TooltipThemeData(triggerMode: TooltipTriggerMode.manual),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(color: ink, fontSize: 22),
      actionsPadding: hasWindowButtons ? const EdgeInsets.only(right: windowButtonsWidth) : null,
      foregroundColor: ink,
    ),
    cardTheme: CardThemeData(
      color: c.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: c.line)),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.background,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? scheme.onPrimaryContainer : c.muted),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.cardHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: c.line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: ink,
      inactiveTrackColor: c.track,
      thumbColor: ink,
      overlayColor: scheme.primary.withValues(alpha: 0.12),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
