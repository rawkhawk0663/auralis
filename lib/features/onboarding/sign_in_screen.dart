import 'package:material_ui/material_ui.dart';

import '../../app/error_log.dart';
import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../app/window_buttons.dart';
import '../../core/app_scope.dart';
import '../../core/auth/google_auth.dart';
import '../../widgets/au_icons.dart';
import 'onboarding_frame.dart';

/// Zweiter Schritt: bei Google anmelden.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  String? _error;

  Future<void> _signIn() async {
    final s = AppScope.of(context);
    setState(() => _error = null);
    try {
      await s.auth.signIn();
      await s.settings.setWasSignedIn(true);
      await bringWindowToFront();
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Anmeldung');
      if (mounted) setState(() => _error = e is AuthException ? e.message : tr('Anmeldung fehlgeschlagen.', 'Sign-in failed.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final c = context.au;
    return ListenableBuilder(
      listenable: s.auth,
      builder: (context, _) {
        final working = s.auth.status == AuthStatus.working;
        return OnboardingFrame(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(gradient: c.gradient(c.sky), borderRadius: BorderRadius.circular(16)),
              child: const AuIconView(AuIcon.shield, size: 28, color: Color(0xFF04131F)),
            ),
            const SizedBox(height: 20),
            Text(tr('Mit Google anmelden', 'Sign in with Google'), style: text.headlineSmall),
            const SizedBox(height: 12),
            Text(
              tr(
                'Die Anmeldung läuft im Browser direkt bei Google. Auralis sieht dein Passwort nie und bekommt nur Leserechte für deine YouTube-Bibliothek.',
                'You sign in with Google in your browser. Auralis never sees your password and only gets read access to your YouTube library.',
              ),
              style: TextStyle(color: c.muted, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: working || !s.auth.available ? null : _signIn,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                icon: working
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const AuIconView(AuIcon.user, size: 20),
                label: Text(working ? tr('Warte auf den Browser …', 'Waiting for the browser …') : tr('Anmelden', 'Sign in')),
              ),
            ),
            if (!s.auth.available) ...[
              const SizedBox(height: 12),
              Text(
                tr('In dieser Testausgabe ist die Google-Anmeldung nicht eingerichtet.', 'Google sign-in is not set up in this test build.'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        );
      },
    );
  }
}
