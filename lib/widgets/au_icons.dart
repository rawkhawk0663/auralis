import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Eigene Symbole von Auralis: weiche, runde Linien (1,8 Punkte), abgerundete
/// Ecken, Kreise statt Spitzen. Alle auf einem 24er-Raster.
enum AuIcon {
  home('<path d="M4 11.2 12 4.5l8 6.7V19a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 19z"/><circle cx="12" cy="15" r="2.2"/>'),
  homeFilled('<path fill="currentColor" d="M4 11.2 12 4.5l8 6.7V19a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 19z"/><circle cx="12" cy="15" r="2.2" fill="#000" fill-opacity=".35" stroke="none"/>'),
  search('<circle cx="10.5" cy="10.5" r="6"/><path d="m15 15 4.5 4.5"/><path d="M8 10.5a2.5 2.5 0 0 1 2.5-2.5"/>'),
  library('<rect x="4" y="4" width="4" height="16" rx="2"/><rect x="10" y="4" width="4" height="16" rx="2"/><path d="m16.3 5.2 3.2 14.2"/>'),
  play('<path fill="currentColor" stroke-linejoin="round" d="M8 5.8c0-1 1.1-1.6 1.9-1.1l9 6.1c.8.5.8 1.6 0 2.2l-9 6.2c-.8.5-1.9-.1-1.9-1.1z"/>'),
  pause('<rect fill="currentColor" stroke="none" x="6.5" y="5" width="4" height="14" rx="1.6"/><rect fill="currentColor" stroke="none" x="13.5" y="5" width="4" height="14" rx="1.6"/>'),
  next('<path fill="currentColor" d="M5.5 6.6c0-.9 1-1.4 1.7-.9l7.3 5.4c.6.4.6 1.3 0 1.8l-7.3 5.4c-.7.5-1.7 0-1.7-.9z"/><path d="M18.5 6v12"/>'),
  previous('<path fill="currentColor" d="M18.5 6.6c0-.9-1-1.4-1.7-.9l-7.3 5.4c-.6.4-.6 1.3 0 1.8l7.3 5.4c.7.5 1.7 0 1.7-.9z"/><path d="M5.5 6v12"/>'),
  shuffle('<path d="M4 7.5h2.5c4.5 0 5.5 9 10 9H20"/><path d="M4 16.5h2.5c1.6 0 2.7-1.1 3.6-2.6M13.9 10.1c.9-1.5 2-2.6 3.6-2.6H20"/><circle cx="20" cy="7.5" r=".6" fill="currentColor"/><circle cx="20" cy="16.5" r=".6" fill="currentColor"/>'),
  repeat('<path d="M5 12V10a3.5 3.5 0 0 1 3.5-3.5h9"/><path d="m15.5 4 2.5 2.5L15.5 9"/><path d="M19 12v2a3.5 3.5 0 0 1-3.5 3.5h-9"/><path d="M8.5 20 6 17.5 8.5 15"/>'),
  heart('<path d="M12 19.5s-7.5-4.3-7.5-9.7A4 4 0 0 1 12 7.6a4 4 0 0 1 7.5 2.2c0 5.4-7.5 9.7-7.5 9.7z"/>'),
  heartFilled('<path fill="currentColor" d="M12 19.5s-7.5-4.3-7.5-9.7A4 4 0 0 1 12 7.6a4 4 0 0 1 7.5 2.2c0 5.4-7.5 9.7-7.5 9.7z"/>'),
  queue('<path d="M4 6.5h11M4 11.5h11M4 16.5h6"/><path fill="currentColor" d="M15 14.4c0-.6.6-.9 1.1-.6l3.6 2.2c.5.3.5 1 0 1.3l-3.6 2.2c-.5.3-1.1 0-1.1-.6z"/>'),
  nowPlaying('<rect x="3.5" y="4.5" width="17" height="15" rx="3"/><path d="M14.5 4.5v15"/><path d="M7 10v4M10 8.5v7"/>'),
  devices('<rect x="7" y="3.5" width="10" height="17" rx="2.5"/><circle cx="12" cy="14" r="2.8"/><circle cx="12" cy="7.5" r=".6" fill="currentColor"/>'),
  volume('<path d="M4.5 10v4a1 1 0 0 0 1 1h2.6l4.4 3.6V5.4L8.1 9H5.5a1 1 0 0 0-1 1z"/><path d="M16 9.3a4 4 0 0 1 0 5.4M18.6 6.8a7.5 7.5 0 0 1 0 10.4"/>'),
  volumeOff('<path d="M4.5 10v4a1 1 0 0 0 1 1h2.6l4.4 3.6V5.4L8.1 9H5.5a1 1 0 0 0-1 1z"/><path d="m16.5 9.5 5 5M21.5 9.5l-5 5"/>'),
  plus('<path d="M12 5.5v13M5.5 12h13"/>'),
  more('<circle cx="5.5" cy="12" r="1.5" fill="currentColor"/><circle cx="12" cy="12" r="1.5" fill="currentColor"/><circle cx="18.5" cy="12" r="1.5" fill="currentColor"/>'),
  close('<path d="m6.5 6.5 11 11M17.5 6.5l-11 11"/>'),
  chevronDown('<path d="m6.5 9.5 5.5 5.5 5.5-5.5"/>'),
  chevronLeft('<path d="m14.5 6-6 6 6 6"/>'),
  settings('<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2.2"/><circle cx="9" cy="17" r="2.2"/>'),
  user('<circle cx="12" cy="9" r="3.8"/><path d="M5 19.5c1.3-3.2 4-4.8 7-4.8s5.7 1.6 7 4.8"/>'),
  shield('<path d="M12 3.5 19 6v5.6c0 4.3-3 7.3-7 8.9-4-1.6-7-4.6-7-8.9V6z"/><path d="m9 12 2.2 2.2L15.3 10"/>'),
  update('<path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3"/><path d="M19.5 4.5v4h-4"/>'),
  external('<path d="M13.5 4.5h6v6M19.5 4.5l-8 8"/><path d="M17 14v3.5a2 2 0 0 1-2 2H6.5a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2H10"/>'),
  logout('<path d="M14 4.5H7a2 2 0 0 0-2 2v11a2 2 0 0 0 2 2h7"/><path d="M11 12h9.5M17 8.5l3.5 3.5-3.5 3.5"/>'),
  note('<path d="M9 18V6.5l10-2V16"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="16" r="2.5"/>'),
  playNext('<path d="M4 6.5h9M4 11.5h6M4 16.5h9"/><path fill="currentColor" d="M14.5 8.6c0-.6.6-.9 1.1-.6l4 2.4c.5.3.5 1 0 1.3l-4 2.4c-.5.3-1.1 0-1.1-.6z"/>'),
  link('<path d="M10.2 13.8a3.6 3.6 0 0 0 5.1 0l3.1-3.1a3.6 3.6 0 0 0-5.1-5.1l-1.2 1.2"/><path d="M13.8 10.2a3.6 3.6 0 0 0-5.1 0l-3.1 3.1a3.6 3.6 0 0 0 5.1 5.1l1.2-1.2"/>'),
  remove('<path d="M5.5 12h13"/>'),
  download('<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5v8M8.5 12.5l3.5 3.5 3.5-3.5"/>');

  const AuIcon(this.body);
  final String body;

  String get svg =>
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
      'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">$body</svg>';
}

/// Zeigt ein [AuIcon] in der Farbe des umgebenden [IconTheme].
class AuIconView extends StatelessWidget {
  const AuIconView(this.icon, {super.key, this.size, this.color, this.semanticLabel});
  final AuIcon icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final c = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SvgPicture.string(icon.svg, width: s, height: s, theme: SvgTheme(currentColor: c)),
    );
  }
}
