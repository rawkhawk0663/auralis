import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/l10n.dart';
import '../../app/theme.dart';
import '../../core/app_scope.dart';
import '../../core/premium.dart';
import '../../widgets/au_icons.dart';
import 'onboarding_frame.dart';

/// Erster Schritt: Auralis ist nur für YouTube-Premium-Mitglieder.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final c = context.au;
    return OnboardingFrame(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(gradient: c.gradient(c.glow), borderRadius: BorderRadius.circular(16)),
          child: AuIconView(AuIcon.note, size: 28, color: c.onGlow),
        ),
        const SizedBox(height: 20),
        Text(tr('Nur mit YouTube Premium', 'YouTube Premium only'), style: text.headlineSmall),
        const SizedBox(height: 12),
        Text(
          tr(
            'Auralis ist ein Player für Mitglieder von YouTube Premium. Werbefrei und im Hintergrund hören geht nur mit einem Premium-Abo – Auralis umgeht dabei nichts.',
            'Auralis is a player for YouTube Premium members. Ad-free and background listening need a Premium subscription – Auralis does not bypass anything.',
          ),
          style: TextStyle(color: c.muted, height: 1.5),
        ),
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: () => launchUrl(PremiumGate.membershipPage, mode: LaunchMode.externalApplication),
          icon: const AuIconView(AuIcon.external, size: 18),
          label: Text(tr('Mein Abo auf YouTube prüfen', 'Check my membership on YouTube')),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _checked,
          onChanged: (v) => setState(() => _checked = v ?? false),
          title: Text(tr('Ich habe ein aktives YouTube-Premium-Abo.', 'I have an active YouTube Premium membership.')),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _checked ? s.premium.confirm : null,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(tr('Weiter', 'Continue')),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tr(
            'YouTube teilt Apps nicht mit, ob ein Konto Premium hat. Deshalb fragt Auralis einmal im Jahr nach.',
            'YouTube does not tell apps whether an account has Premium. That is why Auralis asks once a year.',
          ),
          style: text.bodySmall?.copyWith(color: c.muted),
        ),
      ],
    );
  }
}
