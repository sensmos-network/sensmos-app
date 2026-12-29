import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensmos_app/screens/net/net_check_screen.dart';
import 'package:sensmos_app/services/app_modules.dart';
import 'package:sensmos_app/services/net_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

NetCheckResult r({
  String transport = 'wifi', bool? routerOk = true, double? routerMs = 3, double? routerLoss = 0,
  bool netOk = true, double? netMs = 20, double? netLoss = 0, bool dnsOk = true, double? mbps = 80,
  IspStatus? isp,
}) =>
    NetCheckResult(
      at: DateTime.utc(2026, 12, 29, 18), transport: transport, routerOk: routerOk, routerMs: routerMs,
      routerLoss: routerLoss, netOk: netOk, netMs: netMs, netLoss: netLoss, dnsOk: dnsOk,
      dnsMs: 12, mbps: mbps, isp: isp,
    );

void main() {
  group('werdykt', () {
    test('wszystko dobrze', () => expect(r().verdict, NetVerdict.ok));
    test('brak sieci w telefonie', () =>
        expect(r(transport: 'none', routerOk: null, netOk: false).verdict, NetVerdict.noNetwork));
    test('Wi-Fi, router nie dał się sprawdzić, internetu brak = brak internetu (bez zgadywania „dom")', () =>
        expect(r(routerOk: null, netOk: false, netMs: null).verdict, NetVerdict.noInternet));
    test('router na pewno nie działa = dom', () =>
        expect(r(routerOk: false, netOk: false, netMs: null).verdict, NetVerdict.homeRouter));
    test('zmiana sieci w trakcie = brak werdyktu', () => expect(
        NetCheckResult(at: DateTime.utc(2026), transport: 'wifi', netOk: true, dnsOk: true, changed: true).verdict,
        NetVerdict.networkChanged));
    test('router odpowiada, internetu brak = za routerem', () =>
        expect(r(netOk: false, netMs: null).verdict, NetVerdict.noInternet));
    test('brak internetu + awaria u operatora z UpFromWhere', () => expect(
        r(netOk: false, netMs: null, isp: const IspStatus(asn: 5617, isp: 'Orange', outage: true)).verdict,
        NetVerdict.ispOutage));
    test('awaria zgłoszona, ale u mnie działa = ok', () => expect(
        r(isp: const IspStatus(asn: 5617, isp: 'Orange', outage: true)).verdict, NetVerdict.ok));
    test('DNS nie działa', () => expect(r(dnsOk: false, mbps: null).verdict, NetVerdict.dns));
    test('wolno, router wolny = Wi-Fi', () =>
        expect(r(routerMs: 80, netMs: 200, mbps: 2).verdict, NetVerdict.slowWifi));
    test('wolno, router szybki = łącze', () =>
        expect(r(netMs: 30, netLoss: 20, mbps: 50).verdict, NetVerdict.slowIsp));
    test('wolno na danych komórkowych to łącze, nie Wi-Fi', () => expect(
        r(transport: 'mobile', routerMs: 90, mbps: 1).verdict, NetVerdict.slowIsp));
    test('dane komórkowe bez internetu to nie router domowy', () => expect(
        r(transport: 'mobile', routerOk: null, netOk: false, netMs: null).verdict, NetVerdict.noInternet));
  });

  group('IspStatus z BE', () {
    test('pełna odpowiedź', () {
      final s = IspStatus.fromJson({
        'asn': 5617, 'isp_name': 'Orange Polska', 'outage': true, 'affected_homes': '10-24',
        'since': '2026-12-29T17:40:00Z', 'region': {'country': 'PL', 'subdivision': 'Mazowieckie'},
        'source': 'detector',
      })!;
      expect(s.isp, 'Orange Polska');
      expect(s.outage, true);
      expect(s.affected, '10-24');
      expect(s.region, 'Mazowieckie, PL');
      expect(s.since, DateTime.utc(2026, 12, 29, 17, 40));
    });
    test('detektor wyłączony = operator znany, awarii brak', () {
      final s = IspStatus.fromJson({'asn': 5617, 'isp_name': 'Orange', 'outage': true, 'source': 'none'})!;
      expect(s.outage, false);
      expect(s.isp, 'Orange');
    });
    test('śmieci = brak danych', () {
      expect(IspStatus.fromJson('x'), isNull);
      expect(IspStatus.fromJson({}), isNull);
    });
    test('sam ASN bez nazwy', () => expect(IspStatus.fromJson({'asn': 12741})!.isp, 'AS12741'));
  });

  test('wynik przechodzi przez JSON (historia)', () {
    final a = r(isp: const IspStatus(asn: 1, isp: 'X', outage: true, affected: '<5'));
    final b = NetCheckResult.fromJson(a.toJson())!;
    expect(b.toJson(), a.toJson());
    expect(b.verdict, a.verdict);
  });

  test('historia pusta bez zapisów', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await NetCheck.history(), isEmpty);
  });

  group('moduł Internet', () {
    test('nowa instalacja ma go domyślnie', () async {
      SharedPreferences.setMockInitialValues({});
      AppModules.enabled.value = {...AppModules.defaults};
      await AppModules.load();
      expect(AppModules.on(AppModules.net), true);
    });
    test('istniejący wybór dostaje go raz, potem wyłączenie zostaje', () async {
      SharedPreferences.setMockInitialValues({'app_modules': ['node', 'kom'], 'app_modules_chosen': true});
      await AppModules.load();
      expect(AppModules.enabled.value, {'node', 'kom', 'net'});
      await AppModules.save({'node', 'kom'});
      await AppModules.load();
      expect(AppModules.on(AppModules.net), false);
    });
  });

  testWidgets('ekran pokazuje ostatni wynik i awarię operatora z historii', (t) async {
    final last = r(netOk: false, netMs: null,
        isp: const IspStatus(asn: 5617, isp: 'Orange Polska', outage: true, affected: '10-24'));
    SharedPreferences.setMockInitialValues({
      'net_check_history': jsonEncode([last.toJson(), r().toJson()]),
    });
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: NetCheckScreen()));
    await t.pumpAndSettle();
    expect(find.text('Awaria u operatora'), findsOneWidget);
    expect(find.text('Orange Polska'), findsOneWidget);
    expect(find.text('Sprawdź mój internet'), findsOneWidget);
    expect(find.text('Ostatnie testy'), findsOneWidget);
    expect(find.textContaining('Sprawdź ponownie, żeby zobaczyć aktualny'), findsOneWidget);
  });

  group('router (ping -t 1)', () {
    test('TTL exceeded z adresu prywatnego = router', () => expect(
        NetCheck.routerHop('From 192.168.1.1 icmp_seq=1 Time to live exceeded\n'), '192.168.1.1'));
    test('odpowiedź echo od 1.1.1.1 (emulator) to nie router', () => expect(
        NetCheck.routerHop('64 bytes from 1.1.1.1: icmp_seq=1 ttl=57 time=300 ms\n'), isNull));
    test('TTL exceeded z adresu publicznego to nie router domowy', () => expect(
        NetCheck.routerHop('From 80.50.1.1 icmp_seq=1 Time to live exceeded\n'), isNull));
    test('router blokuje ping: brak czasu nie daje werdyktu wolne Wi-Fi', () => expect(
        r(routerMs: null, routerLoss: null, netMs: 200).verdict, NetVerdict.slowIsp));
  });

  group('przebieg bez internetu', () {
    // ping podmieniony: router 192.168.1.1 przedstawia się na TTL 1, reszta bez odpowiedzi.
    Future<NetCheckResult> run(List<ConnectivityResult> c, http.Client client,
            {List<ConnectivityResult>? later, Stream<List<ConnectivityResult>>? changes, String gw = '192.168.1.1'}) {
      var calls = 0;
      return NetCheck(
          ping: (a, _) async => a.contains('-t') ? 'From $gw icmp_seq=1 Time to live exceeded\n' : '',
          changes: () => changes ?? const Stream.empty(),
          connectivity: () async => (calls++ == 0 || later == null) ? c : later,
          client: client,
          tcp: (_, __) async => throw const SocketException('off'),
        ).run();
    }

    test('Wi-Fi bez internetu + awaria u domowego operatora = awaria u operatora', () async {
      SharedPreferences.setMockInitialValues({'net_check_home': jsonEncode({'gw': '192.168.1.1', 'asn': 5617, 'lat': 52.2, 'lon': 21.0})});
      final asked = <Map<String, String>>[];
      final res = await run([ConnectivityResult.wifi], MockClient((q) async {
        asked.add(q.url.queryParameters);
        return http.Response(jsonEncode({'asn': 5617, 'isp_name': 'Orange', 'outage': true,
          'affected_homes': '10-24', 'source': 'detector'}), 200);
      }));
      expect(asked, [{'asn': '5617', 'lat': '52.2', 'lon': '21.0'}]);
      expect(res.verdict, NetVerdict.ispOutage);
    });

    test('odpowiedź o innym operatorze (komórkowym) nie daje awarii domu', () async {
      SharedPreferences.setMockInitialValues({'net_check_home': jsonEncode({'gw': '192.168.1.1', 'asn': 5617})});
      final res = await run([ConnectivityResult.wifi], MockClient((q) async =>
          http.Response(jsonEncode({'asn': 12912, 'isp_name': 'T-Mobile', 'outage': true, 'source': 'detector'}), 200)));
      expect(res.isp, isNull);
      expect(res.verdict, NetVerdict.noInternet);
    });

    test('Wi-Fi przełączyło się na dane w trakcie = bez werdyktu i bez pytania o operatora', () async {
      SharedPreferences.setMockInitialValues({'net_check_home': jsonEncode({'gw': '192.168.1.1', 'asn': 5617})});
      var asked = 0;
      final res = await run([ConnectivityResult.wifi], MockClient((q) async {
        asked++;
        return http.Response('{}', 200);
      }), later: [ConnectivityResult.mobile]);
      expect(asked, 0);
      expect(res.verdict, NetVerdict.networkChanged);
    });

    test('inny router (inny dom) = bez pytania o operatora z poprzedniego domu', () async {
      SharedPreferences.setMockInitialValues({'net_check_home': jsonEncode({'gw': '192.168.1.1', 'asn': 5617})});
      var asked = 0;
      final res = await run([ConnectivityResult.wifi], MockClient((q) async { asked++; return http.Response('{}', 200); }),
          gw: '10.0.0.1');
      expect(asked, 0);
      expect(res.isp, isNull);
    });

    test('dom bez zapamiętanego routera = bez pytania o operatora', () async {
      SharedPreferences.setMockInitialValues({'net_check_home': jsonEncode({'gw': null, 'asn': 5617})});
      var asked = 0;
      await run([ConnectivityResult.wifi], MockClient((q) async { asked++; return http.Response('{}', 200); }));
      expect(asked, 0);
    });

    test('zmiana tam i z powrotem w trakcie (zdarzenie sieci) = bez werdyktu', () async {
      SharedPreferences.setMockInitialValues({});
      final res = await run([ConnectivityResult.mobile], MockClient((q) async => http.Response('{}', 200)),
          changes: Stream.fromIterable([[ConnectivityResult.wifi], [ConnectivityResult.mobile]]));
      expect(res.verdict, NetVerdict.networkChanged);
    });

    test('zły ASN nie idzie do BE', () async {
      var asked = 0;
      final s = await NetCheck(client: MockClient((q) async { asked++; return http.Response('{}', 200); }))
          .ispStatus(asn: 0);
      expect(s, isNull);
      expect(asked, 0);
    });
  });
}
