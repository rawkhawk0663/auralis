import 'package:auralis/core/net/secure_http.dart';

/// Attrappe für das Internet: merkt sich Anfragen, antwortet nach [handler].
class FakeHttp implements HttpTransport {
  FakeHttp(this.handler);
  final HttpReply Function(String method, Uri url, Map<String, String> headers, Map<String, String>? form) handler;
  final calls = <(String, Uri, Map<String, String>, Map<String, String>?)>[];

  @override
  Future<HttpReply> get(Uri url, {Map<String, String> headers = const {}}) async {
    calls.add(('GET', url, headers, null));
    return handler('GET', url, headers, null);
  }

  @override
  Future<HttpReply> postForm(Uri url, Map<String, String> form, {Map<String, String> headers = const {}}) async {
    calls.add(('POST', url, headers, form));
    return handler('POST', url, headers, form);
  }
}
