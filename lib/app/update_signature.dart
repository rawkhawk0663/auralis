import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';

/// Öffentlicher Schlüssel für Updates (Base64, 32 Bytes Ed25519). Wird beim
/// Bauen gesetzt (Variable `AURALIS_UPDATE_PUBKEY` im GitHub-Projekt). Er ist
/// nicht geheim. Der passende private Schlüssel liegt nur als Geheimnis im
/// GitHub-Projekt und unterschreibt jede Windows-Ausgabe beim Bauen.
const updatePublicKey = String.fromEnvironment('AURALIS_UPDATE_PUBKEY');

/// Unterschrift von Updates (Ed25519). Unterschrieben wird nicht nur die
/// Prüfsumme der Datei, sondern auch die Versionsnummer. So lässt sich keine
/// ältere, ebenfalls echte Version als „neu“ unterschieben.
class UpdateSignature {
  UpdateSignature._();

  static String message(String tag, List<int> fileBytes) =>
      'auralis-update-v1\n$tag\n${sha256.convert(fileBytes)}\n';

  /// Prüft [signatureBase64] gegen [publicKeyBase64]. Bei jedem Zweifel: false.
  static Future<bool> verify({
    required String tag,
    required List<int> fileBytes,
    required String signatureBase64,
    String publicKeyBase64 = updatePublicKey,
  }) async {
    try {
      final pk = base64.decode(publicKeyBase64.trim());
      final sig = base64.decode(signatureBase64.trim());
      if (pk.length != 32 || sig.length != 64) return false;
      return await Ed25519().verify(
        utf8.encode(message(tag, fileBytes)),
        signature: Signature(sig, publicKey: SimplePublicKey(pk, type: KeyPairType.ed25519)),
      );
    } catch (_) {
      return false;
    }
  }
}
