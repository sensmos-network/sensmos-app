import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as c;
import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Najmniejszy potrzebny kawałek dwóch protokołów radia z telefonu, bez zależności:
///  • Meshtastic: protobuf ToRadio/FromRadio przez BLE (numery pól z meshtastic/protobufs mesh.proto),
///  • MeshCore: ramki companion radio przez BLE (Nordic UART), jak w meshcore_py.
/// Tylko tekst na kanałach (bez wiadomości prywatnych, pozycji i telemetrii): most do rozmów Sensmos.

// ── protobuf (varint, length-delimited, fixed32) ───────────────────────────────────────────────

class Pb {
  final _b = BytesBuilder(copy: false);
  // Ujemne (int32 jak rx_rssi) idą jako 10 bajtów, jak w protobuf; >>> robi z nich dodatnie po pierwszym kroku.
  void _varint(int v) {
    var x = v;
    while (x < 0 || x >= 0x80) {
      _b.addByte((x & 0x7f) | 0x80);
      x = x >>> 7;
    }
    _b.addByte(x);
  }

  void _key(int field, int wire) => _varint((field << 3) | wire);
  void uint(int field, int v) { _key(field, 0); _varint(v); }
  void boolean(int field, bool v) { if (v) uint(field, 1); }
  void fixed32(int field, int v) {
    _key(field, 5);
    _b.add((ByteData(4)..setUint32(0, v & 0xffffffff, Endian.little)).buffer.asUint8List());
  }
  void bytes(int field, List<int> v) { _key(field, 2); _varint(v.length); _b.add(v); }
  void msg(int field, Pb m) => bytes(field, m.done());
  Uint8List done() => _b.toBytes();
}

/// Pola jednej wiadomości protobuf: numer → lista wartości (int dla varint/fixed, Uint8List dla bytes).
class PbMsg {
  final Map<int, List<Object>> f;
  PbMsg._(this.f);

  static PbMsg? parse(List<int> d) {
    final out = <int, List<Object>>{};
    var i = 0;
    int? varint() {
      var r = 0, s = 0;
      while (i < d.length) {
        final c = d[i++];
        r |= (c & 0x7f) << s;
        if (c < 0x80) return r;
        s += 7;
        if (s > 63) return null;
      }
      return null;
    }

    while (i < d.length) {
      final k = varint();
      if (k == null) return null;
      final field = k >> 3, wire = k & 7;
      Object v;
      switch (wire) {
        case 0:
          final x = varint();
          if (x == null) return null;
          v = x;
        case 1:
          if (i + 8 > d.length) return null;
          v = ByteData.sublistView(Uint8List.fromList(d.sublist(i, i + 8))).getUint64(0, Endian.little);
          i += 8;
        case 2:
          final n = varint();
          if (n == null || n < 0 || i + n > d.length) return null;
          v = Uint8List.fromList(d.sublist(i, i + n));
          i += n;
        case 5:
          if (i + 4 > d.length) return null;
          v = ByteData.sublistView(Uint8List.fromList(d.sublist(i, i + 4))).getUint32(0, Endian.little);
          i += 4;
        default:
          return null;
      }
      (out[field] ??= []).add(v);
    }
    return PbMsg._(out);
  }

  int? uint(int field) => f[field]?.whereType<int>().lastOrNull;
  Uint8List? bytes(int field) => f[field]?.whereType<Uint8List>().lastOrNull;
  PbMsg? msg(int field) { final b = bytes(field); return b == null ? null : parse(b); }
  String? str(int field) {
    final b = bytes(field);
    if (b == null) return null;
    try { return utf8.decode(b); } catch (_) { return null; }
  }
}

// ── Meshtastic ────────────────────────────────────────────────────────────────────────────────

class Mt {
  static const service = '6ba1b218-15a8-461f-9fa8-5dcae273eafd';
  static const toRadio = 'f75c76d2-129e-4dad-a1dd-7866124401e7';
  static const fromRadio = '2c55e69e-4993-11ed-b878-0242ac120002';
  static const fromNum = 'ed9da18c-a800-4f66-a670-aa7547e34453';
  static const textPort = 1;               // PortNum.TEXT_MESSAGE_APP
  static const broadcast = 0xffffffff;
  static const textMax = 200;              // Meshtastic tnie dłuższe (DATA_PAYLOAD_LEN 233), zostawiamy zapas

  /// ToRadio{want_config_id}: radio odsyła my_info, node_info…, channel…, config_complete_id.
  static Uint8List wantConfig(int id) => (Pb()..uint(3, id)).done();

  /// ToRadio{packet: MeshPacket{to: broadcast, channel, id, want_ack: false, decoded: Data{TEXT, payload}}}.
  static Uint8List text(String text, {int channel = 0, required int id}) {
    final data = Pb()..uint(1, textPort)..bytes(2, utf8.encode(text));
    final p = Pb()..fixed32(2, broadcast);
    if (channel != 0) p.uint(3, channel);
    p..msg(4, data)..fixed32(6, id);
    return (Pb()..msg(1, p)).done();
  }

  static Uint8List heartbeat() => (Pb()..bytes(7, const [])).done();
}

/// Co przyszło z FromRadio i nas obchodzi.
sealed class MtEvent {}
class MtMyInfo extends MtEvent { final int num; MtMyInfo(this.num); }
class MtNode extends MtEvent { final int num; final String long, short; MtNode(this.num, this.long, this.short); }
class MtChannel extends MtEvent { final int index, role; final String name; MtChannel(this.index, this.role, this.name); }
class MtConfigDone extends MtEvent { final int id; MtConfigDone(this.id); }
class MtText extends MtEvent {
  final int from, to, channel, id;
  final String text;
  final int? rssi;
  final double? snr;
  MtText(this.from, this.to, this.channel, this.id, this.text, {this.rssi, this.snr});
}

MtEvent? mtParse(List<int> fromRadio) {
  final m = PbMsg.parse(fromRadio);
  if (m == null) return null;
  final my = m.msg(3);
  if (my != null) return MtMyInfo(my.uint(1) ?? 0);
  final ni = m.msg(4);
  if (ni != null) {
    final u = ni.msg(2);
    return MtNode(ni.uint(1) ?? 0, u?.str(2) ?? '', u?.str(3) ?? '');
  }
  final ch = m.msg(10);
  if (ch != null) {
    final s = ch.msg(2);
    // index jest int32 (varint), role enum: 0 wyłączony, 1 główny, 2 dodatkowy
    return MtChannel(ch.uint(1) ?? 0, ch.uint(3) ?? 0, s?.str(3) ?? '');
  }
  final done = m.uint(7);
  if (done != null) return MtConfigDone(done);
  final p = m.msg(2);
  if (p != null) {
    final d = p.msg(4);
    if (d == null || d.uint(1) != Mt.textPort) return null;      // zaszyfrowane albo nie tekst
    final b = d.bytes(2);
    if (b == null || b.isEmpty) return null;
    final String t;
    try { t = utf8.decode(b); } catch (_) { return null; }
    final snrBits = p.uint(8);
    final rssi = p.uint(12);
    return MtText(p.uint(1) ?? 0, p.uint(2) ?? 0, p.uint(3) ?? 0, p.uint(6) ?? 0, t,
        rssi: rssi?.toSigned(32),
        snr: snrBits == null ? null : (ByteData(4)..setUint32(0, snrBits, Endian.little)).getFloat32(0, Endian.little));
  }
  return null;
}

/// „!a1b2c3d4” jak w apce Meshtastic.
String mtId(int num) => '!${num.toRadixString(16).padLeft(8, '0')}';

// ── MeshCore companion ───────────────────────────────────────────────────────────────────────

class Mc {
  static const service = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const rx = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';   // zapis telefon → radio
  static const tx = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';   // powiadomienia radio → telefon
  static const textMax = 140;                                  // MAX_TEXT_LEN 160 minus „Nazwa: ”

  /// CMD_APP_START: [1][wersja protokołu apki 3][6 B zarezerwowane][nazwa apki] → SELF_INFO.
  static Uint8List appStart(String app) => Uint8List.fromList([1, 3, ...List.filled(6, 0x20), ...utf8.encode(app)]);
  static Uint8List deviceQuery() => Uint8List.fromList([22, 3]);
  static Uint8List syncNext() => Uint8List.fromList([10]);
  static Uint8List getChannel(int idx) => Uint8List.fromList([31, idx]);
  static Uint8List setTime(int unix) => Uint8List.fromList([6, ..._le32(unix)]);

  /// CMD_SEND_CHANNEL_TXT_MSG: [3][typ 0 = zwykły][kanał][czas u32 LE][tekst].
  static Uint8List channelText(int idx, String text, int unix) =>
      Uint8List.fromList([3, 0, idx, ..._le32(unix), ...utf8.encode(text)]);

  static List<int> _le32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];
}

sealed class McEvent {}
class McOk extends McEvent {}
class McErr extends McEvent { final int code; McErr(this.code); }
class McSelf extends McEvent { final String name; McSelf(this.name); }
class McNoMore extends McEvent {}
class McWaiting extends McEvent {}
class McChannel extends McEvent { final int idx; final String name; McChannel(this.idx, this.name); }
/// Tekst kanału MeshCore ma nazwę nadawcy w treści: „Nazwa: tekst”.
class McText extends McEvent {
  final int channel, ts;
  final String text;
  final double? snr;
  McText(this.channel, this.ts, this.text, {this.snr});
  (String?, String) get split {
    final i = text.indexOf(': ');
    return i > 0 && i <= 32 ? (text.substring(0, i), text.substring(i + 2)) : (null, text);
  }
}

McEvent? mcParse(List<int> d) {
  if (d.isEmpty) return null;
  int u32(int o) => d[o] | (d[o + 1] << 8) | (d[o + 2] << 16) | (d[o + 3] << 24);
  String s(int from) => utf8.decode(d.sublist(from).takeWhile((c) => c != 0).toList(), allowMalformed: true);
  switch (d[0]) {
    case 0: return McOk();
    case 1: return McErr(d.length > 1 ? d[1] : 0);
    case 5: return d.length >= 58 ? McSelf(s(58)) : null;           // SELF_INFO, nazwa od bajtu 58
    case 8:                                                          // CHANNEL_MSG_RECV (stara wersja)
      if (d.length < 8 || d[3] != 0) return null;
      return McText(d[1], u32(4), s(8));
    case 17:                                                         // CHANNEL_MSG_RECV_V3
      if (d.length < 11 || d[6] != 0) return null;
      return McText(d[4], u32(7), s(11), snr: d[1].toSigned(8) / 4);
    case 10: return McNoMore();
    case 18: return d.length >= 34 ? McChannel(d[1], utf8.decode(d.sublist(2, 34).takeWhile((c) => c != 0).toList(), allowMalformed: true)) : null;
    case 0x83: return McWaiting();
  }
  return null;
}

/// Przycina tekst do `max` bajtów UTF-8, nie rozcinając znaku.
String meshClip(String s, int max) {
  final b = utf8.encode(s);
  if (b.length <= max) return s;
  var n = max;
  while (n > 0 && (b[n] & 0xc0) == 0x80) { n--; }
  return utf8.decode(b.sublist(0, n));
}

/// Odcisk wiadomości przeniesionej z mesh do grupy (kontrakt BE Z-GCS, pole mesh.digest): BE łączy po nim
/// kopie tej samej wiadomości z mostu w apce i z bramy. Z linii „M nadawca: tekst” zdejmujemy jeden prefiks,
/// potem NFKC, pełny casefold (ß→ss) i zwinięte białe znaki; HMAC-SHA256 kluczem grupy, 64 znaki hex.
final _meshTag = RegExp(r'^[MC] [^:]{1,40}: ');
String meshNorm(String line) {
  final t = unorm.nfkc(line.replaceFirst(_meshTag, ''));
  // Pełny casefold: toLowerCase plus wieloznakowe zamiany z CaseFolding.txt, których Dart nie robi
  // (ligatury i ŉ rozkłada już NFKC).
  final f = t.replaceAll('\u0130', 'i\u0307').toLowerCase().replaceAllMapped(_foldRe, (m) => _fold[m[0]]!);
  return f.replaceAll(RegExp(r'\s+'), ' ').trim();
}

// Wygenerowane z Pythona: znak po toLowerCase → jego casefold, tam gdzie się różnią.
const _fold = {'\u{b5}': '\u{3bc}', '\u{df}': '\u{73}\u{73}', '\u{149}': '\u{2bc}\u{6e}', '\u{17f}': '\u{73}', '\u{1f0}': '\u{6a}\u{30c}', '\u{345}': '\u{3b9}', '\u{390}': '\u{3b9}\u{308}\u{301}', '\u{3b0}': '\u{3c5}\u{308}\u{301}', '\u{3c2}': '\u{3c3}', '\u{3d0}': '\u{3b2}', '\u{3d1}': '\u{3b8}', '\u{3d5}': '\u{3c6}', '\u{3d6}': '\u{3c0}', '\u{3f0}': '\u{3ba}', '\u{3f1}': '\u{3c1}', '\u{3f5}': '\u{3b5}', '\u{587}': '\u{565}\u{582}', '\u{13f8}': '\u{13f0}', '\u{13f9}': '\u{13f1}', '\u{13fa}': '\u{13f2}', '\u{13fb}': '\u{13f3}', '\u{13fc}': '\u{13f4}', '\u{13fd}': '\u{13f5}', '\u{1c80}': '\u{432}', '\u{1c81}': '\u{434}', '\u{1c82}': '\u{43e}', '\u{1c83}': '\u{441}', '\u{1c84}': '\u{442}', '\u{1c85}': '\u{442}', '\u{1c86}': '\u{44a}', '\u{1c87}': '\u{463}', '\u{1c88}': '\u{a64b}', '\u{1e96}': '\u{68}\u{331}', '\u{1e97}': '\u{74}\u{308}', '\u{1e98}': '\u{77}\u{30a}', '\u{1e99}': '\u{79}\u{30a}', '\u{1e9a}': '\u{61}\u{2be}', '\u{1e9b}': '\u{1e61}', '\u{1f50}': '\u{3c5}\u{313}', '\u{1f52}': '\u{3c5}\u{313}\u{300}', '\u{1f54}': '\u{3c5}\u{313}\u{301}', '\u{1f56}': '\u{3c5}\u{313}\u{342}', '\u{1f80}': '\u{1f00}\u{3b9}', '\u{1f81}': '\u{1f01}\u{3b9}', '\u{1f82}': '\u{1f02}\u{3b9}', '\u{1f83}': '\u{1f03}\u{3b9}', '\u{1f84}': '\u{1f04}\u{3b9}', '\u{1f85}': '\u{1f05}\u{3b9}', '\u{1f86}': '\u{1f06}\u{3b9}', '\u{1f87}': '\u{1f07}\u{3b9}', '\u{1f90}': '\u{1f20}\u{3b9}', '\u{1f91}': '\u{1f21}\u{3b9}', '\u{1f92}': '\u{1f22}\u{3b9}', '\u{1f93}': '\u{1f23}\u{3b9}', '\u{1f94}': '\u{1f24}\u{3b9}', '\u{1f95}': '\u{1f25}\u{3b9}', '\u{1f96}': '\u{1f26}\u{3b9}', '\u{1f97}': '\u{1f27}\u{3b9}', '\u{1fa0}': '\u{1f60}\u{3b9}', '\u{1fa1}': '\u{1f61}\u{3b9}', '\u{1fa2}': '\u{1f62}\u{3b9}', '\u{1fa3}': '\u{1f63}\u{3b9}', '\u{1fa4}': '\u{1f64}\u{3b9}', '\u{1fa5}': '\u{1f65}\u{3b9}', '\u{1fa6}': '\u{1f66}\u{3b9}', '\u{1fa7}': '\u{1f67}\u{3b9}', '\u{1fb2}': '\u{1f70}\u{3b9}', '\u{1fb3}': '\u{3b1}\u{3b9}', '\u{1fb4}': '\u{3ac}\u{3b9}', '\u{1fb6}': '\u{3b1}\u{342}', '\u{1fb7}': '\u{3b1}\u{342}\u{3b9}', '\u{1fbe}': '\u{3b9}', '\u{1fc2}': '\u{1f74}\u{3b9}', '\u{1fc3}': '\u{3b7}\u{3b9}', '\u{1fc4}': '\u{3ae}\u{3b9}', '\u{1fc6}': '\u{3b7}\u{342}', '\u{1fc7}': '\u{3b7}\u{342}\u{3b9}', '\u{1fd2}': '\u{3b9}\u{308}\u{300}', '\u{1fd3}': '\u{3b9}\u{308}\u{301}', '\u{1fd6}': '\u{3b9}\u{342}', '\u{1fd7}': '\u{3b9}\u{308}\u{342}', '\u{1fe2}': '\u{3c5}\u{308}\u{300}', '\u{1fe3}': '\u{3c5}\u{308}\u{301}', '\u{1fe4}': '\u{3c1}\u{313}', '\u{1fe6}': '\u{3c5}\u{342}', '\u{1fe7}': '\u{3c5}\u{308}\u{342}', '\u{1ff2}': '\u{1f7c}\u{3b9}', '\u{1ff3}': '\u{3c9}\u{3b9}', '\u{1ff4}': '\u{3ce}\u{3b9}', '\u{1ff6}': '\u{3c9}\u{342}', '\u{1ff7}': '\u{3c9}\u{342}\u{3b9}', '\u{ab70}': '\u{13a0}', '\u{ab71}': '\u{13a1}', '\u{ab72}': '\u{13a2}', '\u{ab73}': '\u{13a3}', '\u{ab74}': '\u{13a4}', '\u{ab75}': '\u{13a5}', '\u{ab76}': '\u{13a6}', '\u{ab77}': '\u{13a7}', '\u{ab78}': '\u{13a8}', '\u{ab79}': '\u{13a9}', '\u{ab7a}': '\u{13aa}', '\u{ab7b}': '\u{13ab}', '\u{ab7c}': '\u{13ac}', '\u{ab7d}': '\u{13ad}', '\u{ab7e}': '\u{13ae}', '\u{ab7f}': '\u{13af}', '\u{ab80}': '\u{13b0}', '\u{ab81}': '\u{13b1}', '\u{ab82}': '\u{13b2}', '\u{ab83}': '\u{13b3}', '\u{ab84}': '\u{13b4}', '\u{ab85}': '\u{13b5}', '\u{ab86}': '\u{13b6}', '\u{ab87}': '\u{13b7}', '\u{ab88}': '\u{13b8}', '\u{ab89}': '\u{13b9}', '\u{ab8a}': '\u{13ba}', '\u{ab8b}': '\u{13bb}', '\u{ab8c}': '\u{13bc}', '\u{ab8d}': '\u{13bd}', '\u{ab8e}': '\u{13be}', '\u{ab8f}': '\u{13bf}', '\u{ab90}': '\u{13c0}', '\u{ab91}': '\u{13c1}', '\u{ab92}': '\u{13c2}', '\u{ab93}': '\u{13c3}', '\u{ab94}': '\u{13c4}', '\u{ab95}': '\u{13c5}', '\u{ab96}': '\u{13c6}', '\u{ab97}': '\u{13c7}', '\u{ab98}': '\u{13c8}', '\u{ab99}': '\u{13c9}', '\u{ab9a}': '\u{13ca}', '\u{ab9b}': '\u{13cb}', '\u{ab9c}': '\u{13cc}', '\u{ab9d}': '\u{13cd}', '\u{ab9e}': '\u{13ce}', '\u{ab9f}': '\u{13cf}', '\u{aba0}': '\u{13d0}', '\u{aba1}': '\u{13d1}', '\u{aba2}': '\u{13d2}', '\u{aba3}': '\u{13d3}', '\u{aba4}': '\u{13d4}', '\u{aba5}': '\u{13d5}', '\u{aba6}': '\u{13d6}', '\u{aba7}': '\u{13d7}', '\u{aba8}': '\u{13d8}', '\u{aba9}': '\u{13d9}', '\u{abaa}': '\u{13da}', '\u{abab}': '\u{13db}', '\u{abac}': '\u{13dc}', '\u{abad}': '\u{13dd}', '\u{abae}': '\u{13de}', '\u{abaf}': '\u{13df}', '\u{abb0}': '\u{13e0}', '\u{abb1}': '\u{13e1}', '\u{abb2}': '\u{13e2}', '\u{abb3}': '\u{13e3}', '\u{abb4}': '\u{13e4}', '\u{abb5}': '\u{13e5}', '\u{abb6}': '\u{13e6}', '\u{abb7}': '\u{13e7}', '\u{abb8}': '\u{13e8}', '\u{abb9}': '\u{13e9}', '\u{abba}': '\u{13ea}', '\u{abbb}': '\u{13eb}', '\u{abbc}': '\u{13ec}', '\u{abbd}': '\u{13ed}', '\u{abbe}': '\u{13ee}', '\u{abbf}': '\u{13ef}', '\u{fb00}': '\u{66}\u{66}', '\u{fb01}': '\u{66}\u{69}', '\u{fb02}': '\u{66}\u{6c}', '\u{fb03}': '\u{66}\u{66}\u{69}', '\u{fb04}': '\u{66}\u{66}\u{6c}', '\u{fb05}': '\u{73}\u{74}', '\u{fb06}': '\u{73}\u{74}', '\u{fb13}': '\u{574}\u{576}', '\u{fb14}': '\u{574}\u{565}', '\u{fb15}': '\u{574}\u{56b}', '\u{fb16}': '\u{57e}\u{576}', '\u{fb17}': '\u{574}\u{56d}'};
final _foldRe = RegExp(_fold.keys.map(RegExp.escape).join('|'), unicode: true);

String meshDigest(List<int> groupKey, String line) =>
    c.Hmac(c.sha256, groupKey).convert(utf8.encode(meshNorm(line))).toString();

/// Podpis pola mesh w POST /v1/ldev/frame kluczem ID komunikatora (K_net), 32 znaki hex.
String meshFrameMac(List<int> knet, int ts, String gid, String kind, String holder, String digest) =>
    c.Hmac(c.sha256, knet).convert(utf8.encode('sensmos-mesh-frame-v1$ts|$gid|$kind|$holder|$digest')).toString().substring(0, 32);
