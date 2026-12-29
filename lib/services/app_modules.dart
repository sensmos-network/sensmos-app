import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Moduły apki wybierane przy pierwszym starcie i w Ustawieniach. Schowany moduł znika z
/// nawigacji, nic nie jest kasowane: włączenie z powrotem przywraca wszystko jak było.
/// Instalator (dawny osobny Sensmos Pro) to panel sensmos.com/pro w WebView, bez GALU i finansów,
/// więc jest dostępny także w buildzie STORE=play.
class AppModules {
  static const node = 'node';
  static const kom = 'kom';
  static const ha = 'ha';
  static const pro = 'pro';
  /// Pomiary sieci: telefon jako nod pomiarowy UpFromWhere (tylko Wi-Fi + ładowanie).
  /// Domyślnie wyłączony: włączenie modułu tylko pokazuje ekran, pomiary rusza osobna zgoda.
  static const probe = 'probe';
  /// „Internet": test łącza na żądanie (dom czy operator), bez noda i bez konta.
  static const net = 'net';
  static const all = [net, node, kom, ha, pro, probe];
  /// Domyślnie jak przed modułami: wszystko oprócz instalatora, plus test internetu.
  static const defaults = {net, node, kom, ha};

  static const _key = 'app_modules';
  static const _chosenKey = 'app_modules_chosen';
  /// Moduł „Internet" doszedł w 1.7.5: u ludzi z zapisanym wyborem dokładamy go raz.
  static const _netAddedKey = 'app_modules_net_added';

  static final ValueNotifier<Set<String>> enabled = ValueNotifier(Set.of(defaults));
  /// Czy człowiek już raz wybrał moduły (ekran wyboru tylko przy pierwszym starcie).
  static bool chosen = false;

  static bool on(String m) => enabled.value.contains(m);

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_key);
      if (list != null) enabled.value = list.where(all.contains).toSet();
      chosen = p.getBool(_chosenKey) ?? false;
      if (list != null && !(p.getBool(_netAddedKey) ?? false)) {
        enabled.value = {...enabled.value, net};
        await p.setStringList(_key, enabled.value.toList());
      }
      await p.setBool(_netAddedKey, true);
    } catch (_) {}
  }

  static Future<void> save(Set<String> mods) async {
    enabled.value = mods.where(all.contains).toSet();
    chosen = true;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key, enabled.value.toList());
      await p.setBool(_chosenKey, true);
    } catch (_) {}
  }
}
