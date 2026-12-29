import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../l10n.dart';
import '../../services/attest_service.dart';
import '../../services/phone_probe/probe_service.dart';
import '../../services/wallet_service.dart';
import '../../theme.dart';
import '../../util/owner_token_gate.dart';
import 'update_check.dart' show kPlayStore;

/// Telefon jako nod pomiarowy UpFromWhere: zgoda, stan i „Zmierz teraz".
class PhoneProbeScreen extends StatefulWidget {
  const PhoneProbeScreen({super.key});
  @override
  State<PhoneProbeScreen> createState() => _PhoneProbeScreenState();
}

class _PhoneProbeScreenState extends State<PhoneProbeScreen> {
  PhoneProbeStatus? _st;
  Map<String, dynamic>? _remote;
  bool _busy = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final st = await PhoneProbe.status();
    if (mounted) setState(() => _st = st);
    if (st.on) {
      final r = await PhoneProbe.remoteStatus();
      if (mounted) setState(() => _remote = r);
    }
  }

  static String _err(String? e) => switch (e) {
        null => '',
        'wifi' => tr('Czeka na Wi-Fi: pomiary idą tylko przez Wi-Fi.'),
        'charging' => tr('Czeka na ładowanie: pomiary idą tylko, gdy telefon się ładuje.'),
        'revoked' => tr('Telefon został odłączony na serwerze. Włącz pomiary ponownie.'),
        'no_wallet' => tr('Najpierw załóż konto (portfel) w apce.'),
        'disabled' => tr('Pomiary z telefonów są chwilowo wstrzymane na serwerze.'),
        'paused' => tr('Pomiary są wstrzymane. Włącz je ponownie, żeby wznowić.'),
        'bad_sig' => tr('Serwer nie przyjął podpisu. Sprawdź datę i godzinę w telefonie.'),
        'other_owner' => tr('Ten telefon jest przypisany do innego konta.'),
        'id8_taken' => tr('Serwer nie przyjął nowego klucza telefonu mimo kilku prób. Spróbuj ponownie za chwilę.'),
        'rate' => tr('Za dużo prób z tej sieci. Spróbuj za godzinę.'),
        'android_only' => tr('Na razie tylko na Androidzie.'),
        'limit' => tr('Masz już najwięcej telefonów pomiarowych na jedno konto.'),
        _ => tr('Ostatni przebieg nie przeszedł (%s). Spróbujemy ponownie.', [e]),
      };

  Future<void> _toggle(bool on) async {
    setState(() { _busy = true; _msg = null; });
    try {
      if (on) {
        final wallet = context.read<WalletService>();
        // Najpierw konto, potem pytanie o lokalizację: gość bez konta nie dostaje zbędnej zgody.
        if (!await wallet.exists()) { _msg = _err('no_wallet'); return; }
        if (!await wallet.isUnlocked()) {
          if (!mounted) return;
          final pw = await askWalletPassword(context);
          if (pw == null || pw.isEmpty) return;
          await wallet.unlock(pw);
        }
        ({String lat, String lon})? cell;
        try { cell = await AttestService.ceremonyGps(); } catch (_) {}
        await PhoneProbe.enable(wallet, cell: cell);
        _msg = tr('Włączone. Pierwszy pomiar za kilka minut, gdy telefon będzie na Wi-Fi i ładowaniu.');
      } else {
        await PhoneProbe.disable();
        _msg = tr('Wyłączone. Telefon nic więcej nie mierzy.');
      }
    } catch (e) {
      _msg = _err(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  Future<void> _now() async {
    setState(() { _busy = true; _msg = null; });
    try {
      final b = await PhoneProbe.blocker();
      if (b != null) {
        _msg = _err(b);
      } else {
        final n = await PhoneProbe.runOnce();
        final st = await PhoneProbe.status();
        _msg = st.lastErr != null ? _err(st.lastErr) : tr('Wysłano wyników: %s', [n]);
      }
    } catch (e) {
      _msg = _err('net');
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  Widget _p(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t, style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.4)),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: AppTheme.muted, fontSize: 13))),
          Text(v, style: const TextStyle(color: AppTheme.text, fontSize: 13)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final st = _st;
    final on = st?.on ?? false;
    final last = st?.lastRun;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Telefon jako nod pomiarowy'))),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          _p(tr('Telefon mierzy jakość internetu z Twojego domu dla mapy i rankingów UpFromWhere: pingi do routerów dostawców, trasy (traceroute), DNS i co kilka godzin krótki test prędkości.')),
          _p(tr('Działa tylko, gdy telefon jest na Wi-Fi i się ładuje (np. w nocy). Nie używa danych komórkowych ani baterii.')),
          _p(tr('Prywatność: telefon mierzy wyłącznie publiczne adresy w internecie, nigdy Twojej sieci domowej. Adresy z Twojej sieci nie wychodzą z telefonu, a lokalizacja jest zaokrąglana do kratki ok. 5 km.')),
          if (!kPlayStore)
            _p(tr('Telefon otrzymuje mniejszy przydział GALU niż fizyczny nod Sensmos, bo jego lokalizacji nie da się potwierdzić tak samo.')),
          const SizedBox(height: 6),
          Card(child: SwitchListTile(
            secondary: const Icon(Icons.network_check, color: AppTheme.teal),
            title: Text(tr('Włącz pomiary'), style: const TextStyle(color: AppTheme.text)),
            subtitle: Text(tr('możesz wyłączyć w każdej chwili'),
                style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
            activeThumbColor: AppTheme.teal,
            value: on,
            onChanged: _busy || st == null ? null : _toggle,
          )),
          if (_busy) const Padding(
              padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: AppTheme.teal)),
          if (_msg != null) Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_msg!, style: const TextStyle(color: AppTheme.amber, fontSize: 13))),
          if (on) ...[
            const SizedBox(height: 16),
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                _row(tr('Ostatni pomiar'), last == null ? '—'
                    : last.toLocal().toString().substring(0, 16)),
                _row(tr('Wyników w ostatnim przebiegu'), '${st?.lastSent ?? 0}'),
                _row(tr('Wyników łącznie'), '${st?.total ?? 0}'),
                if (_remote?['accepted_today'] != null)
                  _row(tr('Przyjętych dziś przez serwer'), '${_remote!['accepted_today']}'),
                if (!kPlayStore && _remote?['galu_today'] != null)
                  _row(tr('Przydział GALU dziś'), '${_remote!['galu_today']}'),
                if (st?.lastErr != null) Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_err(st!.lastErr), style: const TextStyle(color: AppTheme.amber, fontSize: 12))),
              ]),
            )),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _busy ? null : _now,
              icon: const Icon(Icons.play_arrow, color: AppTheme.teal),
              label: Text(tr('Zmierz teraz'), style: const TextStyle(color: AppTheme.teal)),
            ),
          ],
        ]),
      ),
    );
  }
}
