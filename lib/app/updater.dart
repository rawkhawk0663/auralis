import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'error_log.dart';
import 'l10n.dart';
import 'update_signature.dart';
import 'version.dart';

/// Eine Version im öffentlichen Projekt auf GitHub.
class UpdateInfo {
  const UpdateInfo({
    required this.tag,
    required this.number,
    required this.page,
    this.windowsZip,
    this.windowsSig,
    this.notes = '',
  });
  final String tag;
  final int number;
  final Uri page;
  final Uri? windowsZip;
  final Uri? windowsSig;
  final String notes;
}

/// Fehler beim Update mit einem Text, der für Menschen gedacht ist (nur
/// eigene Texte; Fehlertexte von aussen werden nie angezeigt).
class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Sucht nach neuen Versionen und installiert sie (unter Windows).
///
/// Sicherheit: Ein Windows-Update wird nur installiert, wenn seine
/// Unterschrift (Ed25519, [UpdateSignature]) zum eingebauten öffentlichen
/// Schlüssel passt. Ohne gültige Unterschrift öffnet Auralis nur die
/// Download-Seite.
class Updater {
  Updater._();

  static const repo = 'rawkhawk0663/auralis';

  /// Erlaubte Hosts für die Update-Suche und Downloads (inkl. Weiterleitungen).
  static const allowedHosts = {
    'api.github.com',
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  /// Grösser darf ein Update nicht sein.
  static const maxDownloadBytes = 300 * 1024 * 1024;

  static int? numberOf(String tag) => partsOf(tag)?.$3;

  static (int, int, int)? partsOf(String tag) {
    final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(tag.trim());
    if (m == null) return null;
    return (int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
  }

  /// Ist Version [a] neuer als [b]? Unbekannte Versionen gelten als ganz alt.
  static bool newerThan(String a, String b) {
    final x = partsOf(a), y = partsOf(b);
    if (x == null) return false;
    if (y == null) return true;
    if (x.$1 != y.$1) return x.$1 > y.$1;
    if (x.$2 != y.$2) return x.$2 > y.$2;
    return x.$3 > y.$3;
  }

  static int get currentNumber => numberOf(auralisVersion) ?? 0;

  /// Öffnet eine Verbindung und folgt Weiterleitungen nur zu [allowedHosts].
  static Future<HttpClientResponse> _open(HttpClient client, Uri url) async {
    var u = url;
    for (var hop = 0; hop < 6; hop++) {
      if (u.scheme != 'https' || !allowedHosts.contains(u.host)) {
        throw UpdateException(tr('Unerwartete Download-Adresse: ${u.host}', 'Unexpected download address: ${u.host}'));
      }
      final req = await client.getUrl(u);
      req.followRedirects = false;
      req.headers
        ..set(HttpHeaders.userAgentHeader, 'Auralis-App')
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json, application/octet-stream');
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.isRedirect) {
        final loc = res.headers.value(HttpHeaders.locationHeader);
        await res.drain<void>();
        if (loc == null) break;
        u = u.resolve(loc);
        continue;
      }
      return res;
    }
    throw UpdateException(tr('Zu viele Weiterleitungen', 'Too many redirects'));
  }

  static Future<List<int>> _download(HttpClient client, Uri url, {int max = maxDownloadBytes, void Function(double)? onProgress}) async {
    final res = await _open(client, url);
    if (res.statusCode != 200) {
      throw UpdateException(tr('Download fehlgeschlagen (${res.statusCode})', 'Download failed (${res.statusCode})'));
    }
    final total = res.contentLength;
    final out = BytesBuilder(copy: false);
    // Kommt 30 Sekunden lang nichts mehr an, gilt der Download als hängend.
    await for (final chunk in res.timeout(
      const Duration(seconds: 30),
      onTimeout: (sink) => sink.addError(UpdateException(tr(
        'Der Download hängt (keine Daten mehr von GitHub). Bitte später nochmals versuchen.',
        'The download stalled (no more data from GitHub). Please try again later.',
      ))),
    )) {
      out.add(chunk);
      if (out.length > max) throw UpdateException(tr('Download zu gross', 'Download too large'));
      if (total > 0) onProgress?.call(out.length / total);
    }
    return out.takeBytes();
  }

  /// Neueste Version (null = keine gefunden). Wirft bei Netzwerkfehlern.
  static Future<UpdateInfo?> latest() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final res = await _open(client, Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
      if (res.statusCode == 404) return null;
      if (res.statusCode != 200) {
        throw UpdateException(tr('GitHub antwortet mit ${res.statusCode}', 'GitHub replies with ${res.statusCode}'));
      }
      final text = await res.transform(utf8.decoder).join();
      if (text.length > 2 * 1024 * 1024) throw const FormatException('Antwort zu gross');
      final j = jsonDecode(text);
      if (j is! Map<String, dynamic>) return null;
      final tag = j['tag_name'] as String? ?? '';
      final number = numberOf(tag);
      if (number == null) return null;
      Uri? asset(String name) {
        for (final a in j['assets'] as List<dynamic>? ?? const []) {
          if (a is Map && a['name'] == name) {
            final u = Uri.tryParse(a['browser_download_url'] as String? ?? '');
            if (u != null && u.scheme == 'https' && allowedHosts.contains(u.host)) return u;
          }
        }
        return null;
      }

      final page = Uri.tryParse(j['html_url'] as String? ?? '');
      return UpdateInfo(
        tag: tag,
        number: number,
        page: page != null && page.host == 'github.com' ? page : Uri.parse('https://github.com/$repo/releases/latest'),
        windowsZip: asset('Auralis-Windows.zip'),
        windowsSig: asset('Auralis-Windows.zip.sig'),
        notes: (j['body'] as String? ?? '').replaceAll('**', '').replaceFirst(RegExp(r'^\s*Neu / New:\s*'), '').trim(),
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool isNewer(UpdateInfo u) => newerThan(u.tag, auralisVersion);

  // Arbeit im Hintergrund (eigener Isolate). Bewusst eigene Funktionen: eine
  // Closure direkt in [installWindows] würde dessen ganzen Zustand mitnehmen
  // (z. B. [onProgress] mit Teilen der Oberfläche), und der lässt sich nicht
  // an einen anderen Isolate schicken.
  @visibleForTesting
  static Future<void> extractInBackground(List<int> bytes, String outPath) =>
      Isolate.run(() => extractZipSafely(bytes, outPath));
  static Future<({bool ok, List<String> log})> _swapInBackground(String from, String to) => Isolate.run(() => swapFiles(from, to));

  /// Kann sich Auralis hier selbst ersetzen? (Windows, Schlüssel eingebaut, Ordner beschreibbar.)
  static Future<bool> canSelfInstall() async {
    if (!Platform.isWindows || updatePublicKey.isEmpty) return false;
    final dir = File(Platform.resolvedExecutable).parent;
    final probe = File(p.join(dir.path, '.auralis-update-test'));
    try {
      await probe.writeAsString('x');
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Windows: Update herunterladen, Unterschrift prüfen, sicher auspacken und
  /// Auralis durch die neue Version ersetzen. [onProgress]: 0..1.
  static Future<void> installWindows(UpdateInfo u, {void Function(double)? onProgress}) async {
    final zipUrl = u.windowsZip, sigUrl = u.windowsSig;
    if (zipUrl == null || sigUrl == null) {
      throw UpdateException(tr('In dieser Version fehlt die Windows-Datei oder ihre Unterschrift.', 'This version lacks the Windows file or its signature.'));
    }
    if (!isNewer(u)) {
      throw UpdateException(tr('Diese Version ist nicht neuer als die installierte.', 'This version is not newer than the installed one.'));
    }
    final work = Directory(p.join((await getTemporaryDirectory()).path, 'auralis-update-${u.number}'));
    if (await work.exists()) await work.delete(recursive: true);
    await work.create(recursive: true);

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    final List<int> zipBytes;
    final String sig;
    try {
      sig = utf8.decode(await _download(client, sigUrl, max: 4096));
      zipBytes = await _download(client, zipUrl, onProgress: (x) => onProgress?.call(x * 0.85));
    } finally {
      client.close(force: true);
    }

    // Unterschrift prüfen, bevor irgendetwas ausgepackt wird.
    if (!await UpdateSignature.verify(tag: u.tag, fileBytes: zipBytes, signatureBase64: sig)) {
      throw UpdateException(
        tr(
          'Die Unterschrift des Updates stimmt nicht. Es wurde nichts installiert.',
          'The update signature does not match. Nothing was installed.',
        ),
      );
    }
    onProgress?.call(0.9);

    final unpacked = Directory(p.join(work.path, 'neu'));
    final outPath = unpacked.path;
    try {
      await extractInBackground(zipBytes, outPath);
    } catch (e, st) {
      ErrorLog.record(e, st, where: 'Update auspacken');
      throw UpdateException(tr('Das Update-Paket ist beschädigt. Es wurde nichts installiert.', 'The update package is damaged. Nothing was installed.'));
    }
    if (!await File(p.join(unpacked.path, 'Auralis.exe')).exists()) {
      throw UpdateException(tr('Das Update ist unvollständig (Auralis.exe fehlt).', 'The update is incomplete (Auralis.exe is missing).'));
    }
    onProgress?.call(0.95);

    final target = File(Platform.resolvedExecutable).parent.path;
    final log = await _logFile();
    final lines = <String>['Update ${u.tag}', 'Ziel ${u.number}', 'Unterschrift gültig', 'Heruntergeladen und ausgepackt'];
    Future<void> writeLog() => log.writeAsString('${lines.join('\r\n')}\r\n');
    await writeLog();

    final swap = await _swapInBackground(outPath, target);
    lines.addAll(swap.log);
    if (!swap.ok) {
      ErrorLog.record(StateError(swap.log.join(' | ')), StackTrace.current, where: 'Update: Dateien ersetzen');
      try {
        await log.delete();
      } catch (_) {}
      throw UpdateException(
        tr(
          'Die neuen Dateien liessen sich nicht in den Auralis-Ordner legen. Die bisherige Version bleibt.',
          'The new files could not be put into the Auralis folder. The current version stays.',
        ),
      );
    }
    lines.add('FERTIG');
    await writeLog();
    onProgress?.call(1);

    await Process.start(p.join(target, 'Auralis.exe'), const [], workingDirectory: target, mode: ProcessStartMode.detached);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    quitNow();
  }

  /// Packt ein ZIP aus und lehnt jeden Eintrag ab, der aus [outDir]
  /// herausführen würde („Zip Slip“: `../`, absolute Pfade, Laufwerke).
  static void extractZipSafely(List<int> zipBytes, String outDir) {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final root = p.normalize(p.absolute(outDir));
    var total = 0;
    for (final entry in archive) {
      final name = entry.name.replaceAll('\\', '/');
      if (name.isEmpty || name.startsWith('/') || name.contains(':') || name.split('/').contains('..')) {
        throw FileSystemException('Unzulässiger Pfad im Update', name);
      }
      final dest = p.normalize(p.join(root, name));
      if (!p.isWithin(root, dest)) throw FileSystemException('Unzulässiger Pfad im Update', name);
      if (entry.isFile) {
        final data = entry.content;
        total += data.length;
        if (total > 1024 * 1024 * 1024) throw const FileSystemException('Update zu gross');
        File(dest)
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(data);
      } else {
        Directory(dest).createSync(recursive: true);
      }
    }
  }

  /// Auralis sofort beenden (Windows: TerminateProcess).
  static Never quitNow() {
    try {
      Process.killPid(pid, ProcessSignal.sigkill);
    } catch (_) {}
    exit(0);
  }

  /// Endung der beiseitegeschobenen alten Dateien.
  static const oldSuffix = '.auralis-alt';

  /// Legt alle Dateien aus [newDir] nach [targetDir]. Bestehende Dateien
  /// werden erst umbenannt (`<name>.<zeit>.auralis-alt`, das geht auch, wenn
  /// Auralis sie gerade benutzt), dann kommt die neue Datei an ihren Platz.
  /// Unveränderte Dateien bleiben, wie sie sind. Schlägt ein Schritt fehl,
  /// wird alles zurückgestellt (ok = false).
  static Future<({bool ok, List<String> log})> swapFiles(String newDir, String targetDir) async {
    final log = <String>[];
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final files = <String>[];
    await for (final e in Directory(newDir).list(recursive: true, followLinks: false)) {
      if (e is File) files.add(p.relative(e.path, from: newDir));
    }
    files.sort();
    // Was schon getan ist, für das Zurückstellen: (Ziel, beiseitegeschoben unter).
    final done = <(String, String?)>[];
    var skipped = 0;
    String? current;
    try {
      for (final rel in files) {
        current = rel;
        final src = File(p.join(newDir, rel));
        final dst = File(p.join(targetDir, rel));
        String? moved;
        if (await dst.exists()) {
          if (await _sameContent(src, dst)) {
            skipped++;
            continue;
          }
          moved = '${dst.path}.$stamp$oldSuffix';
          await dst.rename(moved);
        } else {
          await dst.parent.create(recursive: true);
        }
        done.add((dst.path, moved));
        await src.copy(dst.path);
      }
      log.add('Ausgetauscht: ${done.length} Dateien, unverändert: $skipped');
      return (ok: true, log: log);
    } catch (e) {
      log.add('Fehler bei $current: $e');
      for (final (path, moved) in done.reversed) {
        try {
          final f = File(path);
          if (await f.exists()) await f.delete();
          if (moved != null) await File(moved).rename(path);
        } catch (e2) {
          log.add('Zurückstellen von $path ging nicht: $e2');
        }
      }
      log.add('Alles zurückgestellt');
      return (ok: false, log: log);
    }
  }

  static Future<bool> _sameContent(File a, File b) async {
    try {
      if (await a.length() != await b.length()) return false;
      final x = await a.readAsBytes(), y = await b.readAsBytes();
      for (var i = 0; i < x.length; i++) {
        if (x[i] != y[i]) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Beim Start: alte, beiseitegeschobene Dateien und heruntergeladene
  /// Updates wegräumen. Was noch benutzt wird, bleibt bis zum nächsten Mal.
  static Future<void> cleanUp() async {
    if (!Platform.isWindows) return;
    await cleanUpDir(File(Platform.resolvedExecutable).parent.path);
    try {
      await for (final e in (await getTemporaryDirectory()).list(followLinks: false)) {
        if (e is Directory && p.basename(e.path).startsWith('auralis-update-')) {
          try {
            await e.delete(recursive: true);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Löscht alle `*.auralis-alt` unter [dir].
  static Future<void> cleanUpDir(String dir) async {
    try {
      await for (final e in Directory(dir).list(recursive: true, followLinks: false)) {
        if (e is File && e.path.endsWith(oldSuffix)) {
          try {
            await e.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  static Future<File> _logFile() async => File(p.join((await getApplicationSupportDirectory()).path, 'update.log'));

  /// Nach einem Update (beim Start): Hat es geklappt? Gibt eine Meldung
  /// zurück (null = es lief kein Update) und räumt das Protokoll weg.
  static Future<({bool ok, String message})?> lastUpdateResult() async {
    if (!Platform.isWindows) return null;
    try {
      final f = await _logFile();
      if (!await f.exists()) return null;
      final text = await f.readAsString();
      await f.delete();
      final goal = int.tryParse(RegExp(r'Ziel (\d+)').firstMatch(text)?.group(1) ?? '');
      if (text.contains('FERTIG') && (goal == null || currentNumber >= goal)) {
        return (
          ok: true,
          message: tr(
            'Update installiert – jetzt läuft Auralis $auralisVersion.',
            'Update installed – Auralis $auralisVersion is now running.',
          ),
        );
      }
      final reason = text.contains('FERTIG')
          ? tr(
              'Die neuen Dateien sind da, aber es läuft noch die alte Version.',
              'The new files are there, but the old version is still running.',
            )
          : tr('Das Ersetzen wurde nicht abgeschlossen.', 'Replacing the files was not completed.');
      return (
        ok: false,
        message: tr(
          'Das Update ging nicht: $reason Bitte lade es von Hand herunter.',
          'The update didn’t work: $reason Please download it by hand.',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Seite mit dem Download im Browser öffnen (wenn Auralis sich nicht selbst
  /// ersetzen kann).
  static Future<void> openPage(UpdateInfo u) async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', [u.page.toString()]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [u.page.toString()]);
      } else {
        await launchUrl(u.page, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }
}
