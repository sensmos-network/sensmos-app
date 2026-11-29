import 'dart:convert';
import 'dart:typed_data';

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
