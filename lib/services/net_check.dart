import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'phone_probe/probe_runner.dart';

/// „Sprawdź mój internet": test na żądanie z telefonu, bez noda i bez portfela.
///
/// Kroki: router (pierwszy przeskok), internet (ping + TCP do 1.1.1.1), DNS, krótka prędkość
/// z Cloudflare, a na koniec pytanie do UpFromWhere, czy u operatora trwa awaria.
/// Adres routera zostaje w telefonie; do BE idzie tylko zwykłe zapytanie GET (BE widzi IP,
/// jak przy każdej stronie), bez identyfikatorów urządzenia.

enum NetVerdict {
  /// Telefon nie ma żadnej sieci (ani Wi-Fi, ani komórkowej).
  noNetwork,
  /// Wi-Fi jest, ale router nie odpowiada i internetu brak: problem w domu (router / Wi-Fi).
  homeRouter,
  /// Router odpowiada, internetu brak: problem za routerem (modem, łącze, operator).
  noInternet,
  /// Internetu brak, a UpFromWhere widzi awarię u operatora w okolicy.
  ispOutage,
  /// Internet jest, ale nazwy (DNS) się nie rozwiązują.
  dns,
  /// Internet działa słabo, a wolny jest już router: Wi-Fi w domu.
  slowWifi,
  /// Internet działa słabo, router szybki: łącze / operator.
  slowIsp,
  /// Wszystko działa.
  ok,
  /// Telefon zmienił sieć w trakcie testu (np. Wi-Fi → dane komórkowe): wynik niemiarodajny.
  networkChanged,
}

/// Odpowiedź GET /v1/isp/me/status (UpFromWhere). Brak danych = null.
class IspStatus {
  final int? asn;
  final String isp;
  final bool outage;
  /// Kubełek liczby domów: '<5', '5-9', '10-24', '25+' (BE nie podaje dokładnych liczb).
  final String? affected;
  final DateTime? since;
  final String? region;
  const IspStatus({this.asn, this.isp = '', this.outage = false, this.affected, this.since, this.region});

  static IspStatus? fromJson(Object? j) {
    if (j is! Map) return null;
    // source "none" (detektor awarii wyłączony): operator znany, awarii nie znamy.
    final isp = '${j['isp_name'] ?? ''}'.trim();
    final asn = (j['asn'] as num?)?.toInt();
    if (isp.isEmpty && asn == null) return null;
    final reg = j['region'];
    return IspStatus(
      asn: asn,
      isp: isp.isEmpty ? 'AS$asn' : (isp.length > 60 ? isp.substring(0, 60) : isp),
      outage: j['outage'] == true && j['source'] != 'none',
      affected: j['affected_homes'] == null ? null : '${j['affected_homes']}',
      since: DateTime.tryParse('${j['since'] ?? ''}'),
      region: reg is Map
          ? [reg['subdivision'] ?? reg['region'], reg['country']].where((e) => e != null && '$e'.isNotEmpty).join(', ')
          : (reg == null ? null : '$reg'),
    );
  }

  Map<String, dynamic> toJson() => {
        'asn': asn, 'isp_name': isp, 'outage': outage, 'affected_homes': affected,
        'since': since?.toIso8601String(), 'region': region,
      };
}

class NetCheckResult {
  final DateTime at;
  /// 'wifi' | 'mobile' | 'ethernet' | 'none'
  final String transport;
  /// null = router nie przedstawił się (część routerów nie odpowiada na TTL), nie błąd.
  final bool? routerOk;
  final double? routerMs;
  final double? routerLoss;
  final bool netOk;
  final double? netMs;
  final double? netLoss;
  final bool dnsOk;
  final double? dnsMs;
  final double? mbps;
  final IspStatus? isp;
  /// Sieć zmieniła się w trakcie testu.
  final bool changed;

  const NetCheckResult({
    required this.at, required this.transport, this.routerOk, this.routerMs, this.routerLoss,
    required this.netOk, this.netMs, this.netLoss, required this.dnsOk, this.dnsMs, this.mbps, this.isp,
    this.changed = false,
  });

  NetVerdict get verdict => NetCheck.verdict(this);

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(), 'transport': transport, 'router_ok': routerOk,
        'router_ms': routerMs, 'router_loss': routerLoss, 'net_ok': netOk, 'net_ms': netMs,
        'net_loss': netLoss, 'dns_ok': dnsOk, 'dns_ms': dnsMs, 'mbps': mbps, 'isp': isp?.toJson(),
        if (changed) 'changed': true,
      };

  static NetCheckResult? fromJson(Object? j) {
    if (j is! Map) return null;
    double? d(Object? v) => (v as num?)?.toDouble();
    final at = DateTime.tryParse('${j['at'] ?? ''}');
    if (at == null) return null;
    return NetCheckResult(
      at: at, transport: '${j['transport'] ?? 'none'}', routerOk: j['router_ok'] as bool?,
      routerMs: d(j['router_ms']), routerLoss: d(j['router_loss']), netOk: j['net_ok'] == true,
      netMs: d(j['net_ms']), netLoss: d(j['net_loss']), dnsOk: j['dns_ok'] == true,
      dnsMs: d(j['dns_ms']), mbps: d(j['mbps']), isp: IspStatus.fromJson(j['isp']),
      changed: j['changed'] == true,
    );
  }
}

class NetCheck {
  /// Progi „słabego" internetu.
  static const slowLossPct = 10.0;
  static const slowRttMs = 150.0;
  static const slowMbps = 3.0;
  /// Router w domu odpowiada zwykle w kilka ms; powyżej tego Wi-Fi jest wąskim gardłem.
  static const slowRouterMs = 40.0;

  /// Werdykt z wyników pomiaru (czysta funkcja, testowana).
  static NetVerdict verdict(NetCheckResult r) {
    if (r.changed) return NetVerdict.networkChanged;
    if (r.transport == 'none' && !r.netOk) return NetVerdict.noNetwork;
    if (!r.netOk) {
      if (r.isp?.outage == true) return NetVerdict.ispOutage;
      // „Problem w domu" tylko, gdy wiemy, że router nie działa. Router, który się nie
      // przedstawia (null), to brak wiedzy, a nie dowód awarii: wtedy noInternet z poradą ogólną.
      if (r.transport == 'wifi' && r.routerOk == false) return NetVerdict.homeRouter;
      return NetVerdict.noInternet;
    }
    if (!r.dnsOk) return NetVerdict.dns;
    final slow = (r.netLoss ?? 0) >= slowLossPct ||
        (r.netMs ?? 0) >= slowRttMs ||
        (r.mbps != null && r.mbps! < slowMbps);
    if (!slow) return NetVerdict.ok;
    final routerSlow = r.transport == 'wifi' &&
        ((r.routerMs ?? 0) >= slowRouterMs || (r.routerLoss ?? 0) >= slowLossPct);
    return routerSlow ? NetVerdict.slowWifi : NetVerdict.slowIsp;
  }

  final ProbeRunner _runner;
  final Future<List<ConnectivityResult>> Function() _connectivity;
  final http.Client? _client;
  /// Połączenie TCP (do testów podmieniane); rzuca, gdy się nie udało.
  final Future<void> Function(String host, int port) _tcp;
  /// Zdarzenia zmiany sieci (Android); łapią też szybkie przełączenia między krokami.
  final Stream<List<ConnectivityResult>> Function() _changes;
  /// Podmiana pinga w testach (args, limit) → wyjście.
  final Future<String> Function(List<String> args, Duration limit)? _pingOverride;
  NetCheck({ProbeRunner? runner, Future<List<ConnectivityResult>> Function()? connectivity, http.Client? client,
      Future<void> Function(String host, int port)? tcp,
      Stream<List<ConnectivityResult>> Function()? changes,
      Future<String> Function(List<String> args, Duration limit)? ping})
      : _runner = runner ?? ProbeRunner(),
        _connectivity = connectivity ?? (() => Connectivity().checkConnectivity()),
        _client = client,
        _tcp = tcp ?? _tcpConnect,
        _changes = changes ?? (() => Connectivity().onConnectivityChanged),
        _pingOverride = ping;

  static Future<void> _tcpConnect(String host, int port) async {
    final s = await Socket.connect(host, port, timeout: const Duration(seconds: 4));
    s.destroy();
  }

  static const _target = '1.1.1.1';
  static const _historyKey = 'net_check_history';
  static const _homeKey = 'net_check_home';

  /// ASN 1..4294967295 (BE odrzuca inne z 400 bad_asn, liczonym do limitu).
  static bool validAsn(int? a) => a != null && a > 0 && a <= 4294967295;

  /// Adres routera z odpowiedzi `ping -t 1`: tylko „Time to live exceeded" z adresu prywatnego.
  /// Odpowiedź echo od samego celu (emulator, sieci, które nie zmniejszają TTL) routerem nie jest.
  static String? routerHop(String out, {String target = _target}) {
    if (!RegExp(r'exceeded', caseSensitive: false).hasMatch(out)) return null;
    final h = ProbeRunner.parseHop(out);
    final ip = h == null ? null : InternetAddress.tryParse(h);
    if (ip == null || ip.address == target || isPublicIpv4(ip)) return null;
    return ip.address;
  }

  /// ping z twardym limitem: po czasie proces jest zabijany, a nie zostawiany w tle.
  Future<String> _ping(List<String> args, Duration limit) async {
    final po = _pingOverride;
    if (po != null) return po(args, limit);
    Process? pr;
    try {
      pr = await Process.start(_runner.pingBin, args);
      final out = pr.stdout.transform(const SystemEncoding().decoder).join();
      pr.stderr.drain<void>();
      await pr.exitCode.timeout(limit);
      return await out.timeout(const Duration(seconds: 1), onTimeout: () => '');
    } catch (_) {
      pr?.kill(ProcessSignal.sigkill);
      return '';
    }
  }

  static String _kind(List<ConnectivityResult> c) {
    if (c.contains(ConnectivityResult.wifi)) return 'wifi';
    if (c.contains(ConnectivityResult.ethernet)) return 'ethernet';
    if (c.contains(ConnectivityResult.mobile)) return 'mobile';
    if (c.contains(ConnectivityResult.vpn)) return 'mobile';
    return 'none';
  }

  Future<String> _transport() async {
    try {
      final c = await _connectivity().timeout(const Duration(seconds: 3));
      return _kind(c);
    } catch (_) {
      return 'wifi';
    }
  }

  /// Pełny test; [onStep] dostaje numer kroku 0..4 (do paska postępu).
  Future<NetCheckResult> run({void Function(int step)? onStep}) async {
    final transport = await _transport();
    onStep?.call(0);
    var changed = false;
    // Zmiana sieci w dowolnej chwili testu (też tam i z powrotem: dane → Wi-Fi → dane).
    StreamSubscription<List<ConnectivityResult>>? sub;
    try {
      sub = _changes().listen((c) { if (_kind(c) != transport) changed = true; }, onError: (_) {});
    } catch (_) {}
    Future<void> check() async { if (await _transport() != transport) changed = true; }
    try {

    // 1. Router = pierwszy przeskok w stronę 1.1.1.1 (odpowiedź „Time to live exceeded").
    bool? routerOk;
    double? routerMs, routerLoss;
    final hop = routerHop(
        await _ping(['-n', '-c', '1', '-W', '1', '-t', '1', _target], const Duration(seconds: 4)));
    if (hop != null) {
      final p = ProbeRunner.parsePing(await _ping(
          ['-n', '-c', '4', '-i', '0.2', '-W', '1', hop], const Duration(seconds: 6)));
      // Router się przedstawił (odesłał „TTL exceeded"), więc żyje, nawet gdy nie odpowiada
      // na zwykły ping. Czas i straty liczą się tylko, gdy na ping odpowiada; router, który
      // ping blokuje (100% strat), nie może dawać werdyktu „wolne Wi-Fi".
      routerOk = true;
      if (p?['rtt_ms'] != null) {
        routerMs = (p!['rtt_ms'] as num).toDouble();
        routerLoss = (p['loss_pct'] as num?)?.toDouble();
      }
    }
    await check();
    onStep?.call(1);

    // 2. Internet: ping, a gdy sieć tnie ICMP, połączenie TCP 443.
    final p = ProbeRunner.parsePing(await _ping(
        ['-n', '-c', '5', '-i', '0.3', '-W', '2', _target], const Duration(seconds: 10)));
    double? netMs = (p?['rtt_ms'] as num?)?.toDouble();
    double? netLoss = (p?['loss_pct'] as num?)?.toDouble();
    var netOk = netMs != null;
    if (!netOk) {
      final sw = Stopwatch()..start();
      try {
        await _tcp(_target, 443).timeout(const Duration(seconds: 5));
        netOk = true;
        netMs = sw.elapsedMicroseconds / 1000.0;
        netLoss = null;
      } catch (_) {}
    }
    if (netOk && routerOk == null && transport == 'wifi') routerOk = true;
    await check();
    onStep?.call(2);

    // 3. DNS przez resolver telefonu (ten sam, którego używa dom).
    var dnsOk = false;
    double? dnsMs;
    if (netOk) {
      final sw = Stopwatch()..start();
      try {
        final l = await InternetAddress.lookup('sensmos.com', type: InternetAddressType.IPv4)
            .timeout(const Duration(seconds: 5));
        dnsOk = l.isNotEmpty;
        dnsMs = sw.elapsedMicroseconds / 1000.0;
      } catch (_) {}
    }
    await check();
    onStep?.call(3);

    // 4. Prędkość: krótko, na danych komórkowych mniej (pakiet danych).
    double? mbps;
    if (netOk && dnsOk && !changed) {
      final bytes = transport == 'mobile' ? 3000000 : 15000000;
      try {
        final r = await _runner.run(ProbeJob.fromJson({
          'id': 'nc', 'kind': 'speed', 'bytes': bytes,
          'url': 'https://speed.cloudflare.com/__down?bytes=$bytes',
        })).timeout(const Duration(seconds: 30));
        if (r['ok'] == true) mbps = (r['mbps'] as num?)?.toDouble();
      } catch (_) {}
    }
    // Sieć zmieniła się w trakcie (Android przełącza Wi-Fi bez internetu na dane komórkowe):
    // pomiary dotyczą dwóch różnych sieci, więc nie dajemy werdyktu o żadnej z nich.
    await check();
    onStep?.call(4);

    // 5. Czy u operatora jest awaria (UpFromWhere). Brak odpowiedzi = brak danych.
    // Gdy domowy internet nie działa, Android często idzie przez dane komórkowe; wtedy pytamy
    // o operatora domowego (zapamiętany ASN z ostatniego udanego testu na Wi-Fi) i bierzemy
    // odpowiedź tylko, jeśli dotyczy właśnie jego, a nie operatora komórkowego.
    // Dom = zapamiętany router (adres zostaje w telefonie) + ASN + okolica z ostatniego
    // udanego testu na Wi-Fi. Inne Wi-Fi (inny router) nie dostaje cudzego operatora.
    final home = await _home();
    // Ten sam dom tylko, gdy oba routery się przedstawiły i to ten sam adres. Brak adresu
    // (router nie odpowiada na TTL) = nie wiemy, więc bez cudzego operatora.
    final sameHome = home != null && home.gw != null && hop != null && home.gw == hop;
    IspStatus? isp;
    if (changed) {
      // bez pytania o operatora: nie wiadomo, której sieci by dotyczyło
    } else if (netOk && dnsOk) {
      isp = await ispStatus();
      if (transport == 'wifi' && validAsn(isp?.asn)) await _setHome(hop, isp!.asn!);
    } else if (!netOk && transport == 'wifi' && sameHome && validAsn(home.asn)) {
      final s = await ispStatus(asn: home.asn, lat: home.lat, lon: home.lon,
          limit: const Duration(seconds: 4));
      if (s != null && s.asn == home.asn) isp = s;
    } else if (!netOk && transport == 'mobile') {
      isp = await ispStatus(limit: const Duration(seconds: 4));
    }

    final res = NetCheckResult(
      at: DateTime.now(), transport: transport, routerOk: routerOk, routerMs: routerMs,
      routerLoss: routerLoss, netOk: netOk, netMs: netMs, netLoss: netLoss, dnsOk: dnsOk,
      dnsMs: dnsMs, mbps: mbps, isp: isp, changed: changed,
    );
    await _save(res);
    return res;
    } finally {
      await sub?.cancel();
    }
  }

  /// [asn] = pytanie o konkretnego operatora (dom), gdy telefon wyszedł przez dane komórkowe.
  /// [lat]/[lon] = okolica domu (0,1°), bez niej BE nie wskaże awarii dla ASN z zapytania.
  Future<IspStatus?> ispStatus({int? asn, double? lat, double? lon,
      Duration limit = const Duration(seconds: 6)}) async {
    if (asn != null && !validAsn(asn)) return null;
    final c = _client ?? http.Client();
    try {
      final q = <String, String>{
        if (asn != null) 'asn': '$asn',
        if (asn != null && lat != null && lon != null) ...{
          'lat': lat.toStringAsFixed(1), 'lon': lon.toStringAsFixed(1)},
      };
      final u = Uri.parse('${Config.beUrl}/v1/isp/me/status')
          .replace(queryParameters: q.isEmpty ? null : q);
      final r = await c.get(u, headers: {'Accept': 'application/json'}).timeout(limit);
      if (r.statusCode != 200) return null;
      return IspStatus.fromJson(jsonDecode(r.body));
    } catch (_) {
      return null;
    } finally {
      if (_client == null) c.close();
    }
  }

  static Future<({String? gw, int asn, double? lat, double? lon})?> _home() async {
    try {
      final j = jsonDecode((await SharedPreferences.getInstance()).getString(_homeKey) ?? 'null');
      if (j is! Map || j['asn'] is! int) return null;
      return (gw: j['gw'] as String?, asn: j['asn'] as int,
          lat: (j['lat'] as num?)?.toDouble(), lon: (j['lon'] as num?)?.toDouble());
    } catch (_) {
      return null;
    }
  }

  /// Położenie tylko, gdy zgoda na lokalizację już jest (ostatnie znane, bez nowego pytania),
  /// zaokrąglone do 0,1° (~10 km) zanim trafi do pamięci.
  Future<void> _setHome(String? gw, int asn) async {
    double? lat, lon;
    try {
      final p = await Geolocator.checkPermission();
      if (p == LocationPermission.always || p == LocationPermission.whileInUse) {
        final pos = await Geolocator.getLastKnownPosition().timeout(const Duration(seconds: 2));
        if (pos != null) {
          lat = (pos.latitude * 10).round() / 10;
          lon = (pos.longitude * 10).round() / 10;
        }
      }
    } catch (_) {}
    try {
      final p = await SharedPreferences.getInstance();
      final old = await _home();
      // Ten sam dom bez nowego położenia: zostaw stare.
      if (lat == null && old != null && old.asn == asn && old.gw == gw) {
        lat = old.lat;
        lon = old.lon;
      }
      await p.setString(_homeKey, jsonEncode({'gw': gw, 'asn': asn, 'lat': lat, 'lon': lon}));
    } catch (_) {}
  }

  // ── Historia (10 ostatnich, tylko w telefonie) ─────────────────
  static Future<List<NetCheckResult>> history() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = jsonDecode(p.getString(_historyKey) ?? '[]') as List;
      return l.map(NetCheckResult.fromJson).whereType<NetCheckResult>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(NetCheckResult r) async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = [r, ...await history()].take(10).map((e) => e.toJson()).toList();
      await p.setString(_historyKey, jsonEncode(l));
    } catch (_) {}
  }
}
