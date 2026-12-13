import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Antwort eines Servers.
class HttpReply {
  const HttpReply(this.statusCode, this.body);
  final int statusCode;
  final String body;
  bool get ok => statusCode >= 200 && statusCode < 300;
  Map<String, dynamic> json() {
    final v = jsonDecode(body);
    if (v is! Map<String, dynamic>) throw const FormatException('Unerwartete Antwort');
    return v;
  }
}

class BlockedRequestException implements Exception {
  BlockedRequestException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Weg ins Internet. In Tests wird eine Attrappe eingesetzt.
abstract class HttpTransport {
  Future<HttpReply> get(Uri url, {Map<String, String> headers = const {}});
  Future<HttpReply> postForm(Uri url, Map<String, String> form, {Map<String, String> headers = const {}});
}

/// Netzwerkregeln für alle Verbindungen zu Google:
/// - nur HTTPS, nur an die Hosts in [allowedHosts]
/// - Zertifikats-Pinning: Vertraut wird ausschliesslich den Root-Zertifikaten
///   von Google Trust Services (in `assets/certs/`), nicht allen Zertifizierungs-
///   stellen des Systems. Ein gefälschtes Zertifikat einer anderen Stelle wird abgelehnt.
/// - keine Weiterleitungen, feste Zeitlimits, Antworten höchstens 4 MB
class GoogleHttp implements HttpTransport {
  GoogleHttp._(this._context);

  static const allowedHosts = {'oauth2.googleapis.com', 'www.googleapis.com', 'youtube.googleapis.com'};
  static const certAssets = [
    'assets/certs/gtsr1.pem',
    'assets/certs/gtsr2.pem',
    'assets/certs/gtsr3.pem',
    'assets/certs/gtsr4.pem',
    'assets/certs/gsr4.pem',
  ];
  static const maxBytes = 4 * 1024 * 1024;

  final SecurityContext _context;

  /// Lädt die Root-Zertifikate (einmal beim Start).
  static Future<GoogleHttp> create(AssetBundle bundle) async {
    final ctx = SecurityContext(withTrustedRoots: false);
    for (final a in certAssets) {
      final data = await bundle.load(a);
      ctx.setTrustedCertificatesBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    }
    return GoogleHttp._(ctx);
  }

  static void checkAllowed(Uri url, Set<String> hosts) {
    if (url.scheme != 'https') throw BlockedRequestException('Nur HTTPS ist erlaubt');
    if (!hosts.contains(url.host)) throw BlockedRequestException('Host nicht erlaubt: ${url.host}');
    if (url.userInfo.isNotEmpty) throw BlockedRequestException('Adresse mit Zugangsdaten abgelehnt');
  }

  HttpClient _client() => HttpClient(context: _context)
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 15)
    ..userAgent = 'Auralis'
    // Nie ein Zertifikat „trotzdem“ annehmen.
    ..badCertificateCallback = (cert, host, port) => false;

  @override
  Future<HttpReply> get(Uri url, {Map<String, String> headers = const {}}) =>
      _send('GET', url, headers: headers);

  @override
  Future<HttpReply> postForm(Uri url, Map<String, String> form, {Map<String, String> headers = const {}}) =>
      _send('POST', url, headers: headers, form: form);

  Future<HttpReply> _send(String method, Uri url, {required Map<String, String> headers, Map<String, String>? form}) async {
    checkAllowed(url, allowedHosts);
    final client = _client();
    try {
      final req = await client.openUrl(method, url);
      req.followRedirects = false;
      headers.forEach(req.headers.set);
      if (form != null) {
        req.headers.contentType = ContentType('application', 'x-www-form-urlencoded', charset: 'utf-8');
        req.write(Uri(queryParameters: form).query);
      }
      final res = await req.close().timeout(const Duration(seconds: 30));
      final bytes = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) throw BlockedRequestException('Antwort zu gross');
      }
      return HttpReply(res.statusCode, utf8.decode(bytes, allowMalformed: true));
    } finally {
      client.close(force: true);
    }
  }
}
