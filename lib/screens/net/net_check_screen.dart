import 'package:flutter/material.dart';

import '../../app_shell.dart' show InboxBellSlot;
import '../../l10n.dart';
import '../../services/app_modules.dart';
import '../../services/net_check.dart';
import '../../theme.dart';
import '../settings/phone_probe_screen.dart';

/// Zakładka „Internet": test na żądanie, werdykt dom / operator, awarie operatora z UpFromWhere.
/// Działa bez noda i bez konta, więc to pierwszy ekran dla ludzi z Google Play.
class NetCheckScreen extends StatefulWidget {
  /// Uruchom test od razu po wejściu (pierwszy start z ekranu powitalnego).
  final bool autoStart;
  const NetCheckScreen({super.key, this.autoStart = false});

  /// Ustawiane przez ekran powitalny: pierwsze wejście do zakładki od razu mierzy.
  static bool startOnce = false;

  @override
  State<NetCheckScreen> createState() => _NetCheckScreenState();
}

class _NetCheckScreenState extends State<NetCheckScreen> {
  NetCheckResult? _last;
  List<NetCheckResult> _history = [];
  bool _running = false;
  int _step = 0;

  static const _stepNames = ['Router', 'Internet', 'DNS', 'Prędkość pobierania', 'Operator'];

  @override
  void initState() {
    super.initState();
    NetCheck.history().then((h) {
      if (!mounted) return;
      setState(() { _history = h; _last = h.isEmpty ? null : h.first; });
      if (widget.autoStart || NetCheckScreen.startOnce) {
        NetCheckScreen.startOnce = false;
        _run();
      }
    });
  }

  Future<void> _run() async {
    if (_running) return;
    setState(() { _running = true; _step = 0; });
    try {
      final r = await NetCheck().run(onStep: (s) { if (mounted) setState(() => _step = s); });
      final h = await NetCheck.history();
      if (!mounted) return;
      setState(() { _last = r; _history = h; });
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Internet')), actions: const [InboxBellSlot()]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr('Wolny albo brak internetu? Sprawdź w 20 sekund, czy problem jest w domu, czy u operatora.'),
            style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _running ? null : _run,
            style: FilledButton.styleFrom(
                backgroundColor: AppTheme.teal, foregroundColor: AppTheme.bg,
                padding: const EdgeInsets.symmetric(vertical: 16)),
            icon: _running
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.bg))
                : const Icon(Icons.network_check),
            label: Text(_running
                ? tr('Sprawdzam: %s…', [tr(_stepNames[_step.clamp(0, _stepNames.length - 1)])])
                : tr('Sprawdź mój internet')),
          ),
        ),
        if (_running) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(value: _step / _stepNames.length, color: AppTheme.teal,
              backgroundColor: AppTheme.card),
        ],
        const SizedBox(height: 16),
        if (_last != null) _resultCard(_last!),
        if (_last?.isp != null) _ispCard(_last!.isp!, _last!.at),
        if (_history.length > 1) _historyCard(),
        if (AppModules.all.contains(AppModules.probe)) _helpCard(),
      ]),
    );
  }

  (IconData, Color, String, String) _verdictText(NetCheckResult r) {
    final isp = r.isp?.isp ?? '';
    return switch (r.verdict) {
      NetVerdict.noNetwork => (Icons.signal_wifi_off, AppTheme.red, tr('Telefon nie ma sieci'),
          tr('Włącz Wi-Fi albo dane komórkowe i sprawdź ponownie.')),
      NetVerdict.homeRouter => (Icons.router, AppTheme.red, tr('Problem w domu: router'),
          tr('Telefon jest w Wi-Fi, ale router nie odpowiada i nie ma internetu. Uruchom router ponownie (wyłącz na 30 s).')),
      NetVerdict.noInternet => r.transport == 'mobile'
          ? (Icons.cloud_off, AppTheme.red, tr('Brak internetu w danych komórkowych'),
              tr('Telefon ma zasięg, ale internet nie odpowiada. Włącz i wyłącz tryb samolotowy, sprawdź pakiet danych albo połącz się z Wi-Fi.'))
          : r.routerOk == true
              ? (Icons.cloud_off, AppTheme.red, tr('Router działa, internetu brak'),
                  tr('Problem jest za routerem: modem, kabel albo operator. Sprawdź lampki modemu, a jeśli są w porządku, zgłoś awarię operatorowi.'))
              : (Icons.cloud_off, AppTheme.red, tr('Brak internetu przez Wi-Fi'),
                  tr('Router nie dał się sprawdzić, więc nie wiadomo, czy problem jest w domu, czy u operatora. Uruchom router ponownie (wyłącz na 30 s); jeśli nie pomoże, zgłoś awarię operatorowi.')),
      NetVerdict.ispOutage => (Icons.report, AppTheme.red, tr('Awaria u operatora'),
          isp.isEmpty
              ? tr('W okolicy inni też nie mają internetu. To nie Twój sprzęt; zostaje czekać albo zgłosić awarię.')
              : tr('%s ma awarię w Twojej okolicy. To nie Twój sprzęt; zostaje czekać albo zgłosić awarię.', [isp])),
      NetVerdict.dns => (Icons.dns, AppTheme.amber, tr('Internet jest, nie działają nazwy (DNS)'),
          r.transport == 'mobile'
              ? tr('Strony się nie otwierają, choć łącze działa. Wyłącz w telefonie „Prywatny DNS” albo ustaw dns.cloudflare.com i sprawdź ponownie.')
              : tr('Strony się nie otwierają, choć łącze działa. Jeśli w telefonie jest włączony „Prywatny DNS”, wyłącz go na próbę; inaczej uruchom router ponownie albo ustaw w nim DNS 1.1.1.1.')),
      NetVerdict.slowWifi => (Icons.wifi_2_bar, AppTheme.amber, tr('Wolno przez Wi-Fi w domu'),
          tr('Już do routera jest wolno. Podejdź bliżej routera, zmień kanał Wi-Fi albo użyj sieci 5 GHz.')),
      NetVerdict.slowIsp => r.transport == 'mobile'
          ? (Icons.speed, AppTheme.amber, tr('Wolne dane komórkowe'),
              tr('Wolno działa sieć komórkowa: zasięg albo operator. Sprawdź w innym miejscu albo przez Wi-Fi.'))
          : r.routerMs == null
              ? (Icons.speed, AppTheme.amber, tr('Wolne łącze'),
                  tr('Router nie dał się zmierzyć, więc nie wiadomo, czy wolne jest Wi-Fi, czy łącze. Podejdź bliżej routera i sprawdź ponownie; jeśli dalej wolno, to łącze albo operator.'))
              : (Icons.speed, AppTheme.amber, tr('Wolne łącze'),
                  tr('Wi-Fi w domu jest w porządku, wolno jest dalej: łącze albo operator.')),
      NetVerdict.networkChanged => (Icons.swap_horiz, AppTheme.amber, tr('Sieć zmieniła się w trakcie testu'),
          tr('Telefon przełączył się między Wi-Fi a danymi komórkowymi, więc wynik nic nie mówi. Zostań w jednej sieci i sprawdź ponownie.')),
      NetVerdict.ok => (Icons.check_circle, AppTheme.teal, tr('Internet działa'),
          r.transport == 'mobile'
              ? tr('Mierzone przez dane komórkowe. Żeby sprawdzić internet domowy, połącz się z Wi-Fi.')
              : tr('Router, łącze i DNS odpowiadają prawidłowo.')),
    };
  }

  String _ms(double? v) => v == null ? '—' : '${v.toStringAsFixed(v < 10 ? 1 : 0)} ms';
  String _loss(double? v) => (v == null || v == 0) ? '' : ' · ${tr('straty')} ${v.toStringAsFixed(0)}%';

  Widget _resultCard(NetCheckResult r) {
    final (icon, color, title, body) = _verdictText(r);
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w600))),
      ]),
      const SizedBox(height: 8),
      Text(body, style: const TextStyle(color: AppTheme.text, fontSize: 13)),
      const SizedBox(height: 12),
      _row(tr('Sieć'), switch (r.transport) {
        'wifi' => 'Wi-Fi', 'mobile' => tr('dane komórkowe'), 'ethernet' => 'Ethernet', _ => tr('brak'),
      }),
      if (r.transport == 'wifi')
        _row(tr('Router'), r.routerOk == null ? tr('nie przedstawia się') : '${_ms(r.routerMs)}${_loss(r.routerLoss)}'),
      _row(tr('Internet'), r.netOk ? '${_ms(r.netMs)}${_loss(r.netLoss)}' : tr('brak odpowiedzi')),
      _row('DNS', !r.netOk ? '—' : (r.dnsOk ? _ms(r.dnsMs) : tr('nie działa'))),
      _row(tr('Pobieranie'), r.mbps == null ? '—' : '${r.mbps!.toStringAsFixed(r.mbps! < 10 ? 1 : 0)} Mb/s'),
      const SizedBox(height: 6),
      Text(_when(r.at), style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
    ]));
  }

  Widget _ispCard(IspStatus s, DateTime at) {
    // Wynik z historii to stan z chwili testu, nie „teraz".
    final old = DateTime.now().difference(at) > const Duration(minutes: 10);
    return _card(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(s.outage ? Icons.warning_amber : Icons.verified_outlined,
            color: s.outage ? AppTheme.red : AppTheme.teal, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.isp, style: const TextStyle(color: AppTheme.text, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
              s.outage
                  ? tr(old ? 'UpFromWhere widział wtedy awarię u tego operatora%s.'
                           : 'UpFromWhere widzi teraz awarię u tego operatora%s.',
                      [[if (s.region != null && s.region!.isNotEmpty) ' (${s.region})',
                        if (s.affected != null) ', ${tr('domy')}: ${s.affected}'].join()])
                  : tr(old ? 'UpFromWhere: wtedy brak znanych awarii u tego operatora w Twojej okolicy.'
                           : 'UpFromWhere: brak znanych awarii u tego operatora w Twojej okolicy.'),
              style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          if (old)
            Text(tr('Stan z %s. Sprawdź ponownie, żeby zobaczyć aktualny.', [_when(at)]),
                style: const TextStyle(color: AppTheme.amber, fontSize: 12)),
        ])),
      ]));
  }

  Widget _historyCard() => _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Ostatnie testy'), style: const TextStyle(color: AppTheme.text, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        for (final h in _history.skip(1).take(9))
          _row(_when(h.at), _verdictText(h).$3),
      ]));

  Widget _helpCard() => _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Pomóż wykrywać awarie w okolicy'),
            style: const TextStyle(color: AppTheme.text, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(tr('Telefon może co jakiś czas mierzyć internet dla mapy awarii UpFromWhere: tylko na Wi-Fi i podczas ładowania, domyślnie wyłączone.'),
            style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () async {
              if (!AppModules.on(AppModules.probe)) {
                await AppModules.save({...AppModules.enabled.value, AppModules.probe});
              }
              if (!mounted) return;
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PhoneProbeScreen()));
            },
            child: Text(tr('Pomiary sieci'), style: const TextStyle(color: AppTheme.teal)),
          ),
        ),
      ]));

  String _when(DateTime t) {
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.day)}.${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: AppTheme.muted, fontSize: 13))),
          Flexible(child: Text(v, textAlign: TextAlign.right,
              style: const TextStyle(color: AppTheme.text, fontSize: 13))),
        ]),
      );

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppTheme.card, borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.border)),
        child: child,
      );
}
