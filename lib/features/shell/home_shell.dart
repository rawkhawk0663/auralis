import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../app/window_buttons.dart';
import '../../core/app_scope.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../home/home_page.dart';
import '../library/library_list.dart';
import '../library/playlist_page.dart';
import '../player/mobile_player.dart';
import '../player/now_playing_panel.dart';
import '../player/player_bar.dart';
import '../search/search_page.dart';
import '../settings/settings_page.dart';
import 'shell_state.dart';

/// Ab dieser Breite: Aufbau für den Computer (Bibliothek links, Player unten).
const desktopBreakpoint = 900.0;

/// Ab dieser Breite zusätzlich die Spalte „Läuft gerade“ rechts.
const nowPlayingBreakpoint = 1240.0;

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.onThemeChanged});
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final shell = ShellState();
  late final LibraryState library;
  final _searchFocus = FocusNode(debugLabel: 'Suche');
  final _searchField = TextEditingController();
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    library = LibraryState(AppScope.of(context).source)..load();
  }

  @override
  void dispose() {
    shell.dispose();
    library.dispose();
    _searchFocus.dispose();
    _searchField.dispose();
    super.dispose();
  }

  bool get _typing {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null && (ctx.widget is EditableText || ctx.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  /// Tastatur: Leertaste = Abspielen/Pause, Strg+K = Suche, Strg+→/← = Titel, Escape = zurück.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final p = AppScope.of(context).player;
    final ctrl = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      if (_typing) {
        FocusManager.instance.primaryFocus?.unfocus();
        return KeyEventResult.handled;
      }
      return shell.back() ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (ctrl && k == LogicalKeyboardKey.keyK) {
      _searchFocus.requestFocus();
      shell.setQuery(_searchField.text);
      return KeyEventResult.handled;
    }
    if (_typing) return KeyEventResult.ignored;
    if (k == LogicalKeyboardKey.space) {
      p.togglePlay();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.arrowRight) {
      p.next();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.arrowLeft) {
      p.previous();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _content({required bool desktop}) {
    final open = shell.openPlaylist;
    if (open != null) return PlaylistPage(key: ValueKey(open.id), playlist: open, onBack: desktop ? null : shell.back);
    return switch (shell.section) {
      Section.home => HomePage(library: library, shell: shell, leading: desktop ? null : _profileButton()),
      Section.search => SearchPage(shell: shell, showField: !desktop),
      Section.library => _MobileLibrary(library: library, shell: shell),
      Section.settings => SettingsPage(onThemeChanged: widget.onThemeChanged, onBack: shell.back),
    };
  }

  Widget _profileButton() => Tooltip(
    message: tr('Einstellungen', 'Settings'),
    child: Semantics(
      button: true,
      label: tr('Einstellungen', 'Settings'),
      child: InkResponse(
        onTap: () => shell.go(Section.settings),
        radius: 24,
        child: CircleAvatar(radius: 18, backgroundColor: Theme.of(context).colorScheme.primaryContainer, child: const AuIconView(AuIcon.user, size: 20)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: shell,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) => box.maxWidth >= desktopBreakpoint ? _desktop(box.maxWidth) : _mobile(),
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Container(
    decoration: BoxDecoration(color: context.au.card, borderRadius: BorderRadius.circular(10)),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _desktop(double width) {
    final c = context.au;
    final showNow = shell.nowPlayingOpen && width >= nowPlayingBreakpoint;
    return Scaffold(
      backgroundColor: const Color(0xFF000000).withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 1 : 0),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        child: Column(
          children: [
            // Kopfzeile: Logo (Fenster verschieben), Start + Suche Mitte, Einstellungen rechts.
            SizedBox(
              height: 64,
              child: Row(
                children: [
                  SizedBox(width: 240, child: WindowDragArea(child: const Padding(padding: EdgeInsets.only(left: 12), child: Align(alignment: Alignment.centerLeft, child: AuralisWordmark())))),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Tooltip(
                          message: tr('Startseite', 'Home'),
                          child: IconButton.filled(
                            onPressed: () => shell.go(Section.home),
                            style: IconButton.styleFrom(backgroundColor: c.cardHigh, minimumSize: const Size(48, 48)),
                            icon: AuIconView(shell.section == Section.home && shell.openPlaylist == null ? AuIcon.homeFilled : AuIcon.home, semanticLabel: tr('Startseite', 'Home')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: TextField(
                              controller: _searchField,
                              focusNode: _searchFocus,
                              maxLength: 100,
                              onChanged: shell.setQuery,
                              onTap: () => shell.setQuery(_searchField.text),
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                counterText: '',
                                isDense: true,
                                hintText: tr('Was möchtest du hören?', 'What do you want to listen to?'),
                                prefixIcon: const Padding(padding: EdgeInsets.all(12), child: AuIconView(AuIcon.search, size: 20)),
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.only(right: 12),
                                  child: Center(widthFactor: 1, child: Text(tr('Strg K', 'Ctrl K'), style: TextStyle(fontSize: 12, color: c.muted))),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [_profileButton(), SizedBox(width: hasWindowButtons ? windowButtonsWidth + 8 : 12)],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 300,
                    child: _panel(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                            child: Row(
                              children: [
                                const AuIconView(AuIcon.library, size: 22),
                                const SizedBox(width: 10),
                                Expanded(child: Text(tr('Deine Bibliothek', 'Your library'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                                AuIconButton(AuIcon.update, label: tr('Neu laden', 'Reload'), onPressed: library.load, size: 18),
                              ],
                            ),
                          ),
                          Expanded(child: LibraryList(library: library, shell: shell, dense: true)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _panel(_content(desktop: true))),
                  if (showNow) ...[const SizedBox(width: 8), SizedBox(width: 320, child: _panel(NowPlayingPanel(shell: shell)))],
                ],
              ),
            ),
            PlayerBar(shell: shell),
          ],
        ),
      ),
    );
  }

  Widget _mobile() {
    final idx = switch (shell.section) {
      Section.home || Section.settings => 0,
      Section.search => 1,
      Section.library => 2,
    };
    final atRoot = shell.openPlaylist == null && shell.section == Section.home;
    return PopScope(
      canPop: atRoot,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.back();
      },
      child: Scaffold(
        body: SafeArea(bottom: false, child: _content(desktop: false)),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            NavigationBar(
              selectedIndex: idx,
              onDestinationSelected: (i) => shell.go([Section.home, Section.search, Section.library][i]),
              destinations: [
                NavigationDestination(icon: const AuIconView(AuIcon.home), selectedIcon: const AuIconView(AuIcon.homeFilled), label: tr('Start', 'Home')),
                NavigationDestination(icon: const AuIconView(AuIcon.search), label: tr('Suche', 'Search')),
                NavigationDestination(icon: const AuIconView(AuIcon.library), label: tr('Bibliothek', 'Library')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileLibrary extends StatelessWidget {
  const _MobileLibrary({required this.library, required this.shell});
  final LibraryState library;
  final ShellState shell;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 12),
        child: Row(
          children: [
            Expanded(child: Text(tr('Bibliothek', 'Library'), style: Theme.of(context).textTheme.headlineMedium)),
            AuIconButton(AuIcon.update, label: tr('Neu laden', 'Reload'), onPressed: library.load),
          ],
        ),
      ),
      Expanded(child: LibraryList(library: library, shell: shell)),
    ],
  );
}
