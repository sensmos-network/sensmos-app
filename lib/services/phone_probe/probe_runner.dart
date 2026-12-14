import 'dart:async';
import 'dart:io';

/// Telefon jako nod pomiarowy: wykonanie zadań z BE (ping, TCP, DNS, trasa, prędkość).
///
/// Zasady bezpieczeństwa takie same jak w FW 1.18 (nw_ipv4_is_public): telefon mierzy
/// WYŁĄCZNIE publiczne adresy IPv4, nigdy sieci domowej, CGNAT ani adresów specjalnych.
/// Prywatnych przeskoków trasy nie zgłaszamy z adresem (adres LAN nie wychodzi z telefonu).
/// Bez przekierowań HTTP, prędkość tylko z hostów z listy.

/// Czy adres IPv4 jest publiczny (to samo co FW: RFC1918, CGNAT, loopback, link-local,
/// multicast, zarezerwowane, dokumentacyjne i benchmark – odrzucone).
bool isPublicIpv4(InternetAddress a) {
  if (a.type != InternetAddressType.IPv4) return false;
  final b = a.rawAddress;
  final o0 = b[0], o1 = b[1], o2 = b[2];
  if (o0 == 0 || o0 == 10 || o0 == 127) return false;
  if (o0 == 100 && o1 >= 64 && o1 <= 127) return false; // CGNAT
  if (o0 == 169 && o1 == 254) return false;
  if (o0 == 172 && o1 >= 16 && o1 <= 31) return false;
  if (o0 == 192 && o1 == 168) return false;
  if (o0 == 192 && o1 == 0 && (o2 == 0 || o2 == 2)) return false;
  if (o0 == 198 && (o1 == 18 || o1 == 19)) return false; // benchmark
  if (o0 == 198 && o1 == 51 && o2 == 100) return false;
  if (o0 == 203 && o1 == 0 && o2 == 113) return false;
  if (o0 >= 224) return false; // multicast + zarezerwowane + broadcast
  return true;
}

/// Hosty, z których wolno pobrać plik do pomiaru prędkości (BE podaje URL, telefon sprawdza).
const speedHosts = {'speed.cloudflare.com', 'api.sensmos.com'};
const _maxSpeedBytes = 25 * 1000 * 1000;

class ProbeJob {
  final String id, kind, host;
  final int count, port, timeoutMs, maxHops, bytes, intervalMs;
  final String url;
  ProbeJob.fromJson(Map<String, dynamic> j)
      : id = '${j['id'] ?? ''}',
        kind = '${j['kind'] ?? ''}',
        host = '${j['host'] ?? ''}',
        count = ((j['count'] as num?)?.toInt() ?? 5).clamp(1, 10),
        port = ((j['port'] as num?)?.toInt() ?? 443).clamp(1, 65535),
        timeoutMs = ((j['timeout_ms'] as num?)?.toInt() ?? 3000).clamp(500, 10000),
        maxHops = ((j['max_hops'] as num?)?.toInt() ?? 20).clamp(1, 30),
        bytes = ((j['bytes'] as num?)?.toInt() ?? 10000000).clamp(100000, _maxSpeedBytes),
        intervalMs = ((j['interval_ms'] as num?)?.toInt() ?? 1000).clamp(200, 2000),
        url = '${j['url'] ?? ''}';
}

/// Wynik jednego zadania. Pola jak w CnResult FW, żeby BE zapisał je tym samym kodem.
Map<String, dynamic> _res(ProbeJob j, bool ok, [Map<String, dynamic> extra = const {}]) =>
    {'id': j.id, 'kind': j.kind, 'ok': ok, ...extra};

class ProbeRunner {
  /// Ścieżka do systemowego ping (Android ma go w /system/bin, bez roota).
  final String pingBin;
  ProbeRunner({this.pingBin = '/system/bin/ping'});

  /// Rozwiązuje host do JEDNEGO publicznego IPv4 albo null (wtedy zadanie odrzucone).
  Future<InternetAddress?> _publicTarget(String host) async {
    if (host.isEmpty || host.length > 253) return null;
    try {
      final direct = InternetAddress.tryParse(host);
      final list = direct != null
          ? [direct]
          : await InternetAddress.lookup(host, type: InternetAddressType.IPv4)
              .timeout(const Duration(seconds: 5));
      for (final a in list) {
        if (isPublicIpv4(a)) return a;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>> run(ProbeJob j) async {
    try {
      switch (j.kind) {
        case 'icmp':
          return await _icmp(j);
        case 'tcp':
          return await _tcp(j);
        case 'dns':
          return await _dns(j);
        case 'trace':
          return await _trace(j);
        case 'speed':
          return await _speed(j);
      }
      return _res(j, false, {'err': 'kind'});
    } catch (e) {
      return _res(j, false, {'err': 'exc'});
    }
  }

  // ── ICMP przez systemowy ping ────────────────────────────────
  static final _rttLine = RegExp(r'= ([\d.]+)/([\d.]+)/([\d.]+)(?:/([\d.]+))? ms');
  static final _lossLine = RegExp(r'(\d+) packets transmitted, (\d+) (?:packets )?received');

  /// Parsuje wyjście `ping` (toybox/iputils): straty, średni RTT i mdev jako jitter.
  static Map<String, dynamic>? parsePing(String out) {
    final l = _lossLine.firstMatch(out);
    if (l == null) return null;
    final sent = int.parse(l.group(1)!), recv = int.parse(l.group(2)!);
    final r = _rttLine.firstMatch(out);
    return {
      'samples': sent,
      'loss_pct': sent == 0 ? 100.0 : (sent - recv) * 100.0 / sent,
      if (r != null) 'rtt_ms': double.parse(r.group(2)!),
      if (r?.group(4) != null) 'jitter_ms': double.parse(r!.group(4)!),
    };
  }

  Future<String> _ping(List<String> args, Duration limit) async {
    final r = await Process.run(pingBin, args).timeout(limit);
    return '${r.stdout}';
  }

  Future<Map<String, dynamic>> _icmp(ProbeJob j) async {
    final ip = await _publicTarget(j.host);
    if (ip == null) return _res(j, false, {'err': 'target'});
    final w = (j.timeoutMs / 1000).ceil();
    final iv = (j.intervalMs / 1000).toStringAsFixed(1);
    final out = await _ping(['-n', '-c', '${j.count}', '-i', iv, '-W', '$w', ip.address],
        Duration(seconds: j.count * (w + 2) + 5));
    final p = parsePing(out);
    if (p == null) return _res(j, false, {'err': 'ping', 'resolved_ip': ip.address});
    return _res(j, p.containsKey('rtt_ms'), {...p, 'resolved_ip': ip.address});
  }

  // ── TCP connect = czysty 1 RTT (jak cn_probe_tcp) ────────────
  Future<Map<String, dynamic>> _tcp(ProbeJob j) async {
    final ip = await _publicTarget(j.host);
    if (ip == null) return _res(j, false, {'err': 'target'});
    final sw = Stopwatch()..start();
    try {
      final s = await Socket.connect(ip, j.port, timeout: Duration(milliseconds: j.timeoutMs));
      final ms = sw.elapsedMicroseconds / 1000.0;
      s.destroy();
      return _res(j, true, {'rtt_ms': ms, 'resolved_ip': ip.address});
    } catch (_) {
      return _res(j, false, {'err': 'connect', 'resolved_ip': ip.address});
    }
  }

  // ── DNS (resolver systemowy, tak jak widzi go dom) ───────────
  Future<Map<String, dynamic>> _dns(ProbeJob j) async {
    final sw = Stopwatch()..start();
    try {
      final l = await InternetAddress.lookup(j.host, type: InternetAddressType.IPv4)
          .timeout(Duration(milliseconds: j.timeoutMs));
      final ms = sw.elapsedMicroseconds / 1000.0;
      final pub = l.where(isPublicIpv4).toList();
      return _res(j, pub.isNotEmpty, {
        'rtt_ms': ms,
        if (pub.isNotEmpty) 'resolved_ip': pub.first.address,
      });
    } catch (_) {
      return _res(j, false, {'err': 'resolve'});
    }
  }

  // ── Trasa: ping z rosnącym TTL ────────────────────────────────
  static final _fromLine = RegExp(r'[Ff]rom (\d{1,3}(?:\.\d{1,3}){3})');

  /// Adres routera, który odpowiedział „Time to live exceeded" (albo cel), z wyjścia ping.
  static String? parseHop(String out) => _fromLine.firstMatch(out)?.group(1);

  Future<Map<String, dynamic>> _trace(ProbeJob j) async {
    final ip = await _publicTarget(j.host);
    if (ip == null) return _res(j, false, {'err': 'target'});
    final hops = <Map<String, dynamic>>[];
    var reached = false;
    var silent = 0;
    for (var ttl = 1; ttl <= j.maxHops; ttl++) {
      final out = await _ping(['-n', '-c', '1', '-W', '1', '-t', '$ttl', ip.address],
          const Duration(seconds: 4));
      final p = parsePing(out);
      if (p != null && p.containsKey('rtt_ms')) {
        hops.add({'ttl': ttl, 'ip': ip.address, 'rtt_ms': p['rtt_ms']});
        reached = true;
        break;
      }
      final h = parseHop(out);
      final hop = h == null ? null : InternetAddress.tryParse(h);
      if (hop == null) {
        hops.add({'ttl': ttl, 'ip': null});
        if (++silent >= 5) break; // 5 cichych z rzędu = dalej nic nie zobaczymy
        continue;
      }
      silent = 0;
      if (!isPublicIpv4(hop)) {
        // Router domowy / CGNAT: tylko znacznik, adres zostaje w telefonie.
        hops.add({'ttl': ttl, 'ip': null, 'private': true});
        continue;
      }
      // ping z TTL nie podaje czasu przeskoku – mierzymy go osobnym pingiem do routera.
      final hp = parsePing(await _ping(['-n', '-c', '2', '-i', '0.2', '-W', '1', hop.address],
          const Duration(seconds: 5)));
      hops.add({'ttl': ttl, 'ip': hop.address, if (hp?['rtt_ms'] != null) 'rtt_ms': hp!['rtt_ms']});
    }
    return _res(j, reached, {'resolved_ip': ip.address, 'hops': hops, 'hop_rtt_src': 'ping'});
  }

  // ── Prędkość pobierania (rzadko, tylko z listy hostów) ───────
  Future<Map<String, dynamic>> _speed(ProbeJob j) async {
    final u = Uri.tryParse(j.url);
    if (u == null || u.scheme != 'https' || !speedHosts.contains(u.host)) {
      return _res(j, false, {'err': 'url'});
    }
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    var got = 0;
    final sw = Stopwatch();
    try {
      final req = await c.getUrl(u);
      req.followRedirects = false;
      final resp = await req.close().timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return _res(j, false, {'err': 'http', 'status_code': resp.statusCode});
      sw.start();
      final done = Completer<void>();
      late StreamSubscription<List<int>> sub;
      sub = resp.listen((chunk) {
        got += chunk.length;
        if (got >= j.bytes || sw.elapsed.inSeconds >= 15) {
          sub.cancel();
          if (!done.isCompleted) done.complete();
        }
      }, onDone: () { if (!done.isCompleted) done.complete(); },
         onError: (_) { if (!done.isCompleted) done.complete(); });
      await done.future.timeout(const Duration(seconds: 20), onTimeout: () => sub.cancel());
      final s = sw.elapsedMicroseconds / 1e6;
      if (got < 100000 || s <= 0) return _res(j, false, {'err': 'short', 'bytes': got});
      return _res(j, true, {'bytes': got, 'ms': s * 1000, 'mbps': got * 8 / s / 1e6});
    } catch (_) {
      return _res(j, false, {'err': 'http', 'bytes': got});
    } finally {
      c.close(force: true);
    }
  }
}
