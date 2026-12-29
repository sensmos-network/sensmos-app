import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/core_bloc.dart';
import '../../core/core_event.dart';
import '../../services/app_modules.dart';
import '../../services/wallet_service.dart';
import 'update_check.dart' show kPlayStore;
import '../../theme.dart';
import '../../l10n.dart';

/// Wybór modułów: przy pierwszym starcie (first: true, przycisk „Dalej") i w Ustawieniach.
class ModulesScreen extends StatefulWidget {
  final bool first;
  const ModulesScreen({super.key, this.first = false});
  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  late Set<String> _sel = Set.of(AppModules.enabled.value);

  static const _info = <String, (IconData, String, String)>{
    AppModules.net: (Icons.network_check, 'Internet', 'sprawdź na żądanie, czy problem z internetem jest w domu, czy u operatora'),
    AppModules.node: (Icons.sensors, 'Node', 'nody Sensmos, czujniki, LoRa, terminal i tunel'),
    AppModules.kom: (Icons.forum, 'Komunikator', 'wiadomości przez sieć Sensmos, mosty Meshtastic i MeshCore'),
    AppModules.ha: (Icons.home_outlined, 'Home Assistant', 'Sensmos Hub i integracja z Home Assistantem'),
    AppModules.pro: (Icons.engineering_outlined, 'Tryb instalatora', 'nadzór Home Assistantów klientów (Sensmos Pro), za darmo do 10 obiektów'),
    AppModules.probe: (Icons.network_check, 'Pomiary sieci', 'telefon mierzy internet dla UpFromWhere, tylko na Wi-Fi i podczas ładowania'),
  };

  void _toggle(String m, bool v) => setState(() => v ? _sel.add(m) : _sel.remove(m));

  Future<void> _done() async {
    // Komunikator potrzebuje konta (adres = tożsamość w sieci). Gość, który go włącza,
    // dostaje konto od razu, jak przy „Mam radio" na ekranie powitalnym.
    if (_sel.contains(AppModules.kom)) {
      final ws = context.read<WalletService>();
      final bloc = context.read<CoreBloc>();
      final messenger = ScaffoldMessenger.of(context);
      try {
        if (!await ws.exists()) {
          await ws.create();
          messenger.showSnackBar(SnackBar(
              duration: const Duration(seconds: 6),
              content: Text(tr(kPlayStore ? 'Konto utworzone na tym telefonie. Kopię klucza zrobisz w zakładce Konto.' : 'Konto utworzone na tym telefonie. Kopię klucza zrobisz w zakładce Portfel.'))));
          bloc.add(WalletImported());
        }
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
        return;
      }
    }
    await AppModules.save(_sel);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(tr(widget.first ? 'Co chcesz robić w Sensmosie?' : 'Moduły')),
          automaticallyImplyLeading: !widget.first,
        ),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(tr('Wybierz moduły. Schowane znikną z nawigacji, możesz je włączyć w każdej chwili w Ustawieniach.'),
              style: const TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.35)),
          const SizedBox(height: 16),
          Card(child: Column(children: [
            for (final m in AppModules.all) ...[
              if (m != AppModules.all.first) const Divider(color: AppTheme.border, height: 1),
              SwitchListTile(
                secondary: Icon(_info[m]!.$1, color: AppTheme.teal),
                title: Text(tr(_info[m]!.$2), style: const TextStyle(color: AppTheme.text)),
                subtitle: Text(tr(_info[m]!.$3), style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                activeThumbColor: AppTheme.teal,
                value: _sel.contains(m),
                onChanged: (v) => _toggle(m, v),
              ),
            ],
          ])),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _done,
            style: FilledButton.styleFrom(backgroundColor: AppTheme.teal, foregroundColor: AppTheme.bg),
            child: Text(tr(widget.first ? 'Dalej' : 'Zapisz')),
          ),
        ]),
      );
}
