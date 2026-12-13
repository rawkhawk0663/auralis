import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../app/update_signature.dart';
import '../../app/updater.dart';
import '../../app/version.dart';
import '../../core/app_scope.dart';
import '../../widgets/au_icons.dart';
import '../../widgets/visuals.dart';
import '../player/player_stage.dart';
import '../../core/playback/player_surface.dart';

/// Einstellungen. [onThemeChanged] / [onLanguageChanged] bauen die App neu auf.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.onThemeChanged, this.onBack});
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback? onBack;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _checking = false;
  double? _progress;

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _youtubeSignIn(PlayerSurface surface) async {
    var done = false;
    void onChange() {
      if (!surface.signingIn.value && !done && mounted) {
        done = true;
        Navigator.of(context, rootNavigator: true).maybePop();
      }
    }

    await surface.startSignIn();
    surface.signingIn.addListener(onChange);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final screen = MediaQuery.sizeOf(context);
        final size = Size((screen.width - 96).clamp(280.0, 900.0), (screen.height - 260).clamp(300.0, 660.0));
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Bei YouTube anmelden', 'Sign in to YouTube'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                SizedBox(
                  width: size.width,
                  child: Text(tr(
                      'Melde dich mit deinem Premium-Konto an. Zeigt Google „Dieser Browser ist möglicherweise nicht sicher“, erlaubt Google die Anmeldung hier nicht – dann bitte schliessen.',
                      'Sign in with your Premium account. If Google says “This browser may not be secure”, Google doesn’t allow signing in here – please close this window then.')),
                ),
                const SizedBox(height: 12),
                PlayerSlot(size: size, fallback: const ColoredBox(color: Colors.black)),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Schliessen', 'Close'))),
                ),
              ],
            ),
          ),
        );
      },
    );
    surface.signingIn.removeListener(onChange);
    final wasDone = done;
    done = true;
    await surface.endSignIn();
    if (wasDone && mounted) _snack(tr('Fertig. Premium gilt jetzt auch im Player, wenn die Anmeldung geklappt hat.', 'Done. Premium now applies in the player too if sign-in worked.'));
  }

  Future<void> _checkUpdates() async {
    setState(() => _checking = true);
    try {
      final u = await Updater.latest();
      if (!mounted) return;
      if (u == null || !Updater.isNewer(u)) {
        _snack(tr('Auralis ist auf dem neuesten Stand.', 'Auralis is up to date.'));
        return;
      }
      if (await Updater.canSelfInstall()) {
        setState(() => _progress = 0);
        await Updater.installWindows(u, onProgress: (x) => mounted ? setState(() => _progress = x) : null);
      } else {
        await Updater.openPage(u);
      }
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Update');
      if (mounted) _snack(tr('Update fehlgeschlagen: $e', 'Update failed: $e'));
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _showLog() async {
    final log = await ErrorLog.read();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Fehlerprotokoll', 'Error log')),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(child: SelectableText(log.isEmpty ? tr('Keine Fehler aufgezeichnet.', 'No errors recorded.') : log, style: const TextStyle(fontSize: 12, fontFamily: 'monospace'))),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ErrorLog.clear();
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(tr('Leeren', 'Clear')),
          ),
          TextButton(onPressed: () => Clipboard.setData(ClipboardData(text: log)), child: Text(tr('Kopieren', 'Copy'))),
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Schliessen', 'Close'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final c = context.au;
    final text = Theme.of(context).textTheme;
    final confirmed = s.premium.confirmedAt;
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 8), child: Text(t.toUpperCase(), style: text.labelSmall?.copyWith(color: c.muted)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        Row(
          children: [
            if (widget.onBack != null) AuIconButton(AuIcon.chevronLeft, label: tr('Zurück', 'Back'), onPressed: widget.onBack, color: Theme.of(context).colorScheme.onSurface),
            Text(tr('Einstellungen', 'Settings'), style: text.headlineMedium),
          ],
        ),
        head(tr('Konto', 'Account')),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const AuIconView(AuIcon.user),
                title: Text(s.demo ? tr('Beispieldaten (ohne Google)', 'Sample data (no Google)') : tr('Mit Google angemeldet', 'Signed in with Google')),
                subtitle: Text(tr('Nur Leserechte für deine YouTube-Bibliothek', 'Read-only access to your YouTube library')),
              ),
              if (!s.demo)
                ListTile(
                  leading: const AuIconView(AuIcon.logout),
                  title: Text(tr('Abmelden', 'Sign out')),
                  subtitle: Text(tr('Löscht den Zugang auf diesem Gerät und widerruft ihn bei Google.', 'Deletes access on this device and revokes it at Google.')),
                  onTap: () async {
                    await s.settings.setWasSignedIn(false);
                    await s.auth.signOut();
                  },
                ),
            ],
          ),
        ),
        head('YouTube Premium'),
        Card(
          child: ListTile(
            leading: AuIconView(AuIcon.shield, color: Theme.of(context).colorScheme.tertiary),
            title: Text(confirmed == null ? tr('Nicht bestätigt', 'Not confirmed') : tr('Bestätigt am ${_date(confirmed)}', 'Confirmed on ${_date(confirmed)}')),
            subtitle: Text(tr('Wird einmal im Jahr erneut abgefragt.', 'Asked again once a year.')),
            trailing: TextButton(onPressed: s.premium.revoke, child: Text(tr('Zurücksetzen', 'Reset'))),
          ),
        ),
        if (PlayerStageScope.maybeOf(context)?.surface case final surface?) ...[
          head(tr('Player', 'Player')),
          Card(
            child: Column(
              children: surface.canSignIn
                  ? [
                      ListTile(
                        leading: const AuIconView(AuIcon.user),
                        title: Text(tr('Im Player bei YouTube anmelden', 'Sign in to YouTube in the player')),
                        subtitle: Text(tr(
                            'Damit Premium (ohne Werbung) auch im Player von Auralis gilt. Google erlaubt das nicht immer.',
                            'So that Premium (no ads) also applies in the Auralis player. Google doesn’t always allow it.')),
                        onTap: () => _youtubeSignIn(surface),
                      ),
                      ListTile(
                        leading: const AuIconView(AuIcon.logout),
                        title: Text(tr('Im Player von YouTube abmelden', 'Sign out of YouTube in the player')),
                        subtitle: Text(tr('Löscht die Anmeldung im Player-Fenster.', 'Removes the sign-in from the player window.')),
                        onTap: () async {
                          await surface.signOutYouTube();
                          _snack(tr('Im Player abgemeldet.', 'Signed out in the player.'));
                        },
                      ),
                    ]
                  : [
                      ListTile(
                        leading: const AuIconView(AuIcon.shield),
                        title: Text(tr('Offizieller YouTube-Player', 'Official YouTube player')),
                        subtitle: Text(tr(
                            'Google erlaubt die YouTube-Anmeldung in Apps nicht. Darum kann YouTube Werbung zeigen, und der Ton läuft nur, solange Auralis offen ist.',
                            'Google doesn’t allow signing in to YouTube inside apps. YouTube may therefore show ads, and sound only plays while Auralis is open.')),
                      ),
                    ],
            ),
          ),
        ],
        head(tr('Darstellung', 'Appearance')),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.dark, label: Text(tr('Dunkel', 'Dark'))),
                    ButtonSegment(value: ThemeMode.light, label: Text(tr('Hell', 'Light'))),
                    ButtonSegment(value: ThemeMode.system, label: Text(tr('Wie System', 'System'))),
                  ],
                  selected: {s.settings.themeMode},
                  onSelectionChanged: (v) async {
                    await s.settings.setThemeMode(v.first);
                    widget.onThemeChanged(v.first);
                  },
                ),
                SegmentedButton<AppLanguage>(
                  segments: [for (final l in AppLanguage.values) ButtonSegment(value: l, label: Text(l.label))],
                  selected: {L10n.language.value},
                  onSelectionChanged: (v) async {
                    await s.settings.setLanguage(v.first);
                    L10n.set(v.first);
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        ),
        head(tr('Über Auralis', 'About Auralis')),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const AuralisMark(size: 26),
                title: Text('Auralis $auralisVersion'),
                subtitle: Text(tr('YouTube-Music-Client für Windows und Android', 'YouTube Music client for Windows and Android')),
              ),
              ListTile(
                leading: const AuIconView(AuIcon.update),
                title: Text(tr('Nach Updates suchen', 'Check for updates')),
                subtitle: _progress != null
                    ? LinearProgressIndicator(value: _progress)
                    : Text(updatePublicKey.isEmpty
                        ? tr('Diese Ausgabe öffnet für Updates die Download-Seite.', 'This build opens the download page for updates.')
                        : tr('Updates werden nur mit gültiger Unterschrift installiert.', 'Updates are only installed with a valid signature.')),
                trailing: _checking ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
                onTap: _checking ? null : _checkUpdates,
              ),
              ListTile(leading: const AuIconView(AuIcon.note), title: Text(tr('Fehlerprotokoll', 'Error log')), subtitle: Text(tr('Ohne Zugangsschlüssel, kann gefahrlos geteilt werden.', 'Without access keys, safe to share.')), onTap: _showLog),
              ListTile(
                leading: const AuIconView(AuIcon.shield),
                title: Text(tr('Sicherheit', 'Security')),
                subtitle: Text(tr(
                  'Anmeldung im Browser (PKCE), Zugang verschlüsselt gespeichert, Verbindungen nur zu Google mit geprüften Zertifikaten, kein eigener Server.',
                  'Browser sign-in (PKCE), access stored encrypted, connections only to Google with pinned certificates, no own server.',
                )),
              ),
              ListTile(
                leading: const AuIconView(AuIcon.external),
                title: Text(tr('Lizenzen', 'Licences')),
                onTap: () => showLicensePage(context: context, applicationName: 'Auralis', applicationVersion: auralisVersion),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _date(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year}';
  }
}
