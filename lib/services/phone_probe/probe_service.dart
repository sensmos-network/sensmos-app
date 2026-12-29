import 'dart:convert';
import 'dart:io';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../../config.dart';
import '../wallet_service.dart';
import 'probe_runner.dart';

/// Telefon jako nod pomiarowy UpFromWhere (moduł „Pomiary sieci").
///
/// Jak działa: właściciel portfela raz podpisuje rejestrację telefonu (klucz Ed25519
/// generowany w telefonie, prywatny nie wychodzi z magazynu). Potem WorkManager co ~30 min,
/// TYLKO gdy telefon jest na Wi-Fi (sieć bez limitu) i się ładuje, pobiera z BE paczkę zadań,
/// wykonuje je (ProbeRunner) i odsyła wyniki podpisane kluczem telefonu.
///
/// Telefon to nie fizyczny nod: lokalizacji nie da się mu potwierdzić tak jak płytce, więc BE
/// liczy mu niższą wagę GALU (patrz PHONE-NODE-API.md). Telefon nie wpada do liczników nodów
/// ani na mapę nodów Sensmosa.
class PhoneProbe {
  static const task = 'sensmos.phoneProbe';
  static const _kOn = 'phone_probe_on';
  static const _kId = 'phone_probe_id';
  static const _kLastRun = 'phone_probe_last_run';
  static const _kLastSent = 'phone_probe_last_sent';
  static const _kTotal = 'phone_probe_total';
  static const _kLastErr = 'phone_probe_last_err';
  static const _kSeed = 'phone_probe_ed25519_seed';
  static const _storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static final _ed = Ed25519();

  /// Twardy limit jednego przebiegu: WorkManager daje ~10 min, zostawiamy zapas.
  static const runBudget = Duration(minutes: 7);

  // ── Stan do ekranu ───────────────────────────────────────────
  static Future<PhoneProbeStatus> status() async {
    final p = await SharedPreferences.getInstance();
    await p.reload(); // przebieg w tle pisze z innego izolatu
    return PhoneProbeStatus(
      on: p.getBool(_kOn) ?? false,
      phoneId: p.getString(_kId),
      lastRun: DateTime.tryParse(p.getString(_kLastRun) ?? ''),
      lastSent: p.getInt(_kLastSent) ?? 0,
      total: p.getInt(_kTotal) ?? 0,
      lastErr: p.getString(_kLastErr),
    );
  }

  // ── Klucz telefonu ───────────────────────────────────────────
  static Future<SimpleKeyPair> _keyPair() async {
    var seedHex = await _storage.read(key: _kSeed);
    if (seedHex == null || seedHex.length != 64) {
      final kp = await _ed.newKeyPair();
      seedHex = _hex(await kp.extractPrivateKeyBytes());
      await _storage.write(key: _kSeed, value: seedHex);
    }
    return _ed.newKeyPairFromSeed(_unhex(seedHex));
  }

  static Future<String> _pubHex(SimpleKeyPair kp) async =>
      _hex((await kp.extractPublicKey()).bytes);

  // ── Włączenie: rejestracja podpisem portfela + harmonogram ──
  /// Rzuca wyjątek z tekstem dla człowieka, gdy się nie uda (np. portfel zablokowany).
  static Future<void> enable(WalletService wallet, {({String lat, String lon})? cell}) async {
    if (!Platform.isAndroid) throw Exception('android_only'); // WorkManager w tle tylko na Androidzie
    final w = await wallet.load();
    if (w == null) throw Exception('no_wallet');
    // Stary klucz odłączony w /my (410) albo prefiks id8 nowego klucza zajęty przez inne
    // urządzenie (409 id8_taken): nowy klucz = nowy telefon, najwyżej 3 ponowienia.
    for (var attempt = 0;; attempt++) {
      try {
        await _register(wallet, w.address, cell);
        return;
      } on _Unregistered {
        if (attempt >= 3) rethrow;
        await forgetKey();
      } on _Id8Taken {
        if (attempt >= 3) throw Exception('id8_taken');
        await forgetKey();
      }
    }
  }

  /// Telefon odłączony przez właściciela: klucz i id idą do kosza, kolejne włączenie robi nowe.
  static Future<void> forgetKey() async {
    await _storage.delete(key: _kSeed);
    final p = await SharedPreferences.getInstance();
    await p.remove(_kId);
  }

  static Future<void> _register(WalletService wallet, String owner,
      ({String lat, String lon})? cell) async {
    final kp = await _keyPair();
    final pub = await _pubHex(kp);
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sig = await wallet.signMessage('sensmos:phonenode:register:$pub:$ts');
    final res = await http.post(
      Uri.parse('${Config.beUrl}/v1/phone/register'),
      headers: const {'Content-Type': 'application/json', 'X-App-Key': Config.appKey},
      body: jsonEncode({
        'owner': owner,
        'pubkey': pub,
        'ts': ts,
        'sig': sig,
        'platform': Platform.operatingSystem,
        'app': Config.appVersion,
        if (cell != null) 'cell': {'lat': cell.lat, 'lon': cell.lon},
      }),
    ).timeout(const Duration(seconds: 15));
    Map<String, dynamic> j = {};
    try { j = jsonDecode(res.body) as Map<String, dynamic>; } catch (_) {}
    if (res.statusCode == 410 && j['error'] == 'unregistered') throw _Unregistered();
    // BE zwraca to tylko dla NOWEGO klucza (ponowna rejestracja tego samego działa jak dotąd).
    if (res.statusCode == 409 && j['error'] == 'id8_taken') throw _Id8Taken();
    if (res.statusCode != 200 || j['phone_id'] == null) {
      throw Exception(switch (res.statusCode) {
        400 when j['error'] == 'no_wallet' => 'no_wallet',
        401 => 'bad_sig',       // zły podpis albo zegar telefonu rozjechany
        409 => 'other_owner',   // klucz telefonu przypisany do innego portfela
        429 => 'rate',          // limit rejestracji z jednego IP
        503 => 'disabled',
        _ => '${j['error'] ?? 'http_${res.statusCode}'}',
      });
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_kId, '${j['phone_id']}');
    await p.setBool(_kOn, true);
    await p.remove(_kLastErr);
    await schedule(intervalMin: ((j['interval_s'] as num?)?.toInt() ?? 1800) ~/ 60);
  }

  static Future<void> schedule({int intervalMin = 30}) async {
    await Workmanager().registerPeriodicTask(
      task, task,
      frequency: Duration(minutes: intervalMin.clamp(15, 240)),
      initialDelay: const Duration(minutes: 2),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(
        networkType: NetworkType.unmetered, // Wi-Fi (sieć bez limitu)
        requiresCharging: true,
        requiresBatteryNotLow: true,
      ),
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 15),
    );
  }

  /// Wyłączenie: harmonogram znika od razu, BE dostaje informację (najlepiej jak się da).
  static Future<void> disable({bool tellServer = true}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOn, false);
    await Workmanager().cancelByUniqueName(task);
    final id = p.getString(_kId);
    if (id != null && tellServer) {
      try { await _signedPost('/v1/phone/pause', id, {}); } catch (_) {}
    }
  }

  // ── Podpisane zapytania telefonu ─────────────────────────────
  static Future<http.Response> _signedPost(String path, String id, Map<String, dynamic> body) async {
    final kp = await _keyPair();
    final b = jsonEncode(body);
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final msg = 'sensmos:phone:$path:$id:$ts:${hash.sha256.convert(utf8.encode(b))}';
    final sig = await _ed.sign(utf8.encode(msg), keyPair: kp);
    return http.post(Uri.parse('${Config.beUrl}$path'),
        headers: {
          'Content-Type': 'application/json',
          'X-App-Key': Config.appKey,
          'X-Phone-Id': id,
          'X-Phone-Ts': '$ts',
          'X-Phone-Sig': _hex(sig.bytes),
        },
        body: b).timeout(const Duration(seconds: 20));
  }

  /// Saldo i liczniki telefonu z BE (do ekranu). null = brak sieci / niezarejestrowany.
  static Future<Map<String, dynamic>?> remoteStatus() async {
    final id = (await status()).phoneId;
    if (id == null) return null;
    try {
      final r = await _signedPost('/v1/phone/status', id, {});
      if (r.statusCode != 200) return null;
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Warunki z założeń: Wi-Fi i ładowanie. WorkManager pilnuje ich przed startem, sprawdzamy
  /// jeszcze raz (i przy „Zmierz teraz"), bo stan mógł się zmienić.
  static Future<String?> blocker() async {
    try {
      final c = await Connectivity().checkConnectivity();
      if (!c.contains(ConnectivityResult.wifi) && !c.contains(ConnectivityResult.ethernet)) return 'wifi';
    } catch (_) {}
    try {
      final s = await Battery().batteryState;
      if (s != BatteryState.charging && s != BatteryState.full) return 'charging';
    } catch (_) {}
    return null;
  }

  /// Jeden przebieg: assign → wykonanie → result. Zwraca liczbę wysłanych wyników.
  static Future<int> runOnce() async {
    final p = await SharedPreferences.getInstance();
    if (!(p.getBool(_kOn) ?? false)) return 0;
    final id = p.getString(_kId);
    if (id == null) return 0;
    final block = await blocker();
    if (block != null) {
      await p.setString(_kLastErr, block);
      return 0;
    }
    final started = DateTime.now();
    var bat = -1;
    try { bat = await Battery().batteryLevel; } catch (_) {}
    final a = await _signedPost('/v1/phone/assign', id, {
      'net': {'transport': 'wifi', 'charging': true, 'battery': bat},
      'app': Config.appVersion,
    });
    if (a.statusCode == 401 || a.statusCode == 410) {
      // 410 paused = pauza na serwerze (wznawia ponowne włączenie, czyli rejestracja);
      // inne 410/401 = telefon wyrejestrowany (np. „Odłącz” w /my). W obu razach przestajemy.
      var e = '';
      try { e = '${(jsonDecode(a.body) as Map)['error'] ?? ''}'; } catch (_) {}
      await disable(tellServer: false);
      if (e == 'unregistered') await forgetKey();
      await p.setString(_kLastErr, e == 'paused' ? 'paused' : 'revoked');
      return 0;
    }
    if (a.statusCode != 200) {
      await p.setString(_kLastErr, 'http_${a.statusCode}');
      return 0;
    }
    final aj = jsonDecode(a.body) as Map<String, dynamic>;
    final jobs = ((aj['jobs'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => ProbeJob.fromJson(m.cast<String, dynamic>()))
        .take(30)
        .toList();
    // Serwer przyjmuje wyniki paczki tylko w oknie run_within_s od przydziału.
    final within = Duration(seconds: ((aj['run_within_s'] as num?)?.toInt() ?? 300).clamp(30, 900));
    final limit = within < runBudget ? within : runBudget;
    final runner = ProbeRunner();
    final results = <Map<String, dynamic>>[];
    for (final j in jobs) {
      if (DateTime.now().difference(started) > limit) break;
      results.add(await runner.run(j));
    }
    if (results.isNotEmpty) {
      final r = await _signedPost('/v1/phone/result', id, {'results': results});
      if (r.statusCode == 410) {
        await disable(tellServer: false);
        await forgetKey();
        await p.setString(_kLastErr, 'revoked');
        return 0;
      }
      if (r.statusCode != 200) {
        await p.setString(_kLastErr, 'result_${r.statusCode}');
        return 0;
      }
    }
    await p.setString(_kLastRun, DateTime.now().toIso8601String());
    await p.setInt(_kLastSent, results.length);
    await p.setInt(_kTotal, (p.getInt(_kTotal) ?? 0) + results.length);
    await p.remove(_kLastErr);
    return results.length;
  }

  static String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  static List<int> _unhex(String s) =>
      [for (var i = 0; i + 1 < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)];
}

class _Unregistered implements Exception {}
class _Id8Taken implements Exception {}

class PhoneProbeStatus {
  final bool on;
  final String? phoneId;
  final DateTime? lastRun;
  final int lastSent, total;
  final String? lastErr;
  const PhoneProbeStatus({required this.on, this.phoneId, this.lastRun,
      this.lastSent = 0, this.total = 0, this.lastErr});
}

/// Punkt wejścia WorkManagera (osobny izolat, bez UI). Musi być top-level.
@pragma('vm:entry-point')
void phoneProbeDispatcher() {
  Workmanager().executeTask((name, _) async {
    if (name != PhoneProbe.task) return true;
    try {
      await Config.initVersion();
      await PhoneProbe.runOnce();
    } catch (_) {
      // Błąd sieci itp.: następny przebieg za interwał, bez ponawiania w pętli.
    }
    return true;
  });
}
