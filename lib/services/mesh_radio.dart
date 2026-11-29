import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../log.dart';
import 'mesh_proto.dart';

enum MeshKind { meshtastic, meshcore }

enum MeshLink { idle, connecting, ready, lost }

/// Tekst z kanału radia: kto (nazwa albo !id), co, na którym kanale.
class MeshIn {
  final int channel;
  final String from, text, key;
  MeshIn(this.channel, this.from, this.text, this.key);
}

/// Radio Meshtastic albo MeshCore podłączone do telefonu przez Bluetooth. Apka tylko czyta i pisze teksty
/// na kanałach; radio samo nadaje w swojej sieci (Sensmos nic nie nadaje w Meshtastic/MeshCore).
abstract class MeshRadio {
  final MeshKind kind;
  MeshRadio(this.kind);

  final link = ValueNotifier(MeshLink.idle);
  final channels = ValueNotifier<Map<int, String>>({});      // indeks → nazwa (pusta = domyślna)
  String name = '';
  String? remoteId;
  final _in = StreamController<MeshIn>.broadcast();
  Stream<MeshIn> get texts => _in.stream;

  BluetoothDevice? _dev;
  StreamSubscription? _connSub;
  Timer? _retry, _tick;
  int _retryN = 0, _gen = 0;
  bool _opening = false;

  Guid get service;
  int get textMax;

  Stream<List<ScanResult>> scan({Duration timeout = const Duration(seconds: 12)}) {
    final ctrl = StreamController<List<ScanResult>>.broadcast();
    FlutterBluePlus.startScan(withServices: [service], timeout: timeout).catchError((_) {});
    final sub = FlutterBluePlus.scanResults.listen((r) => ctrl.add(r.where((x) => x.advertisementData.serviceUuids.contains(service)).toList()));
    ctrl.onCancel = () { sub.cancel(); FlutterBluePlus.stopScan(); };
    return ctrl.stream;
  }

  Future<void> connect(String id) async {
    await close();
    remoteId = id;
    _retryN = 0;
    await _connect();
  }

  Future<void> _connect() async {
    final id = remoteId;
    if (id == null || _opening) return;
    final g = ++_gen;
    _opening = true;
    link.value = MeshLink.connecting;
    final d = BluetoothDevice.fromId(id);
    _dev = d;
    try {
      await d.connect(timeout: const Duration(seconds: 15), mtu: 512);
      if (g != _gen) return;
      _connSub?.cancel();
      _connSub = d.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected && !_opening && g == _gen) _lost();
      });
      // Meshtastic chroni charakterystyki parowaniem (PIN na ekranie radia albo 123456); MeshCore też może.
      if (Platform.isAndroid) {
        try { await d.createBond(timeout: 60); } catch (_) {}
      }
      final svc = (await d.discoverServices()).where((s) => s.uuid == service).firstOrNull;
      if (svc == null) throw Exception('mesh: brak usługi');
      await setup(svc);
      if (g != _gen) return;
      _retryN = 0;
      link.value = MeshLink.ready;
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 30), (_) => poll().catchError((_) {}));
    } catch (e) {
      Log.w('mesh', '${kind.name} connect: $e');
      if (g == _gen) {
        try { await d.disconnect(); } catch (_) {}
        _lost();
      }
    } finally {
      if (g == _gen) _opening = false;
    }
  }

  void _lost() {
    _tick?.cancel();
    if (remoteId == null) { link.value = MeshLink.idle; return; }
    link.value = MeshLink.lost;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: const [3, 10, 30, 60][_retryN.clamp(0, 3)]), _connect);
    _retryN++;
  }

  Future<void> close() async {
    _gen++;
    _opening = false;
    _retry?.cancel();
    _tick?.cancel();
    await _connSub?.cancel();
    _connSub = null;
    await teardown();
    final d = _dev;
    _dev = null;
    remoteId = null;
    link.value = MeshLink.idle;
    try { await d?.disconnect(); } catch (_) {}
  }

  @protected
  void emit(MeshIn m) { if (!_in.isClosed) _in.add(m); }

  @protected
  Future<void> setup(BluetoothService svc);
  @protected
  Future<void> teardown();
  /// Zapas, gdyby radio nie dało znać o nowej wiadomości.
  @protected
  Future<void> poll();
  Future<void> send(int channel, String text);
}

class MeshtasticRadio extends MeshRadio {
  MeshtasticRadio() : super(MeshKind.meshtastic);
  static final svc = Guid(Mt.service);
  @override
  Guid get service => svc;
  @override
  int get textMax => Mt.textMax;

  BluetoothCharacteristic? _to, _from;
  StreamSubscription? _numSub;
  int _myNum = 0;
  final _nodes = <int, String>{};
  final _seen = <int>{};
  bool _draining = false, _again = false;
  final _rnd = Random.secure();

  @override
  Future<void> setup(BluetoothService s) async {
    for (final c in s.characteristics) {
      final u = '${c.uuid}'.toLowerCase();
      if (u == Mt.toRadio) _to = c;
      if (u == Mt.fromRadio) _from = c;
      if (u == Mt.fromNum) {
        _numSub?.cancel();
        _numSub = c.onValueReceived.listen((_) => _drain());
        await c.setNotifyValue(true);
      }
    }
    if (_to == null || _from == null) throw Exception('meshtastic: brak charakterystyk');
    channels.value = {};
    await _to!.write(Mt.wantConfig(_rnd.nextInt(1 << 31) + 1));
    await _drain();
  }

  @override
  Future<void> teardown() async {
    await _numSub?.cancel();
    _numSub = null;
    _to = _from = null;
  }

  @override
  Future<void> poll() => _drain();

  // FromRadio czyta się do pustej odpowiedzi; FromNum mówi tylko, że jest coś nowego.
  Future<void> _drain() async {
    final f = _from;
    if (f == null) return;
    if (_draining) { _again = true; return; }
    _draining = true;
    try {
      do {
        _again = false;
        for (var i = 0; i < 400; i++) {
          final b = await f.read();
          if (b.isEmpty) break;
          _on(mtParse(b));
        }
      } while (_again);
    } catch (e) {
      Log.w('mesh', 'meshtastic read: $e');
    } finally {
      _draining = false;
    }
  }

  void _on(MtEvent? e) {
    switch (e) {
      case MtMyInfo(:final num):
        _myNum = num;
      case MtNode(:final num, :final long, :final short):
        final n = long.isNotEmpty ? long : short;
        if (n.isNotEmpty) _nodes[num] = n;
        if (num == _myNum && n.isNotEmpty) name = n;
      case MtChannel(:final index, :final role, name: final cn):
        if (role > 0) channels.value = {...channels.value, index: cn.isNotEmpty ? cn : (role == 1 ? 'Primary' : '#$index')};
      case MtText(:final from, :final to, :final channel, :final id, :final text):
        if (from == _myNum || to != Mt.broadcast) return;             // tylko kanały, bez wiadomości prywatnych
        if (!_seen.add(id ^ from)) return;
        if (_seen.length > 2000) _seen.clear();
        emit(MeshIn(channel, _nodes[from] ?? mtId(from), text, 'mt:${mtId(from)}:$id'));
      default:
    }
  }

  @override
  Future<void> send(int channel, String text) async {
    final t = _to;
    if (t == null || link.value != MeshLink.ready) throw Exception('offline');
    await t.write(Mt.text(meshClip(text, Mt.textMax), channel: channel, id: _rnd.nextInt(1 << 31) + 1));
  }
}

class MeshCoreRadio extends MeshRadio {
  MeshCoreRadio() : super(MeshKind.meshcore);
  static final svc = Guid(Mc.service);
  @override
  Guid get service => svc;
  @override
  int get textMax => Mc.textMax;

  BluetoothCharacteristic? _rx;
  StreamSubscription? _txSub;
  Completer<McEvent>? _wait;
  bool _syncing = false;
  final _seen = <String>{};

  @override
  Future<void> setup(BluetoothService s) async {
    BluetoothCharacteristic? tx;
    for (final c in s.characteristics) {
      final u = '${c.uuid}'.toLowerCase();
      if (u == Mc.rx) _rx = c;
      if (u == Mc.tx) tx = c;
    }
    if (_rx == null || tx == null) throw Exception('meshcore: brak charakterystyk');
    _txSub?.cancel();
    _txSub = tx.onValueReceived.listen(_onFrame);
    await tx.setNotifyValue(true);
    final self = await _ask(Mc.appStart('Sensmos'));
    if (self is McSelf) name = self.name;
    try { await _ask(Mc.setTime(DateTime.now().millisecondsSinceEpoch ~/ 1000)); } catch (_) {}
    final ch = <int, String>{};
    for (var i = 0; i < 8; i++) {
      try {
        final r = await _ask(Mc.getChannel(i));
        if (r is McChannel && r.name.isNotEmpty) ch[r.idx] = r.name;
        if (r is McErr) break;
      } catch (_) {
        break;
      }
    }
    channels.value = ch.isEmpty ? {0: 'Public'} : ch;
    unawaited(_sync());
  }

  @override
  Future<void> teardown() async {
    await _txSub?.cancel();
    _txSub = null;
    _rx = null;
    if (_wait != null && !_wait!.isCompleted) _wait!.completeError(Exception('offline'));
    _wait = null;
  }

  @override
  Future<void> poll() => _sync();

  // Jedna komenda naraz: odpowiedź to pierwsza ramka, która nie jest powiadomieniem (0x80+).
  Future<McEvent> _ask(Uint8List cmd) async {
    final rx = _rx;
    if (rx == null) throw Exception('offline');
    while (_wait != null) {
      try { await _wait!.future; } catch (_) {}
    }
    final c = _wait = Completer<McEvent>();
    try {
      await rx.write(cmd, withoutResponse: rx.properties.writeWithoutResponse && !rx.properties.write);
      return await c.future.timeout(const Duration(seconds: 6));
    } finally {
      if (identical(_wait, c)) _wait = null;
    }
  }

  void _onFrame(List<int> d) {
    if (d.isEmpty) return;
    final e = mcParse(d);
    if (d[0] >= 0x80) {
      if (e is McWaiting) unawaited(_sync());
      return;
    }
    final w = _wait;
    if (w != null && !w.isCompleted) w.complete(e ?? McErr(-1));
  }

  Future<void> _sync() async {
    if (_syncing || _rx == null) return;
    _syncing = true;
    try {
      for (var i = 0; i < 100; i++) {
        final e = await _ask(Mc.syncNext());
        if (e is McNoMore || e is McErr) break;
        if (e is McText) {
          final key = 'mc:${e.channel}:${e.ts}:${e.text.hashCode}';
          if (!_seen.add(key)) continue;
          if (_seen.length > 2000) _seen.clear();
          final (who, body) = e.split;
          emit(MeshIn(e.channel, who ?? '?', body, key));
        }
      }
    } catch (e) {
      Log.w('mesh', 'meshcore sync: $e');
    } finally {
      _syncing = false;
    }
  }

  /// MeshCore sam dokleja nazwę radia („Radio: tekst”), więc wysyłamy goły tekst.
  @override
  Future<void> send(int channel, String text) async {
    if (link.value != MeshLink.ready) throw Exception('offline');
    final r = await _ask(Mc.channelText(channel, meshClip(text, Mc.textMax), DateTime.now().millisecondsSinceEpoch ~/ 1000));
    if (r is McErr) throw Exception('meshcore err ${r.code}');
  }
}
