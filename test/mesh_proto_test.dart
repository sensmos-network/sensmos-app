import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensmos_app/services/mesh_proto.dart';

/// Wektory Meshtastic z oficjalnej biblioteki Pythona (meshtastic.protobuf mesh_pb2: ToRadio/FromRadio
/// SerializeToString), MeshCore jak w meshcore_py (commands/messaging.py, reader.py).
String hx(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
Uint8List un(String h) => Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

void main() {
  test('Meshtastic: ToRadio bajt w bajt jak mesh_pb2', () {
    expect(hx(Mt.wantConfig(12345)), '18b960');
    expect(hx(Mt.text('Cześć z Sensmos', id: 0x1234abcd)),
        '0a2115ffffffff221508011211437a65c59bc487207a2053656e736d6f7335cdab3412');
    expect(hx(Mt.text('hi', channel: 2, id: 7)), '0a1415ffffffff180222060801120268693507000000');
    expect(hx(Mt.heartbeat()), '3a00');
  });

  test('Meshtastic: FromRadio z mesh_pb2', () {
    final t = mtParse(un('080512380dd4c3b2a115ffffffff1801220e0801120a5a61c5bcc3b3c582c48735630000003d809b2a69450000c8404803609fffffffffffffffff01')) as MtText;
    expect(t.from, 0xa1b2c3d4);
    expect(t.to, Mt.broadcast);
    expect(t.channel, 1);
    expect(t.id, 99);
    expect(t.text, 'Zażółć');
    expect(t.rssi, -97);
    expect(t.snr, 6.25);
    expect((mtParse(un('1a0608effdb6f50d')) as MtMyInfo).num, 0xdeadbeef);
    final n = mtParse(un('222a08d487cb8d0a121d0a09216131623263336434120c42617369612042616c6b6f6e1a0242422500006040')) as MtNode;
    expect([n.num, n.long, n.short], [0xa1b2c3d4, 'Basia Balkon', 'BB']);
    final c0 = mtParse(un('520712031201011801')) as MtChannel;
    expect([c0.index, c0.role, c0.name], [0, 1, '']);
    final c1 = mtParse(un('52210801121b1210000000000000000000000000000000001a0753656e736d6f731802')) as MtChannel;
    expect([c1.index, c1.role, c1.name], [1, 2, 'Sensmos']);
    expect((mtParse(un('38b960')) as MtConfigDone).id, 12345);
    expect(mtParse(un('12090d010000002a020102')), isNull);          // zaszyfrowany pakiet (nie nasz kanał)
    expect(mtParse(un('120c0d0100000022050843120101')), isNull);    // telemetria, nie tekst
    expect(mtParse(un('ff')), isNull);
    expect(mtId(0xa1b2c3d4), '!a1b2c3d4');
  });

  test('MeshCore: komendy jak meshcore_py', () {
    expect(hx(Mc.appStart('mccli')), hx(utf8.encode('\x01\x03      mccli')));
    expect(hx(Mc.deviceQuery()), '1603');
    expect(hx(Mc.syncNext()), '0a');
    expect(hx(Mc.getChannel(1)), '1f01');
    expect(hx(Mc.channelText(0, 'Ola: hej', 0x6929e980)), '03000080e92969${hx(utf8.encode('Ola: hej'))}');
  });

  test('MeshCore: odpowiedzi', () {
    // CHANNEL_MSG_RECV_V3: [17][snr*4][2 zarez.][kanał][ścieżka][typ][czas u32 LE][tekst]
    final v3 = Uint8List.fromList([17, (-26) & 0xff, 0, 0, 0, 2, 0, 0x80, 0xe9, 0x29, 0x69, ...utf8.encode('Ola: Cześć')]);
    final t = mcParse(v3) as McText;
    expect([t.channel, t.ts, t.text, t.snr], [0, 0x6929e980, 'Ola: Cześć', -6.5]);
    expect(t.split, ('Ola', 'Cześć'));
    final old = Uint8List.fromList([8, 1, 3, 0, 1, 0, 0, 0, ...utf8.encode('bez nazwy'), 0]);
    final o = mcParse(old) as McText;
    expect([o.channel, o.ts, o.text], [1, 1, 'bez nazwy']);
    expect(o.split, (null, 'bez nazwy'));
    expect(mcParse(Uint8List.fromList([17, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])), isNull);  // typ 1 = dane CLI, nie tekst
    final self = Uint8List(58 + 4)..[0] = 5..setRange(58, 62, utf8.encode('Wo J'));
    expect((mcParse(self) as McSelf).name, 'Wo J');
    final ch = Uint8List(50)..[0] = 18..[1] = 0..setRange(2, 8, utf8.encode('Public'));
    expect([(mcParse(ch) as McChannel).idx, (mcParse(ch) as McChannel).name], [0, 'Public']);
    expect(mcParse([0x83]), isA<McWaiting>());
    expect(mcParse([10]), isA<McNoMore>());
    expect((mcParse([1, 2]) as McErr).code, 2);
  });

  test('przycinanie UTF-8 bez rozcinania znaku', () {
    expect(meshClip('abc', 10), 'abc');
    expect(meshClip('zażółć', 3), 'za');
    expect(utf8.encode(meshClip('ąąąąą', 7)).length, 6);
  });

  test('odcisk mesh.digest jak w kontrakcie Z-GCS (NFKC, casefold, białe znaki)', () {
    expect(meshNorm('M Jan:   Ｓtraße  ABC  '), 'strasse abc');
    expect(meshNorm('C Ola: ẞ\tﬁ'), 'ss fi');
    // wartości z Pythona: re.sub(r'\s+', ' ', unicodedata.normalize('NFKC', t).casefold()).strip()
    expect(meshNorm('ΣΟΦΟΣ ς'), 'σοφοσ σ');
    expect(meshNorm('İstanbul ẞ ſ'), 'i\u0307stanbul ss s');
    expect(meshNorm('Ǆ ﬃ  x'), 'dž ffi x');
    expect(meshDigest(List.filled(32, 0x22), 'M Jan:   Ｓtraße  ABC  '),
        '0f2ee1235c472deecf8162388c31ac2376b91eb085b0c7ea5a739962cefa3855');
  });

  test('podpis pola mesh jak w kontrakcie Z-GCS', () {
    final k = List.generate(32, (i) => int.parse('077fd151353ab9c92da77d7e720328696a961a09199284c9eb9f4ee117716469'.substring(i * 2, i * 2 + 2), radix: 16));
    expect(meshFrameMac(k, 1700000000, '1577143c', 'meshtastic', '300c9c96',
        '0f2ee1235c472deecf8162388c31ac2376b91eb085b0c7ea5a739962cefa3855'), '8fdc15480172ac2a5be4cae7102399af');
  });
}
