import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensmos_app/services/phone_probe/probe_runner.dart';

void main() {
  test('tylko publiczne IPv4', () {
    bool pub(String s) => isPublicIpv4(InternetAddress(s));
    for (final s in ['192.168.1.1', '10.0.0.1', '172.16.5.5', '172.31.255.1', '100.64.0.1',
        '100.127.1.1', '127.0.0.1', '169.254.1.1', '0.1.2.3', '224.0.0.1', '255.255.255.255',
        '192.0.2.1', '198.51.100.7', '203.0.113.9', '198.18.0.1', '192.0.0.8']) {
      expect(pub(s), isFalse, reason: s);
    }
    for (final s in ['1.1.1.1', '8.8.8.8', '195.187.36.10', '172.32.0.1', '100.128.0.1', '193.0.0.164']) {
      expect(pub(s), isTrue, reason: s);
    }
    expect(isPublicIpv4(InternetAddress('2001:4860::8888')), isFalse);
  });

  test('ping iputils: straty, rtt, jitter', () {
    const out = '''PING 1.1.1.1 (1.1.1.1) 56(84) bytes of data.
64 bytes from 1.1.1.1: icmp_seq=1 ttl=58 time=11.2 ms

--- 1.1.1.1 ping statistics ---
5 packets transmitted, 4 received, 20% packet loss, time 812ms
rtt min/avg/max/mdev = 10.912/11.402/12.004/0.401 ms''';
    final p = ProbeRunner.parsePing(out)!;
    expect(p['samples'], 5);
    expect(p['loss_pct'], 20.0);
    expect(p['rtt_ms'], 11.402);
    expect(p['jitter_ms'], 0.401);
  });

  test('ping toybox bez mdev i bez odpowiedzi', () {
    final a = ProbeRunner.parsePing('3 packets transmitted, 3 received\nround-trip min/avg/max = 5.1/6.2/7.3 ms')!;
    expect(a['rtt_ms'], 6.2);
    expect(a.containsKey('jitter_ms'), isFalse);
    final b = ProbeRunner.parsePing('1 packets transmitted, 0 received, 100% packet loss')!;
    expect(b['loss_pct'], 100.0);
    expect(b.containsKey('rtt_ms'), isFalse);
  });

  test('przeskok trasy z TTL exceeded', () {
    expect(ProbeRunner.parseHop('From 80.50.1.2: icmp_seq=1 Time to live exceeded'), '80.50.1.2');
    expect(ProbeRunner.parseHop('From 192.168.1.1 icmp_seq=1 Time to live exceeded'), '192.168.1.1');
    expect(ProbeRunner.parseHop('1 packets transmitted, 0 received'), isNull);
  });

  test('zadanie z BE jest przycinane do limitów', () {
    final j = ProbeJob.fromJson({'id': 7, 'kind': 'icmp', 'host': '1.1.1.1', 'count': 500, 'timeout_ms': 1, 'bytes': 999999999});
    expect(j.id, '7');
    expect(j.count, 10);
    expect(j.timeoutMs, 500);
    expect(j.bytes, 25000000);
    expect(j.intervalMs, 1000);
    expect(ProbeJob.fromJson({'interval_ms': 50}).intervalMs, 200);
  });

  test('prędkość tylko z hostów z listy i po https', () async {
    final r = ProbeRunner();
    final bad = await r.run(ProbeJob.fromJson({'id': 'a', 'kind': 'speed', 'url': 'https://evil.example/x'}));
    expect(bad['ok'], isFalse);
    expect(bad['err'], 'url');
    final http = await r.run(ProbeJob.fromJson({'id': 'b', 'kind': 'speed', 'url': 'http://speed.cloudflare.com/__down'}));
    expect(http['err'], 'url');
  });

  test('cel w sieci domowej odrzucony bez pingowania', () async {
    final r = ProbeRunner(pingBin: '/nie/istnieje');
    for (final k in ['icmp', 'tcp', 'trace']) {
      final res = await r.run(ProbeJob.fromJson({'id': k, 'kind': k, 'host': '192.168.1.1'}));
      expect(res['err'], 'target', reason: k);
    }
  });
}
