// ignore_for_file: avoid_print
// Unterschreibt ein Windows-Update beim Bauen (GitHub Actions).
// Aufruf: dart run tool/sign_update.dart <tag> <datei>
// Der private Schlüssel kommt aus der Umgebungsvariable AURALIS_UPDATE_KEY.
// Ergebnis: <datei>.sig (Base64 der Ed25519-Unterschrift).
import 'dart:convert';
import 'dart:io';

import 'package:auralis/app/update_signature.dart';
import 'package:cryptography/cryptography.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('Aufruf: dart run tool/sign_update.dart <tag> <datei>');
    exit(2);
  }
  final key = Platform.environment['AURALIS_UPDATE_KEY'] ?? '';
  if (key.isEmpty) {
    stderr.writeln('AURALIS_UPDATE_KEY fehlt – keine Unterschrift.');
    exit(1);
  }
  final tag = args[0];
  final file = File(args[1]);
  final bytes = await file.readAsBytes();
  final pair = await Ed25519().newKeyPairFromSeed(base64.decode(key.trim()));
  final sig = await Ed25519().sign(utf8.encode(UpdateSignature.message(tag, bytes)), keyPair: pair);
  await File('${file.path}.sig').writeAsString(base64.encode(sig.bytes));
  // Gegenprobe mit dem öffentlichen Schlüssel.
  final pub = base64.encode((await pair.extractPublicKey()).bytes);
  final ok = await UpdateSignature.verify(tag: tag, fileBytes: bytes, signatureBase64: base64.encode(sig.bytes), publicKeyBase64: pub);
  if (!ok) {
    stderr.writeln('Gegenprobe fehlgeschlagen.');
    exit(1);
  }
  final expected = Platform.environment['AURALIS_UPDATE_PUBKEY'] ?? '';
  if (expected.isNotEmpty && expected.trim() != pub) {
    stderr.writeln('Privater und öffentlicher Schlüssel passen nicht zusammen.');
    exit(1);
  }
  print('Unterschrieben: ${file.path}.sig');
}
