import 'dart:isolate';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:auralis/app/update_signature.dart';
import 'package:auralis/app/updater.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Unterschrift von Updates', () {
    late String pub;
    late SimpleKeyPair pair;
    final file = utf8.encode('Inhalt des Updates');

    setUpAll(() async {
      pair = await Ed25519().newKeyPair();
      pub = base64.encode((await pair.extractPublicKey()).bytes);
    });

    Future<String> sign(String tag, List<int> bytes) async =>
        base64.encode((await Ed25519().sign(utf8.encode(UpdateSignature.message(tag, bytes)), keyPair: pair)).bytes);

    test('echte Unterschrift wird angenommen', () async {
      final sig = await sign('v0.1.5', file);
      expect(await UpdateSignature.verify(tag: 'v0.1.5', fileBytes: file, signatureBase64: sig, publicKeyBase64: pub), isTrue);
    });
    test('veränderte Datei wird abgelehnt', () async {
      final sig = await sign('v0.1.5', file);
      expect(await UpdateSignature.verify(tag: 'v0.1.5', fileBytes: [...file, 0], signatureBase64: sig, publicKeyBase64: pub), isFalse);
    });
    test('alte Version mit neuer Nummer wird abgelehnt', () async {
      final sig = await sign('v0.1.3', file);
      expect(await UpdateSignature.verify(tag: 'v0.1.9', fileBytes: file, signatureBase64: sig, publicKeyBase64: pub), isFalse);
    });
    test('fremder Schlüssel, Unsinn und fehlender Schlüssel werden abgelehnt', () async {
      final other = await Ed25519().newKeyPair();
      final otherSig = base64.encode((await Ed25519().sign(utf8.encode(UpdateSignature.message('v0.1.5', file)), keyPair: other)).bytes);
      expect(await UpdateSignature.verify(tag: 'v0.1.5', fileBytes: file, signatureBase64: otherSig, publicKeyBase64: pub), isFalse);
      expect(await UpdateSignature.verify(tag: 'v0.1.5', fileBytes: file, signatureBase64: 'unsinn', publicKeyBase64: pub), isFalse);
      expect(await UpdateSignature.verify(tag: 'v0.1.5', fileBytes: file, signatureBase64: await sign('v0.1.5', file), publicKeyBase64: ''), isFalse);
    });
  });

  group('Versionen', () {
    test('Vergleich', () {
      expect(Updater.newerThan('v0.1.10', 'v0.1.9'), isTrue);
      expect(Updater.newerThan('v1.0.1', 'v0.1.99'), isTrue);
      expect(Updater.newerThan('v0.1.9', 'v0.1.9'), isFalse);
      expect(Updater.newerThan('v0.1.5', 'Testversion'), isTrue);
      expect(Updater.newerThan('v0.1.5-boese', 'v0.1.4'), isFalse);
    });
  });

  group('Auspacken', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('auralis-zip'));
    tearDown(() => tmp.deleteSync(recursive: true));

    List<int> zip(Map<String, String> files) {
      final a = Archive();
      files.forEach((name, content) => a.addFile(ArchiveFile(name, content.length, utf8.encode(content))));
      return ZipEncoder().encode(a);
    }

    test('normale Dateien', () {
      Updater.extractZipSafely(zip({'Auralis.exe': 'x', 'data/app.so': 'y'}), '${tmp.path}/out');
      expect(File('${tmp.path}/out/data/app.so').readAsStringSync(), 'y');
    });
    test('„Zip Slip“ mit ../ wird abgelehnt', () {
      expect(() => Updater.extractZipSafely(zip({'../boese.exe': 'x'}), '${tmp.path}/out'), throwsA(isA<FileSystemException>()));
      expect(File('${tmp.path}/boese.exe').existsSync(), isFalse);
    });
    test('Auspacken im Hintergrund nimmt nichts vom Aufrufer mit', () async {
      // Ein ReceivePort lässt sich nicht an einen anderen Isolate schicken –
      // wie Teile der Oberfläche. Er liegt hier im Zustand des Aufrufers.
      final notSendable = ReceivePort();
      void onProgress(double _) => notSendable.sendPort;
      await Updater.extractInBackground(zip({'Auralis.exe': 'x'}), '${tmp.path}/bg');
      onProgress(1);
      notSendable.close();
      expect(File('${tmp.path}/bg/Auralis.exe').existsSync(), isTrue);
    });
    test('absolute Pfade und Laufwerke werden abgelehnt', () {
      expect(() => Updater.extractZipSafely(zip({'/etc/boese': 'x'}), '${tmp.path}/out'), throwsA(isA<FileSystemException>()));
      expect(() => Updater.extractZipSafely(zip({'C:/Windows/boese.exe': 'x'}), '${tmp.path}/out'), throwsA(isA<FileSystemException>()));
    });
  });
}
