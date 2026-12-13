import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/l10n.dart';
import '../app/theme.dart';
import 'au_icons.dart';

/// Ein Eintrag im Kontextmenü.
class MenuAction {
  const MenuAction(this.icon, this.label, this.onSelected);
  final AuIcon icon;
  final String label;
  final VoidCallback onSelected;
}

/// Zeigt ein Kontextmenü an der Bildschirmstelle [globalPosition].
Future<void> showActionMenu(BuildContext context, Offset globalPosition, List<MenuAction> actions) async {
  if (actions.isEmpty) return;
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final at = overlay.globalToLocal(globalPosition);
  final c = context.au;
  final chosen = await showMenu<int>(
    context: context,
    position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
    color: c.cardHigh,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    items: [
      for (final (i, a) in actions.indexed)
        PopupMenuItem<int>(
          value: i,
          height: 44,
          child: Row(
            children: [
              AuIconView(a.icon, size: 20, color: c.muted),
              const SizedBox(width: 12),
              Flexible(child: Text(a.label, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
    ],
  );
  if (chosen != null && chosen < actions.length) actions[chosen].onSelected();
}

/// Kurze Rückmeldung unten im Fenster.
void showNote(BuildContext context, String message) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
}

/// Macht [builder] zu einer Fläche mit Kontextmenü: Rechtsklick, langes
/// Drücken (Touch) sowie Menütaste oder Umschalt+F10 auf der Tastatur.
/// [builder] bekommt mit, ob die Maus darüber ist (für den „…“-Knopf).
class ActionMenuArea extends StatefulWidget {
  const ActionMenuArea({super.key, required this.actions, required this.builder});
  final List<MenuAction> Function() actions;
  final Widget Function(BuildContext context, bool hovered) builder;

  @override
  State<ActionMenuArea> createState() => _ActionMenuAreaState();
}

class _ActionMenuAreaState extends State<ActionMenuArea> {
  bool _hover = false;

  void _open(Offset global) => showActionMenu(context, global, widget.actions());

  void _openAtCenter() {
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) _open(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.contextMenu): _openAtCenter,
        const SingleActivator(LogicalKeyboardKey.f10, shift: true): _openAtCenter,
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onSecondaryTapUp: (d) => _open(d.globalPosition),
          onLongPressStart: (d) => _open(d.globalPosition),
          child: widget.builder(context, _hover),
        ),
      ),
    );
  }
}

/// „…“-Knopf, der das Kontextmenü öffnet. Unsichtbar, solange [visible] falsch
/// ist und er keinen Tastatur-Fokus hat (bleibt aber mit Tab erreichbar).
class MoreButton extends StatefulWidget {
  const MoreButton({super.key, required this.actions, this.visible = true, this.label});
  final List<MenuAction> Function() actions;
  final bool visible;
  final String? label;

  @override
  State<MoreButton> createState() => _MoreButtonState();
}

class _MoreButtonState extends State<MoreButton> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label ?? tr('Weitere Optionen', 'More options');
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _focus = f),
      child: Opacity(
        opacity: widget.visible || _focus ? 1 : 0,
        child: Builder(
          builder: (context) => Tooltip(
            message: label,
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: AuIconView(AuIcon.more, size: 20, color: context.au.muted, semanticLabel: label),
              onPressed: () {
                final box = context.findRenderObject()! as RenderBox;
                showActionMenu(context, box.localToGlobal(box.size.bottomCenter(Offset.zero)), widget.actions());
              },
            ),
          ),
        ),
      ),
    );
  }
}
