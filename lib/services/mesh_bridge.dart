import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../log.dart';
import 'kom_chat.dart';
import 'mesh_proto.dart';
import 'mesh_radio.dart';

class MeshMsg {
  final String from, text;
  final bool out;
  final DateTime at;
  MeshMsg(this.from, this.text, this.out, this.at);
  Map<String, dynamic> toJson() => {'f': from, 't': text, 'o': out, 'a': at.millisecondsSinceEpoch};
  static MeshMsg of(Map<String, dynamic> j) =>
      MeshMsg('${j['f']}', '${j['t']}', j['o'] == true, DateTime.fromMillisecondsSinceEpoch((j['a'] as num).toInt()));
}

/// Most w apce: telefon trzyma przez Bluetooth radio Meshtastic i/lub MeshCore obok komunikatora Sensmos.
/// Kanał radia widać w apce jak rozmowę, a po wybraniu grupy Sensmos telefon przenosi wiadomości:
///  • z kanału Meshtastic do grupy jako „M nazwa: tekst”, z MeshCore jako „C nazwa: tekst”,
///  • z grupy na kanał: wiadomość zaczynająca się od „m ” idzie do Meshtastic, od „c ” do MeshCore,
///  • opcjonalnie Meshtastic ↔ MeshCore między sobą.
/// Te same przedrostki co blueprint HA komunikator_most, więc oba mosty mogą działać naraz bez pętli
/// (wielkie „M ”/„C ” nigdy nie wracają na kanał). Działa, gdy apka jest uruchomiona.
class MeshBridge extends ChangeNotifier {
  MeshBridge._();
  static final instance = MeshBridge._();

  static const _komMax = 90;                 // bajtów do grupy Sensmos (limit 100 z nazwą nadawcy)
  static const _komPerHour = 20;
  static final _relayed = RegExp(r'^[MC] [^:]{1,40}: ');             // radio Sensmos: 30/h na ID, zostawiamy zapas na własne

  final mt = MeshtasticRadio(), mc = MeshCoreRadio();
  String? gid;                               // grupa Sensmos spięta z kanałami; null = bez mostu
  int mtCh = 0, mcCh = 0;
  bool join = false;                         // Meshtastic ↔ MeshCore bezpośrednio
  int dropped = 0;                           // ile nie poszło do grupy przez limit godzinowy
  /// Rodzaje radia, dla których most działa teraz na bramie Sensmos (dzierżawa w BE): apka wtedy nie przenosi.
  final onGateway = <MeshKind>{};
  Timer? _leaseT;
  final _msgs = <String, List<MeshMsg>>{};
  final _toKom = <DateTime>[];
  final _subs = <StreamSubscription>[];
  bool _loaded = false;

  MeshRadio radio(MeshKind k) => k == MeshKind.meshtastic ? mt : mc;
  static String conv(MeshKind k, int ch) => '${k == MeshKind.meshtastic ? 'mt' : 'mc'}:$ch';
  List<MeshMsg> messages(String conv) => _msgs[conv] ?? const [];

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    try {
      final c = jsonDecode(p.getString('mesh_cfg') ?? '{}') as Map<String, dynamic>;
      gid = c['gid'] as String?;
      mtCh = (c['mt'] as num?)?.toInt() ?? 0;
      mcCh = (c['mc'] as num?)?.toInt() ?? 0;
      join = c['join'] == true;
      final m = jsonDecode(p.getString('mesh_msgs') ?? '{}') as Map<String, dynamic>;
      m.forEach((k, v) => _msgs[k] = [for (final x in v as List) MeshMsg.of(x as Map<String, dynamic>)]);
    } catch (_) {}
    _subs
      ..add(mt.texts.listen((m) => _onMesh(MeshKind.meshtastic, m)))
      ..add(mc.texts.listen((m) => _onMesh(MeshKind.meshcore, m)))
      ..add(KomChat.instance.added.listen(_onKom));
    for (final r in [mt, mc]) {
      r.link.addListener(() { notifyListeners(); unawaited(_lease()); });
      r.channels.addListener(notifyListeners);
      final id = p.getString('mesh_${r.kind.name}');
      if (id != null) unawaited(r.connect(id));
    }
    notifyListeners();
  }

  Future<void> pair(MeshRadio r, String remoteId) async {
    await (await SharedPreferences.getInstance()).setString('mesh_${r.kind.name}', remoteId);
    await r.connect(remoteId);
    notifyListeners();
  }

  Future<void> forget(MeshRadio r) async {
    await (await SharedPreferences.getInstance()).remove('mesh_${r.kind.name}');
    await r.close();
    notifyListeners();
  }

  Future<void> setBridge({String? group, bool clear = false, int? mtChannel, int? mcChannel, bool? both}) async {
    if (clear) gid = null;
    if (group != null) gid = group;
    if (mtChannel != null) mtCh = mtChannel;
    if (mcChannel != null) mcCh = mcChannel;
    if (both != null) join = both;
    await (await SharedPreferences.getInstance())
        .setString('mesh_cfg', jsonEncode({'gid': gid, 'mt': mtCh, 'mc': mcCh, 'join': join}));
    notifyListeners();
    unawaited(_lease());
  }

  // Dzierżawa co 60 s dla każdego podłączonego radia spiętego z grupą; zwolnienie, gdy most albo radio znika.
  String? _leaseGid;
  final _leased = <MeshKind>{};
  bool _leasing = false, _leaseAgain = false;
  Future<void> _lease() async {
    if (_leasing) { _leaseAgain = true; return; }
    _leasing = true;
    try { await _leaseOnce(); } finally { _leasing = false; }
    if (_leaseAgain) { _leaseAgain = false; unawaited(_lease()); }
  }

  Future<void> _leaseOnce() async {
    _leaseT?.cancel();
    final g = _bridged ? gid : null;
    for (final k in MeshKind.values) {
      final want = g != null && radio(k).link.value == MeshLink.ready;
      if (_leased.contains(k) && (!want || _leaseGid != g)) {
        _leased.remove(k);
        unawaited(KomChat.instance.meshLease(_leaseGid!, k.name, release: true));
      }
      if (!want) { onGateway.remove(k); continue; }
      final r = await KomChat.instance.meshLease(g, k.name);
      if (r == null) { onGateway.remove(k); continue; }          // nie wiadomo: most w apce działa
      if (r['granted'] == false && r['holder_type'] == 'gw') {
        onGateway.add(k);
      } else {
        onGateway.remove(k);
        if (r['granted'] != false) _leased.add(k);
      }
    }
    _leaseGid = g;
    notifyListeners();
    if (g != null) _leaseT = Timer(const Duration(seconds: 60), () => unawaited(_lease()));
  }

  void _add(String c, MeshMsg m) {
    final l = _msgs[c] ??= [];
    l.add(m);
    if (l.length > 300) l.removeRange(0, l.length - 300);
    notifyListeners();
    _saveLater();
  }

  Timer? _saveT;
  void _saveLater() {
    _saveT?.cancel();
    _saveT = Timer(const Duration(seconds: 2), () async {
      final out = {for (final e in _msgs.entries) e.key: [for (final m in e.value.skip(e.value.length > 100 ? e.value.length - 100 : 0)) m.toJson()]};
      await (await SharedPreferences.getInstance()).setString('mesh_msgs', jsonEncode(out));
    });
  }

  bool get _bridged => gid != null && KomChat.instance.groups.containsKey(gid);

  /// Tekst wpisany w apce na kanale radia. Zwraca null albo przyczynę błędu.
  Future<String?> say(MeshKind k, int ch, String text) async {
    final r = radio(k);
    try {
      await r.send(ch, text);
    } catch (e) {
      return '$e';
    }
    final me = KomChat.instance.myName.isNotEmpty ? KomChat.instance.myName : (r.name.isNotEmpty ? r.name : 'Sensmos');
    _add(conv(k, ch), MeshMsg(me, text, true, DateTime.now()));
    if (_onBridgeChannel(k, ch) && !onGateway.contains(k)) {
      await _toGroup(k, me, text);
      if (join) await _toOther(k, me, text);
    }
    return null;
  }

  bool _onBridgeChannel(MeshKind k, int ch) => k == MeshKind.meshtastic ? ch == mtCh : ch == mcCh;

  Future<void> _onMesh(MeshKind k, MeshIn m) async {
    _add(conv(k, m.channel), MeshMsg(m.from, m.text, false, DateTime.now()));
    if (!_onBridgeChannel(k, m.channel) || onGateway.contains(k)) return;
    // Już przeniesione przez inny most („M nazwa: …” / „C nazwa: …”): nie odbijamy dalej, bo dwa mosty
    // na tych samych kanałach grałyby sobie w ping-ponga.
    if (_relayed.hasMatch(m.text)) return;
    if (_bridged) await _toGroup(k, m.from, m.text);
    if (join) await _toOther(k, m.from, m.text);
  }

  Future<void> _toGroup(MeshKind k, String from, String text) async {
    if (!_bridged) return;
    final now = DateTime.now();
    _toKom.removeWhere((t) => now.difference(t) > const Duration(hours: 1));
    if (_toKom.length >= _komPerHour) { dropped++; notifyListeners(); return; }
    _toKom.add(now);
    final tag = k == MeshKind.meshtastic ? 'M' : 'C';
    final line = '$tag $from: $text';
    final err = await KomChat.instance.send('g:$gid', meshClip(line, _komMax), meshKind: k.name, meshLine: line);
    if (err != null) Log.w('mesh', 'do grupy: $err');
  }

  Future<void> _toOther(MeshKind from, String who, String text) async {
    final other = from == MeshKind.meshtastic ? mc : mt;
    if (other.link.value != MeshLink.ready || onGateway.contains(other.kind)) return;
    final ch = from == MeshKind.meshtastic ? mcCh : mtCh;
    final tag = from == MeshKind.meshtastic ? 'M' : 'C';
    try {
      await other.send(ch, '$tag $who: $text');
      _add(conv(other.kind, ch), MeshMsg(who, '$tag $text', true, DateTime.now()));
    } catch (e) {
      Log.w('mesh', 'most ${from.name}→${other.kind.name}: $e');
    }
  }

  // Grupa Sensmos → kanał: „m tekst” do Meshtastic, „c tekst” do MeshCore (także moje własne z tej grupy).
  Future<void> _onKom((String, KomChatMsg) e) async {
    final (c, msg) = e;
    if (!_bridged || c != 'g:$gid') return;
    final t = msg.text;
    final MeshRadio r;
    if (t.startsWith('m ')) {
      r = mt;
    } else if (t.startsWith('c ')) {
      r = mc;
    } else {
      return;
    }
    final body = t.substring(2).trim();
    if (body.isEmpty || r.link.value != MeshLink.ready || onGateway.contains(r.kind)) return;
    final chat = KomChat.instance;
    final who = msg.out ? (chat.myName.isNotEmpty ? chat.myName : chat.me?.id8 ?? '?') : chat.nameOf(msg.from ?? '?');
    final ch = r.kind == MeshKind.meshtastic ? mtCh : mcCh;
    try {
      await r.send(ch, '$who: $body');
      _add(conv(r.kind, ch), MeshMsg(who, body, true, DateTime.now()));
    } catch (err) {
      Log.w('mesh', 'z grupy do ${r.kind.name}: $err');
    }
  }
}
