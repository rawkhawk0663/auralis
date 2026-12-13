import 'package:material_ui/material_ui.dart';

import '../../app/window_buttons.dart';
import '../../widgets/visuals.dart';

/// Gemeinsamer Rahmen der Einstiegsseiten: Logo, Karte in der Mitte.
class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            WindowDragArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, windowButtonsWidth, 8),
                child: const Align(alignment: Alignment.centerLeft, child: AuralisWordmark()),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
