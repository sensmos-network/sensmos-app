import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sensmos_app/services/rpc_failover.dart';

String _rpc(String method) =>
    jsonEncode({'jsonrpc': '2.0', 'id': 1, 'method': method, 'params': []});

void main() {
  test('archive error from publicnode goes to the next endpoint', () async {
    final hosts = <String>[];
    final c = RpcFailoverClient(['https://a', 'https://b'], MockClient((r) async {
      hosts.add(r.url.host);
      if (r.url.host == 'a') {
        return http.Response(
            '{"jsonrpc":"2.0","id":1,"error":{"code":-32602,"message":"Archive requests require a personal token"}}',
            200);
      }
      return http.Response('{"jsonrpc":"2.0","id":1,"result":{"status":"0x1"}}', 200);
    }));
    final r = await c.post(Uri.parse('https://ignored'), body: _rpc('eth_getTransactionReceipt'));
    expect(r.body, contains('"status":"0x1"'));
    expect(hosts, ['a', 'b']);
    // następne zapytanie zaczyna od węzła, który odpowiedział dobrze
    hosts.clear();
    await c.post(Uri.parse('https://ignored'), body: _rpc('eth_blockNumber'));
    expect(hosts, ['b']);
  });

  test('revert or nonce error is returned as is, without failover', () async {
    var calls = 0;
    final c = RpcFailoverClient(['https://a', 'https://b'], MockClient((r) async {
      calls++;
      return http.Response(
          '{"jsonrpc":"2.0","id":1,"error":{"code":-32000,"message":"nonce too low"}}', 200);
    }));
    final r = await c.post(Uri.parse('https://x'), body: _rpc('eth_sendRawTransaction'));
    expect(r.body, contains('nonce too low'));
    expect(calls, 1);
  });

  test('429 and connection errors try the next endpoint, last answer wins', () async {
    final c = RpcFailoverClient(['https://a', 'https://b', 'https://c'], MockClient((r) async {
      if (r.url.host == 'a') throw http.ClientException('down');
      return http.Response('too many requests', 429);
    }));
    final r = await c.post(Uri.parse('https://x'), body: _rpc('eth_call'));
    expect(r.statusCode, 429);
  });
}
