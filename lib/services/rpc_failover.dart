import 'dart:convert';

import 'package:http/http.dart' as http;

/// Klient HTTP dla JSON-RPC Polygonu z kilkoma publicznymi węzłami po kolei.
///
/// Darmowe węzły potrafią odrzucić pojedyncze zapytanie, choć sieć działa: publicnode po
/// świeżej transakcji odpowiada na eth_getTransactionReceipt błędem -32602 „Archive requests
/// require a personal token" (trafia na węzeł bez archiwum), inne dają 429 albo 5xx. Wtedy
/// to samo zapytanie idzie do następnego węzła z listy; ostatni błąd wraca do apki bez zmian.
///
/// Zwykłe błędy wykonania (revert, nonce, za mało POL) NIE przełączają węzła: każdy węzeł
/// odpowiedziałby tak samo, a eth_sendRawTransaction nie może iść drugi raz bez potrzeby.
class RpcFailoverClient extends http.BaseClient {
  RpcFailoverClient(this.endpoints, [http.Client? inner]) : _inner = inner ?? http.Client();

  final List<String> endpoints;
  final http.Client _inner;
  int _start = 0; // węzeł, który ostatnio odpowiedział dobrze — od niego zaczyna kolejne zapytanie

  static const _timeout = Duration(seconds: 20);

  /// Błąd po stronie węzła (nie samej transakcji) — warto spytać inny węzeł.
  static bool nodeSideError(int status, String body) {
    if (status != 200) return true; // 429 limit, 403 klucz, 5xx awaria węzła
    final s = body.toLowerCase();
    return s.contains('archive') ||
        s.contains('personal token') ||
        s.contains('api key') ||
        s.contains('rate limit') ||
        s.contains('too many requests') ||
        s.contains('missing trie node') ||
        s.contains('header not found');
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = await request.finalize().toBytes();
    final isSendRaw = utf8.decode(body, allowMalformed: true).contains('eth_sendRawTransaction');
    Object? lastError;
    http.Response? lastResp;
    for (var k = 0; k < endpoints.length; k++) {
      final i = (_start + k) % endpoints.length;
      final req = http.Request(request.method, Uri.parse(endpoints[i]))
        ..headers.addAll(request.headers)
        ..bodyBytes = body;
      http.Response resp;
      try {
        resp = await http.Response.fromStream(await _inner.send(req).timeout(_timeout));
      } catch (e) {
        // Wysyłka podpisanej tx: po zerwaniu połączenia nie wiadomo, czy węzeł ją przyjął.
        // Drugi węzeł i tak przyjmie tę samą tx (ten sam hash) albo odpowie „already known".
        lastError = e;
        if (isSendRaw && k > 0) break;
        continue;
      }
      if (!nodeSideError(resp.statusCode, resp.body)) {
        _start = i;
        return _streamed(resp, request);
      }
      lastResp = resp;
    }
    if (lastResp != null) return _streamed(lastResp, request);
    throw lastError ?? http.ClientException('No Polygon RPC endpoint answered');
  }

  http.StreamedResponse _streamed(http.Response r, http.BaseRequest req) =>
      http.StreamedResponse(Stream.value(r.bodyBytes), r.statusCode,
          contentLength: r.bodyBytes.length, headers: r.headers, request: req,
          reasonPhrase: r.reasonPhrase);

  @override
  void close() => _inner.close();
}
