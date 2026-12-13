// ignore_for_file: avoid_print
// Erzeugt EINMAL das Schlüsselpaar für die Update-Unterschrift.
// Aufruf: dart run tool/update_key.dart
//
// - Den PRIVATEN Schlüssel als Geheimnis AURALIS_UPDATE_KEY im GitHub-Projekt
//   hinterlegen (Settings → Secrets and variables → Actions → Secrets).
//   Danach nirgends sonst aufbewahren als in einem Passwort-Manager.
// - Den ÖFFENTLICHEN Schlüssel als Variable AURALIS_UPDATE_PUBKEY hinterlegen
//   (… → Variables). Er wird in die App eingebaut.
import 'dart:convert';

import 'package:cryptography/cryptography.dart';

Future<void> main() async {
  final pair = await Ed25519().newKeyPair();
  final seed = await pair.extractPrivateKeyBytes();
  final pub = (await pair.extractPublicKey()).bytes;
  print('AURALIS_UPDATE_KEY (geheim):     ${base64.encode(seed)}');
  print('AURALIS_UPDATE_PUBKEY (öffentlich): ${base64.encode(pub)}');
}
