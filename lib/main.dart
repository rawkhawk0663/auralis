import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/error_log.dart';
import 'app/l10n.dart';
import 'app/theme.dart';
import 'app/updater.dart';
import 'app/window_buttons.dart';
import 'core/app_scope.dart';
import 'core/auth/google_auth.dart';
import 'core/device_settings.dart';
import 'core/music_source.dart';
import 'core/net/secure_http.dart';
import 'core/playback/media_controls.dart';
import 'core/player.dart';
import 'core/premium.dart';
import 'core/security/secret_store.dart';
import 'core/store/json_file.dart';
import 'core/youtube/youtube_api.dart';
import 'features/onboarding/premium_screen.dart';
import 'features/onboarding/sign_in_screen.dart';
import 'features/player/player_stage.dart';
import 'features/shell/home_shell.dart';

/// Mit erfundenen Daten starten (`--dart-define=AURALIS_DEMO=true`), z. B. für
/// Bildschirmfotos. Dann wird keine Verbindung zu Google aufgebaut.
const demoMode = bool.fromEnvironment('AURALIS_DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  ErrorLog.install(dir.path);
  final settings = DeviceSettings(JsonFile(p.join(dir.path, 'einstellungen.json')));
  await settings.load();
  L10n.language.value = settings.language ?? AppLanguage.system;
  await prepareWindow();
  unawaited(Updater.cleanUp());

  final http = await GoogleHttp.create(rootBundle);
  final auth = GoogleAuth.forPlatform(http: http, secrets: OsSecretStore());
  if (!demoMode) {
    try {
      await auth.restore();
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Anmeldung wiederherstellen');
    }
  }
  final services = AppServices(
    settings: settings,
    auth: auth,
    premium: PremiumGate(settings),
    source: demoMode ? DemoSource() : YouTubeSource(YouTubeApi(http: http, auth: auth)),
    player: PlayerController(volume: settings.volume),
    demo: demoMode,
  );
  // Medientasten und Windows-Mediensteuerung.
  if (Platform.isWindows) MediaControls(services.player).start();
  runApp(AuralisApp(services: services));
}

class AuralisApp extends StatefulWidget {
  const AuralisApp({super.key, required this.services});
  final AppServices services;

  @override
  State<AuralisApp> createState() => _AuralisAppState();
}

class _AuralisAppState extends State<AuralisApp> {
  late ThemeMode _theme = widget.services.settings.themeMode;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: widget.services,
      child: ValueListenableBuilder<AppLanguage>(
        valueListenable: L10n.language,
        builder: (context, lang, _) => MaterialApp(
          title: 'Auralis',
          debugShowCheckedModeBanner: false,
          locale: lang.locale,
          supportedLocales: const [Locale('de', 'CH'), Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildAuralisTheme(Brightness.light),
          darkTheme: buildAuralisTheme(Brightness.dark),
          themeMode: _theme,
          builder: (context, child) => WindowButtonsOverlay(child: PlayerStage(child: child ?? const SizedBox.shrink())),
          home: _Gate(onThemeChanged: (m) => setState(() => _theme = m)),
        ),
      ),
    );
  }
}

/// Reihenfolge: zuerst Premium bestätigen, dann anmelden, dann die App.
class _Gate extends StatelessWidget {
  const _Gate({required this.onThemeChanged});
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.premium, s.auth]),
      builder: (context, _) {
        if (!s.premium.isUnlocked()) return const PremiumScreen();
        if (!s.demo && s.auth.status != AuthStatus.signedIn) return const SignInScreen();
        return HomeShell(onThemeChanged: onThemeChanged);
      },
    );
  }
}
