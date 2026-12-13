import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../core/security/sanitize.dart';
import '../../core/youtube/youtube_api.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../library/track_list.dart';
import '../shell/shell_state.dart';

/// Suche: Ergebnisse zum Suchbegriff, sonst Stilrichtungen zum Antippen.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.shell, this.showField = false});
  final ShellState shell;

  /// Im schmalen Fenster steht das Suchfeld auf der Seite (im breiten Fenster oben in der Leiste).
  final bool showField;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  Timer? _debounce;
  String _forQuery = '';
  Future<List<Track>>? _results;
  late final _field = TextEditingController(text: widget.shell.query);

  static List<(String, String, Color)> get genres => [
    ('Pop', 'Pop', const Color(0xFFB83A6B)),
    ('Hip-Hop', 'Hip-Hop', const Color(0xFF8A3B2E)),
    ('Rock', 'Rock', const Color(0xFF5A3E8C)),
    ('Indie', 'Indie', const Color(0xFF0E7C66)),
    (tr('Elektronisch', 'Electronic'), 'electronic', const Color(0xFF2B5FA8)),
    ('Jazz', 'Jazz', const Color(0xFF8C6A1E)),
    (tr('Klassik', 'Classical'), 'classical', const Color(0xFF4A5568)),
    (tr('Zum Entspannen', 'Chill'), 'chill', const Color(0xFF3E5A3C)),
  ];

  @override
  void initState() {
    super.initState();
    widget.shell.addListener(_onShell);
    _onShell();
  }

  @override
  void dispose() {
    widget.shell.removeListener(_onShell);
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _onShell() {
    final q = Sanitize.searchQuery(widget.shell.query);
    if (q == _forQuery) return;
    _debounce?.cancel();
    // Erst suchen, wenn 400 ms nicht mehr getippt wurde (schont das Kontingent der API).
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() {
        _forQuery = q;
        _results = q.isEmpty ? null : _search(q);
      });
    });
  }

  Future<List<Track>> _search(String q) async {
    try {
      return await AppScope.of(context).source.search(q);
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Suche');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final pad = EdgeInsets.symmetric(horizontal: wide ? 24 : 16);
    return CustomScrollView(
      slivers: [
        if (widget.showField)
          SliverToBoxAdapter(
            child: Padding(
              padding: pad.copyWith(top: 20, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Suche', 'Search'), style: text.headlineMedium),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _field,
                    onChanged: widget.shell.setQuery,
                    maxLength: 100,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: tr('Was möchtest du hören?', 'What do you want to listen to?'),
                      prefixIcon: const Padding(padding: EdgeInsets.all(12), child: AuIconView(AuIcon.search, size: 22)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_results != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: pad.copyWith(top: 16, bottom: 8),
              child: Text(tr('Songs zu „$_forQuery“', 'Songs for “$_forQuery”'), style: text.headlineSmall),
            ),
          ),
        if (_results != null)
          FutureBuilder<List<Track>>(
            future: _results,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())));
              }
              if (snap.hasError) {
                return SliverToBoxAdapter(
                  child: EmptyState(icon: AuIcon.search, title: tr('Suche fehlgeschlagen', 'Search failed'), text: tr('Prüfe die Internetverbindung und versuche es nochmals.', 'Check your internet connection and try again.')),
                );
              }
              final tracks = snap.data ?? const <Track>[];
              if (tracks.isEmpty) {
                return SliverToBoxAdapter(
                  child: EmptyState(icon: AuIcon.search, title: tr('Keine Treffer', 'No results'), text: tr('Prüfe die Schreibweise oder versuche einen anderen Begriff.', 'Check the spelling or try another term.')),
                );
              }
              return SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 16 : 8),
                sliver: ListenableBuilder(
                  listenable: AppScope.of(context).player,
                  builder: (context, _) => TrackList(tracks: tracks, source: tr('Suche', 'Search'), showHeader: false),
                ),
              );
            },
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: pad.copyWith(top: 24, bottom: 12),
            child: Text(tr('Alle durchsuchen', 'Browse all'), style: text.headlineSmall),
          ),
        ),
        SliverPadding(
          padding: pad.copyWith(bottom: 32),
          sliver: SliverGrid.extent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.7,
            children: [
              for (final (label, query, color) in genres)
                Material(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      _field.text = query;
                      widget.shell.setQuery(query);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(label, style: const TextStyle(fontFamily: fontDisplay, fontWeight: FontWeight.w700, fontSize: 19, color: Colors.white)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
