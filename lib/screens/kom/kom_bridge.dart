import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../../theme.dart';
import '../../l10n.dart';
import '../../services/kom_chat.dart';
import '../../services/mesh_bridge.dart';
import '../../services/mesh_radio.dart';

String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
String _kindName(MeshKind k) => k == MeshKind.meshtastic ? 'Meshtastic' : 'MeshCore';

/// Zakładka „Mosty”: radio Meshtastic i/lub MeshCore przez Bluetooth, ich kanały jak rozmowy
/// i spięcie kanału z grupą Sensmos (m / c, jak blueprint HA komunikator_most).
class KomBridgeTab extends StatefulWidget {
  const KomBridgeTab({super.key});

  @override
  State<KomBridgeTab> createState() => _KomBridgeTabState();
}

class _KomBridgeTabState extends State<KomBridgeTab> {
  String? _confirm;
  Timer? _confirmT;

  @override
  void dispose() {
    _confirmT?.cancel();
    super.dispose();
  }

  void _forget(MeshRadio r) {
    final key = r.kind.name;
    if (_confirm != key) {
      _confirmT?.cancel();
      setState(() => _confirm = key);
      _confirmT = Timer(const Duration(seconds: 4), () { if (mounted) setState(() => _confirm = null); });
      return;
    }
    _confirmT?.cancel();
    setState(() => _confirm = null);
    MeshBridge.instance.forget(r);
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(t, style: const TextStyle(color: AppTheme.text, fontSize: 14, fontWeight: FontWeight.w600)),
      );

  Widget _radioCard(MeshRadio r) {
    final b = MeshBridge.instance;
    final l = r.link.value;
    final (state, color) = switch (l) {
      MeshLink.ready => (tr('Podłączone'), AppTheme.teal),
      MeshLink.connecting => (tr('Łączę…'), AppTheme.muted),
      MeshLink.lost => (tr('Brak połączenia — łączę ponownie…'), AppTheme.amber),
      MeshLink.idle => (tr('Nie podłączone'), AppTheme.muted),
    };
    final paired = r.remoteId != null;
    return Card(child: Column(children: [
      ListTile(
        leading: Icon(r.kind == MeshKind.meshtastic ? Icons.hub_outlined : Icons.device_hub, color: AppTheme.teal),
        title: Text(r.name.isNotEmpty ? '${_kindName(r.kind)} · ${r.name}' : _kindName(r.kind),
            style: const TextStyle(color: AppTheme.text, fontWeight: FontWeight.w600)),
        subtitle: Text(state, style: TextStyle(color: color, fontSize: 12)),
        trailing: paired
            ? TextButton(
                onPressed: () => _forget(r),
                child: Text(_confirm == r.kind.name ? tr('Na pewno?') : tr('Odłącz'),
                    style: TextStyle(color: _confirm == r.kind.name ? AppTheme.red : AppTheme.muted, fontSize: 12)))
            : TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MeshScanScreen(radio: r))),
                child: Text(tr('Podłącz radio'), style: const TextStyle(color: AppTheme.teal))),
      ),
      if (l == MeshLink.ready)
        for (final e in r.channels.value.entries)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.fromLTRB(56, 0, 16, 0),
            title: Text('#${e.key} ${e.value}', style: const TextStyle(color: AppTheme.text)),
            subtitle: () {
              final m = b.messages(MeshBridge.conv(r.kind, e.key));
              return m.isEmpty
                  ? null
                  : Text('${m.last.from}: ${m.last.text}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.muted, fontSize: 12));
            }(),
            trailing: const Icon(Icons.chevron_right, color: AppTheme.muted),
            onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => MeshChannelScreen(kind: r.kind, channel: e.key, title: '${_kindName(r.kind)} #${e.key} ${e.value}'))),
          ),
    ]));
  }

  Widget _chanPick(MeshRadio r, int value, void Function(int) set) {
    final ch = r.channels.value;
    final items = {...ch, if (!ch.containsKey(value)) value: ''};
    return Row(children: [
      SizedBox(width: 110, child: Text(_kindName(r.kind), style: const TextStyle(color: AppTheme.muted, fontSize: 13))),
      Expanded(child: DropdownButton<int>(
        isExpanded: true,
        value: value,
        dropdownColor: AppTheme.card,
        style: const TextStyle(color: AppTheme.text),
        items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text('#${e.key} ${e.value}'))],
        onChanged: (v) { if (v != null) set(v); },
      )),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([MeshBridge.instance, KomChat.instance]),
        builder: (_, __) {
          final b = MeshBridge.instance, chat = KomChat.instance;
          final groups = chat.groups.values.toList();
          final gid = groups.any((g) => g.gid8 == b.gid) ? b.gid : null;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(tr('Podłącz przez Bluetooth swoje radio Meshtastic albo MeshCore (obok komunikatora Sensmos). Kanały radia widać tutaj jak rozmowy, a most przenosi je do grupy Sensmos i z powrotem. Radio nadaje w swojej sieci; Sensmos nie nadaje w Meshtastic ani MeshCore.'),
                style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 12),
            _radioCard(b.mt),
            _radioCard(b.mc),
            _section(tr('Most do grupy Sensmos')),
            if (groups.isEmpty)
              Text(tr('Najpierw dołącz do grupy albo ją utwórz (zakładka Grupy).'),
                  style: const TextStyle(color: AppTheme.muted, fontSize: 13))
            else
              DropdownButton<String?>(
                isExpanded: true,
                value: gid,
                dropdownColor: AppTheme.card,
                style: const TextStyle(color: AppTheme.text),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(tr('Bez mostu'))),
                  for (final g in groups) DropdownMenuItem<String?>(value: g.gid8, child: Text(g.name.isNotEmpty ? g.name : g.gid8)),
                ],
                onChanged: (v) => v == null ? b.setBridge(clear: true) : b.setBridge(group: v),
              ),
            if (b.mt.remoteId != null) _chanPick(b.mt, b.mtCh, (v) => b.setBridge(mtChannel: v)),
            if (b.mc.remoteId != null) _chanPick(b.mc, b.mcCh, (v) => b.setBridge(mcChannel: v)),
            if (b.mt.remoteId != null && b.mc.remoteId != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: b.join,
                activeThumbColor: AppTheme.teal,
                title: Text(tr('Łącz też Meshtastic z MeshCore'), style: const TextStyle(color: AppTheme.text)),
                onChanged: (v) => b.setBridge(both: v),
              ),
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: AppTheme.teal.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.teal.withValues(alpha: 0.4)),
              ),
              child: Text(tr('W grupie Sensmos napisz „m tekst”, żeby poszło na kanał Meshtastic, albo „c tekst” do MeshCore. Z kanałów wiadomości przychodzą jako „M nazwa: tekst” i „C nazwa: tekst”. Most działa, gdy apka jest uruchomiona; do grupy najwyżej 20 wiadomości na godzinę.'),
                  style: const TextStyle(color: AppTheme.teal, fontSize: 13, height: 1.4)),
            ),
            if (b.onGateway.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr('Most do tej grupy działa teraz na bramie Sensmos (%s), więc telefon nie przenosi wiadomości. Kanały i rozmowy w apce działają dalej.',
                        [b.onGateway.map((k) => k == MeshKind.meshtastic ? 'Meshtastic' : 'MeshCore').join(', ')]),
                    style: const TextStyle(color: AppTheme.teal, fontSize: 12)),
              ),
            if (b.dropped > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr('Pominięte przez limit godzinowy: %s', [b.dropped]),
                    style: const TextStyle(color: AppTheme.amber, fontSize: 12)),
              ),
          ]);
        },
      );
}

/// Wybór radia z listy Bluetooth (po usłudze Meshtastic albo MeshCore).
class MeshScanScreen extends StatefulWidget {
  final MeshRadio radio;
  const MeshScanScreen({super.key, required this.radio});

  @override
  State<MeshScanScreen> createState() => _MeshScanScreenState();
}

class _MeshScanScreenState extends State<MeshScanScreen> {
  static const _scanFor = Duration(seconds: 12);
  final _results = <ScanResult>[];
  StreamSubscription? _sub;
  bool _scanning = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() { _scanning = true; _error = null; _results.clear(); });
    if (!await FlutterBluePlus.isSupported || await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      try { await FlutterBluePlus.turnOn(); } catch (_) {}
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        if (mounted) setState(() { _error = tr('Włącz Bluetooth'); _scanning = false; });
        return;
      }
    }
    await _sub?.cancel();
    _sub = widget.radio.scan(timeout: _scanFor).listen((r) {
      if (mounted) setState(() => _results..clear()..addAll(r)..sort((a, b) => b.rssi.compareTo(a.rssi)));
    });
    await Future.delayed(_scanFor);
    if (mounted) setState(() => _scanning = false);
  }

  Future<void> _pick(ScanResult r) async {
    await _sub?.cancel();
    _sub = null;
    await MeshBridge.instance.pair(widget.radio, r.device.remoteId.str);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Podłącz %s', [_kindName(widget.radio.kind)]))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(widget.radio.kind == MeshKind.meshtastic
                  ? tr('Włącz Bluetooth w radiu Meshtastic. Przy pierwszym połączeniu telefon zapyta o PIN: jest na ekranie radia (bez ekranu zwykle 123456). Apka Meshtastic nie może być w tym czasie połączona z radiem.')
                  : tr('Użyj radia MeshCore z firmware „companion radio” (BLE). Przy pierwszym połączeniu telefon może zapytać o PIN radia. Apka MeshCore nie może być w tym czasie połączona z radiem.'),
              style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.4)),
          const SizedBox(height: 12),
          if (_error != null) Text(_error!, style: const TextStyle(color: AppTheme.amber)),
          if (_scanning) const LinearProgressIndicator(color: AppTheme.teal, backgroundColor: AppTheme.surface),
          for (final r in _results)
            Card(child: ListTile(
              leading: const Icon(Icons.bluetooth, color: AppTheme.teal),
              title: Text(r.advertisementData.advName.isNotEmpty ? r.advertisementData.advName : r.device.platformName.isNotEmpty ? r.device.platformName : r.device.remoteId.str,
                  style: const TextStyle(color: AppTheme.text)),
              subtitle: Text('${r.rssi} dBm', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
              onTap: () => _pick(r),
            )),
          if (!_scanning && _results.isEmpty && _error == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(tr('Nie widzę żadnego radia. Sprawdź, czy ma włączony Bluetooth i jest blisko.'),
                  textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
            ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _scanning ? null : _scan, child: Text(tr('Szukaj ponownie'))),
        ]),
      );
}

/// Kanał radia jak rozmowa: czytanie i pisanie prosto na kanał.
class MeshChannelScreen extends StatefulWidget {
  final MeshKind kind;
  final int channel;
  final String title;
  const MeshChannelScreen({super.key, required this.kind, required this.channel, required this.title});

  @override
  State<MeshChannelScreen> createState() => _MeshChannelScreenState();
}

class _MeshChannelScreenState extends State<MeshChannelScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _busy) return;
    setState(() { _busy = true; _error = null; });
    final err = await MeshBridge.instance.say(widget.kind, widget.channel, t);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err == null ? null : tr('Radio nie przyjęło wiadomości. Sprawdź połączenie Bluetooth.');
      if (err == null) _text.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = MeshBridge.instance, r = b.radio(widget.kind), max = r.textMax;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(child: ListenableBuilder(
          listenable: b,
          builder: (_, __) {
            final list = b.messages(MeshBridge.conv(widget.kind, widget.channel)).reversed.toList();
            return list.isEmpty
                ? Center(child: Text(tr('Brak wiadomości.'), style: const TextStyle(color: AppTheme.muted)))
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final m = list[i];
                      return Align(
                        alignment: m.out ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                          decoration: BoxDecoration(
                            color: m.out ? AppTheme.teal.withValues(alpha: 0.10) : AppTheme.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: m.out ? AppTheme.teal.withValues(alpha: 0.35) : AppTheme.border),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(m.from, style: const TextStyle(color: AppTheme.teal, fontSize: 11)),
                            Text(m.text, style: const TextStyle(color: AppTheme.text, fontSize: 14, height: 1.35)),
                            Text(_hhmm(m.at), style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
                          ]),
                        ),
                      );
                    },
                  );
          },
        )),
        if (_error != null)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(_error!, style: const TextStyle(color: AppTheme.red, fontSize: 13))),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
          decoration: const BoxDecoration(color: AppTheme.surface, border: Border(top: BorderSide(color: AppTheme.border))),
          child: Row(children: [
            Expanded(child: TextField(
              controller: _text,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _send(),
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'[\x00-\x1F\x7F-\x9F]')),
                TextInputFormatter.withFunction((o, n) => utf8.encode(n.text).length <= max ? n : o),
              ],
              style: const TextStyle(color: AppTheme.text),
              decoration: InputDecoration(
                hintText: tr('Wiadomość'),
                counterText: '${utf8.encode(_text.text).length}/$max',
                isDense: true,
                filled: true,
                fillColor: AppTheme.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.border)),
              ),
            )),
            IconButton(
              onPressed: !_busy && _text.text.trim().isNotEmpty && r.link.value == MeshLink.ready ? _send : null,
              color: AppTheme.teal,
              icon: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
            ),
          ]),
        ),
      ]),
    );
  }
}
