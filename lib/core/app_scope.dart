import 'package:flutter/widgets.dart';

import 'auth/google_auth.dart';
import 'device_settings.dart';
import 'music_source.dart';
import 'player.dart';
import 'premium.dart';

/// Alles, was die Seiten brauchen, an einer Stelle.
class AppServices {
  AppServices({
    required this.settings,
    required this.auth,
    required this.premium,
    required this.source,
    required this.player,
    required this.demo,
  });
  final DeviceSettings settings;
  final GoogleAuth auth;
  final PremiumGate premium;
  final MusicSource source;
  final PlayerController player;

  /// Mit erfundenen Daten (Tests, Bildschirmfotos), ohne Google.
  final bool demo;
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});
  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope old) => old.services != services;
}
