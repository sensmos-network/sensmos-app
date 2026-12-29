import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n_pt.dart';

/// Lekka lokalizacja: klucz = polski tekst źródłowy, mapy nadpisań per język.
/// Domyślnie język z systemu (pl → polski, de → niemiecki, inne → angielski);
/// użytkownik może wymusić w ustawieniach ('pl'/'en'/'de'/'system').
/// Fallback brakującego wpisu: język → EN → klucz (PL).
/// Interpolacja: w kluczu `%s`, podmieniane kolejno z [args].
///
/// Użycie:
///   tr('Portfel')                       → "Wallet" (EN) / "Portfel" (PL)
///   tr('Saldo: %s GALU', [balance])     → "Balance: 12 GALU"
///
/// NOWY JĘZYK = mapa `_xxMap` + wpis w `_langMaps` + case w `_apply()`
/// + opcja w ustawieniach + Locale w main.dart.
class L10n {
  static String _lang = 'pl'; // rozwiązany: 'pl' | 'en' | 'de'
  static String _mode = 'system'; // 'system' | 'pl' | 'en' | 'de'
  static final ValueNotifier<int> notifier =
      ValueNotifier(0); // wymusza rebuild UI

  static Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      _mode = p.getString('lang') ?? 'system';
    } catch (_) {
      _mode = 'system';
    }
    _apply();
  }

  static void _apply() {
    _lang = switch (_mode) {
      'pl' || 'en' || 'de' || 'pt' => _mode,
      _ => switch (PlatformDispatcher.instance.locale.languageCode) {
          'pl' => 'pl',
          'de' => 'de',
          'pt' => 'pt',
          _ => 'en',
        },
    };
  }

  static String get mode => _mode;
  static String get lang => _lang;
  static bool get isEn => _lang != 'pl'; // legacy (stare użycia binarne)

  static Future<void> setMode(String mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('lang', mode);
    } catch (_) {}
    notifier.value++; // przebuduj całą apkę
  }
}

const Map<String, Map<String, String>> _langMaps = {
  'en': _enMap,
  'de': _deMap,
  'pt': ptMap
};

String tr(String pl, [List<Object?> args = const []]) {
  var s =
      L10n.lang == 'pl' ? pl : (_langMaps[L10n.lang]?[pl] ?? _enMap[pl] ?? pl);
  for (final a in args) {
    s = s.replaceFirst('%s', '$a');
  }
  return s;
}

/// Nadpisania angielskie. Brak wpisu → pokazujemy klucz (PL).
const Map<String, String> _enMap = {
  "Odbierz na sensmos.com/my": "Claim on sensmos.com/my",
  "GALU NA POLYGONIE": "GALU ON POLYGON",
  "Odbiór przydziału i przelewy GALU są w panelu sensmos.com/my, przez MetaMask. Żeby MetaMask miał ten sam adres, dodaj do niego klucz z „Zapisz kopię zapasową” poniżej.": "Claiming your allocation and GALU transfers are in the sensmos.com/my panel, through MetaMask. To give MetaMask the same address, add the key from “Save a backup (private key)” below.",
  "Otwórz sensmos.com/my": "Open sensmos.com/my",
  "Zerwane połączenie — wracam tam, gdzie skończyło":
      "Connection dropped — carrying on where it stopped",
  // ── Store: wybór liczby kopii + odparowanie (1.5.74) ──
  "Ile kopii": "Number of copies",
  "%s · zalecane": "%s · recommended",
  "Host, który zamilknie, wypada z pakietu dopiero po trzech dobach i dopiero wtedy kopia odbudowuje się gdzie indziej. Przy dwóch kopiach plik wisi przez ten czas na jednym dysku, przy trzech — na dwóch.":
      "A host that goes quiet only drops out of the package after three days, and only then is the copy rebuilt elsewhere. With two copies the file hangs on a single disk for that time; with three, on two.",
  "Odbudowa: %s z %s kopii na miejscu": "Rebuilding: %s of %s copies in place",
  "Zmieniam liczbę kopii…": "Changing the number of copies…",
  "Twoje pliki szyfruje telefon kluczem z portfela. Sprzedawcy trzymają szyfrogram u różnych właścicieli i nie mogą go odczytać.":
      "Your phone encrypts every file with a key from your wallet. The sellers hold ciphertext, at different owners, and cannot read it.",
  "Dostęp znika natychmiast. Urządzenie nie wejdzie już na to konto, dopóki nie sparujesz go od nowa.":
      "Access is gone at once. The device cannot get back into this account until you pair it again.",
  "Ten folder jest pusty": "This folder is empty",
  "Wróć wyżej": "Back up one level",
  "plików: %s": "%s files",
  "Wczytuję nazwy: %s z %s": "Reading names: %s of %s",
  "Nowy folder": "New folder",
  "zdjęcia": "photos",
  "Folder mieszka w zaszyfrowanej nazwie pliku — serwer go nie widzi. Powstanie razem z pierwszym plikiem, który tu wyślesz.":
      "A folder lives inside the encrypted file name \u2014 the server never sees it. It comes into being with the first file you send here.",
  "Przejdź": "Go",
  "Pokaż więcej (%s)": "Show %s more",
  // ── Node alias/tag (1.5.49) ──
  "Nazwa / tag noda": "Node name / tag",
  "Twoja etykieta, żeby łatwiej rozpoznać node — np. Garaż albo Router.":
      "Your own label to recognise the node — e.g. Garage or Router.",
  // ── Portfel: hasło / wysyłka / QR / przebudowa salda (1.5.48) ──
  "W SENSMOS": "IN SENSMOS",
  "Otrzymane GALU — do odbioru na portfel on-chain albo do wykorzystania na usługi (Store, LoRa).":
      "GALU received — claim to your on-chain wallet or spend on services (Store, LoRa).",
  "Odbiór wymaga POL na gaz — patrz portfel on-chain poniżej.":
      "Claiming needs POL for gas — see the on-chain wallet below.",
  "Przenosi GALU z portfela on-chain do Sensmos — na opłacanie usług (Store, LoRa).":
      "Moves GALU from your on-chain wallet into Sensmos — to pay for services (Store, LoRa).",
  "Twoje własne środki na portfelu. Nie płacą za usługi — do tego służy Wpłata.":
      "Your own funds, on-chain. They don't pay for services — use Deposit for that.",
  "Otrzymane": "Received",
  "Wydane": "Spent",
  "PORTFEL ON-CHAIN (Polygon)": "ON-CHAIN WALLET (Polygon)",
  "Wyślij": "Send",
  "Wyślij %s": "Send %s",
  "Brak %s w portfelu": "No %s in wallet",
  "Za mało POL — zostaw rezerwę na gas":
      "Not enough POL — leave a reserve for gas",
  "Nieprawidłowy adres odbiorcy": "Invalid recipient address",
  "Podaj kwotę": "Enter an amount",
  "Za mało POL na gas — dopłać POL, aby wysłać":
      "Not enough POL for gas — top up POL to send",
  "Poprzednia transakcja jeszcze czeka w sieci — spróbuj za kilka minut.":
      "Your previous transaction is still waiting in the network — try again in a few minutes.",
  "Za mało POL na opłatę sieci.":
      "Not enough POL to pay the network fee.",
  "Opłaty w sieci Polygon właśnie skoczyły — spróbuj ponownie za chwilę.":
      "Polygon network fees just spiked — try again in a moment.",
  "Sieć nie potwierdziła transakcji w 90 s — sprawdź saldo za kilka minut.":
      "The network did not confirm the transaction within 90 s — check your balance in a few minutes.",
  "Wysyłanie…": "Sending…",
  "Wysłano %s %s": "Sent %s %s",
  "Transakcja odrzucona przez kontrakt": "Transaction reverted",
  "Adres odbiorcy (0x…)": "Recipient address (0x…)",
  "Skanuj QR": "Scan QR",
  "W kodzie QR nie ma poprawnego adresu": "The QR code has no valid address",
  "Gas zapłacisz w POL. Wysyłka jest nieodwracalna — sprawdź adres.":
      "Gas is paid in POL. The transfer is irreversible — check the address.",
  "Zostawiam 0.1 POL na gas. Wysyłka jest nieodwracalna — sprawdź adres.":
      "0.1 POL is kept for gas. The transfer is irreversible — check the address.",
  "Potwierdź wysyłkę": "Confirm transfer",
  "Wysyłasz %s %s": "You're sending %s %s",
  "na adres:": "to address:",
  "Tej operacji NIE można cofnąć.": "This operation CANNOT be undone.",
  "Za mało POL — odbiór przydziału (claim) wymaga gazu. Wpłać POL na adres portfela (QR na górze).":
      "Not enough POL — claiming your allocation needs gas. Send POL to your wallet address (QR at the top).",
  "Zeskanuj adres (QR)": "Scan address (QR)",
  "Skieruj aparat na kod QR z adresem portfela":
      "Point the camera at a QR code with a wallet address",
  "Hasło portfela": "Wallet password",
  "Zalecane": "Recommended",
  "Klucz zaszyfrowany hasłem. Zapomniane hasło zresetujesz przy nodzie (tryb serwisowy + PIN).":
      "Key encrypted with a password. Reset a forgotten password at your node (service mode + PIN).",
  "Zaszyfruj klucz hasłem — chroni środki, gdyby ktoś wykradł dane aplikacji. Zapomniane hasło zresetujesz przy nodzie.":
      "Encrypt the key with a password — it protects your funds if someone steals the app's data. Reset a forgotten password at your node.",
  "Włącz hasło": "Enable password",
  "Wyłącz hasło": "Disable password",
  "Ustaw hasło portfela": "Set a wallet password",
  "Powtórz hasło": "Repeat password",
  "Zapamiętaj PIN swojego noda — to jedyna droga odzysku, jeśli zapomnisz hasła.":
      "Remember your node's PIN — it's the only way to recover if you forget the password.",
  "Hasła nie są takie same": "Passwords don't match",
  "Hasło włączone — portfel zaszyfrowany.":
      "Password enabled — wallet encrypted.",
  "Wyłączyć hasło?": "Disable password?",
  "Klucz wróci do ochrony samego telefonu. Podaj obecne hasło.":
      "The key will fall back to phone-only protection. Enter your current password.",
  "Hasło wyłączone.": "Password disabled.",
  "Twoje pliki szyfruje klucz z portfela, więc bez odblokowania nie ma czym ich otworzyć ani sprawdzić miejsca w sieci.":
      "Your files are encrypted with a key from your wallet, so without unlocking there is nothing to open them with — or to check the space in the network.",
  "Odblokuj portfel": "Unlock wallet",
  "Portfel jest chroniony hasłem. Podaj je, aby wykonywać operacje.":
      "The wallet is password-protected. Enter it to perform operations.",
  "Zapomniałem": "Forgot",
  "Odzyskaj portfel z noda (Ustawienia noda → tryb serwisowy Bluetooth) — to zresetuje hasło.":
      "Recover your wallet from the node (Node settings → Bluetooth service mode) — this resets the password.",
  "Portfel zablokowany": "Wallet locked",
  "Podaj hasło, aby odblokować portfel.":
      "Enter your password to unlock the wallet.",
  "Zapomniałem hasła": "I forgot my password",
  "Portfel zablokowany — odblokuj hasłem, aby wykonać operację.":
      "Wallet locked — unlock with your password to perform the operation.",
  "Błędne hasło": "Wrong password",
  "Kopia zapasowa i odzysk": "Backup and recovery",
  "zapisz klucz offline albo odzyskaj portfel":
      "save the key offline or recover the wallet",
  "Zapisz kopię zapasową": "Save a backup (private key)",
  "to klucz prywatny portfela — zapisz go offline na wypadek utraty telefonu i noda":
      "this is your wallet's private key — store it offline in case you lose your phone and node",
  "Zapisz klucz prywatny portfela": "Save your wallet's private key",
  "Kopia zapasowa to klucz prywatny Twojego portfela. Bez niej usunięcie aplikacji, reset albo utrata telefonu może oznaczać utratę GALU.":
      "The backup is your wallet's private key. Without it, uninstalling the app, a reset or losing your phone can mean losing your GALU.",
  "Odzyskaj portfel z kopii": "Recover wallet from backup",
  "wpisz zapisany klucz — tylko jeśli sam go stworzyłeś":
      "enter a saved key — only if you created it yourself",
  "Wpisz klucz z własnej kopii zapasowej, aby odzyskać portfel. Rób to tylko na swoim telefonie i tylko kluczem, który sam stworzyłeś.":
      "Enter the key from your own backup to recover the wallet. Do this only on your own phone and only with a key you created yourself.",
  "Przepisz na kartkę i schowaj. To Twoja kopia zapasowa na wypadek utraty telefonu — nie służy do wklejania w innych aplikacjach.":
      "Write it on paper and store it safely. It's your backup in case you lose your phone — not for pasting into other apps.",
  "⚠️ To jest klucz do Twoich środków. NIKT — ani my, ani żadna strona, giełda czy „pomoc na forum\" — nie ma prawa Cię o niego prosić. Nie wysyłaj go, nie wklejaj online, nie rób zdjęcia. Zapisz go na papierze i trzymaj offline.":
      "⚠️ This is the key to your funds. NO ONE — not us, not any website, exchange, or 'forum helper' — has the right to ask for it. Don't send it, don't paste it online, don't photograph it. Write it on paper and keep it offline.",

  // ── RemoteTerminal / Panel (auto) ──
  "Łączę z relayem…": "Connecting to relay…",
  "Brak portfela w apce": "No wallet in the app",
  "Node jest offline — nie połączysz się z nim, dopóki nie wróci do sieci.":
      "Node is offline — you can't connect until it's back online.",
  "Remote access WŁĄCZONY — ten node będzie rzadziej wybierany do monitorów":
      "Remote access ON — this node will be chosen less often for monitors",
  "Otwieram tunel → %s:%s…": "Opening tunnel → %s:%s…",
  "Sesja zakończona": "Session ended",
  "Rozłączono": "Disconnected",
  "Terminal": "Terminal",
  "Rozłącz": "Disconnect",
  "Remote access na nodzie": "Remote access on the node",
  "Pozwala łączyć się z urządzeniami w sieci noda. Włączony node jest rzadziej wybierany do monitorów.":
      "Lets you connect to devices on the node's network. An enabled node is chosen less often for monitors.",
  "Host w sieci noda": "Host on the node's network",
  "Port": "Port",
  "Użytkownik SSH": "SSH user",
  "Hasło SSH": "SSH password",
  "SSH jest szyfrowany end-to-end — node i nasze serwery przekazują tylko zaszyfrowane bajty.":
      "SSH is end-to-end encrypted — the node and our servers only relay encrypted bytes.",
  "Połącz": "Connect",
  "Najpierw włącz remote access powyżej.": "Enable remote access above first.",
  "Podaj PIN noda": "Enter node PIN",
  "Integracje": "Integrations",
  "Dodaj integrację": "Add integration",
  "Odpiąć integrację?": "Remove integration?",
  "Odepnij": "Remove",
  "Wymaga FW > 0.70": "Requires FW > 0.70",
  "Wszystko już podpięte": "Everything already added",
  "Usuń node z sieci": "Remove node from network",
  "Integracje wymagają noda online (połączonego z chmurą).":
      "Integrations require the node online (connected to the cloud).",
  "Panel HA": "HA Panel",
  "Ustawienia HA": "HA settings",
  "Home Assistant": "Home Assistant",
  "Host HA (IP w sieci noda)": "HA host (IP on node's network)",
  "Long-lived token": "Long-lived token",
  "Podaj host i token": "Enter host and token",
  "Podłącz HA w sieci noda przez tunel. Użyj wewnętrznego adresu HTTP (np. 192.168.1.10:8123) — tunel i tak szyfruje.":
      "Connect to HA on the node's network via the tunnel. Use the internal HTTP address (e.g. 192.168.1.10:8123) — the tunnel encrypts anyway.",
  "Token wygenerujesz w HA: Profil → Long-Lived Access Tokens.":
      "Generate the token in HA: Profile → Long-Lived Access Tokens.",
  "Usuń integrację": "Remove integration",
  "Pokaż": "Show",
  "Ukryj": "Hide",
  "Łączę z HA…": "Connecting to HA…",
  "Node jest offline — wróci, gdy odzyska sieć.":
      "Node is offline — it'll return once it regains network.",
  "HA nie odpowiada — sprawdź adres i token":
      "HA not responding — check address and token",
  "Pusty dashboard": "Empty dashboard",
  "Dodaj kafelek": "Add tile",
  "Nie udało się pobrać encji": "Couldn't fetch entities",
  "Szukaj encji…": "Search entities…",
  "Nazwa kafelka": "Tile name",
  "Odśwież encje z HA": "Refresh entities from HA",
  "Zły PIN — remote access nie włączony":
      "Wrong PIN — remote access not enabled",
  "Remote access wyłączony": "Remote access off",
  "Połączenie zerwane — dotknij „Spróbuj ponownie\".":
      "Connection lost — tap \"Try again\".",
  "Spróbuj ponownie": "Try again",
  "W tej sieci": "On this network",
  "Zdalny terminal": "Remote terminal",
  "Dostępne zawsze": "Always available",
  "Terminal wymaga noda online (połączonego z chmurą).":
      "Terminal requires the node to be online (connected to the cloud).",
  "Sieć lokalna (tylko w sieci noda)":
      "Local network (only on the node's network)",
  "Ustaw lokalizację (BLE + GPS)": "Set location (BLE + GPS)",
  "Połącz telefon z siecią WiFi noda, żeby zobaczyć encje i zmienić ustawienia.":
      "Connect your phone to the node's WiFi to see entities and change settings.",
  "Ten node nie jest dodany lokalnie — połącz się z jego siecią i dodaj go, by konfigurować.":
      "This node isn't added locally — connect to its network and add it to configure it.",
  "Online": "Online",
  "Z lokalizacją": "With location",
  "online": "online",
  // ── Self-update ──────────────────────────────────────────────
  "Sprawdź aktualizację": "Check for updates",
  "nowa wersja i lista zmian": "new version and changelog",
  "Masz najnowszą wersję (%s)": "You're on the latest version (%s)",
  "Dostępna aktualizacja %s": "Update %s available",
  "Dostępna wersja beta %s": "Beta version %s available",
  "Później": "Later",
  "Pobierz": "Download",
  "Nie udało się sprawdzić aktualizacji": "Couldn't check for updates",
  // ── Wspólne ──────────────────────────────────────────────────
  "Anuluj": "Cancel",
  "Zapisz": "Save",
  "Usuń": "Delete",
  "Zamknij": "Close",
  "Kopiuj": "Copy",
  "Edytuj": "Edit",
  "Dalej": "Next",
  "Błąd": "Error",
  "błąd": "error",
  "Błąd: %s": "Error: %s",
  "Błąd %s": "Error %s",
  "Błąd ładowania: %s": "Loading error: %s",
  "Błędny PIN": "Wrong PIN",
  "PIN noda": "Node PIN",
  "Skanowanie...": "Scanning...",
  "Łączę...": "Connecting...",
  "JAK TO DZIAŁA": "HOW IT WORKS",
  "Ustawienia": "Settings",
  "Język": "Language",
  "wymuś język aplikacji": "force app language",
  "Systemowy": "System",
  "Logi": "Logs",
  "błędy i zdarzenia aplikacji": "app errors and events",
  "Skopiowano logi": "Logs copied",
  "Brak logów": "No logs",
  "Nie odpowiada (offline?)": "Not responding (offline?)",
  "Poza siecią": "Off network",
  "Błędna odpowiedź noda": "Bad node response",
  "Niedostępny": "Unavailable",
  "Nody": "Nodes",
  "Encje": "Entities",
  "Skrypty": "Scripts",
  "Akcje": "Actions",
  "Odebrane": "Inbox",
  "Wymagane": "Required",
  "Wyczyść": "Clear",

  // ── Portfel ──────────────────────────────────────────────────
  "Portfel": "Wallet",
  "Wpłać GALU na nody": "Deposit GALU to nodes",
  "Za mało GALU w portfelu": "Not enough GALU in wallet",
  "Zatwierdzanie GALU (approve)…": "Approving GALU…",
  "Approve nie powiodło się": "Approve failed",
  "Wpłacanie…": "Depositing…",
  "Wpłacono %s GALU": "Deposited %s GALU",
  "Wpłata odrzucona przez kontrakt": "Deposit reverted",
  "Brak przydziału": "No allocation",
  "Przydział z epoki %s już odebrany": "Allocation for epoch %s already claimed",
  "Odbieranie przydziału…": "Claiming your allocation…",
  "Odebrano przydział (epoka %s)": "Allocation claimed (epoch %s)",
  "Odbiór odrzucony przez kontrakt": "Claim reverted",
  "Brak nodów — eksport wymaga PIN-u noda":
      "No nodes — export requires a node PIN",
  "Brak połączenia z żadnym nodem": "No connection to any node",
  "ADRES PORTFELA": "WALLET ADDRESS",
  "Adres skopiowany": "Address copied",
  "SALDO W SIECI (GALU)": "NETWORK BALANCE (GALU)",
  "Do wydania na nody": "Available for nodes",
  "Do odebrania (claim)": "Claimable",
  "Wypłata w toku": "Claim in progress",
  "Wpłata w toku": "Deposit in progress",
  "Otrzymane (przydziały)": "Received (allocations)",
  "Wpłacone (Twój kapitał)": "Deposited (your funds)",
  "Zdeponowane": "Deposited",
  "Odebrano": "Claimed",
  "Odbierz (Claim)": "Claim",
  "Wpłać (Deposit)": "Deposit",
  "SALDO ON-CHAIN (Polygon)": "ON-CHAIN BALANCE (Polygon)",
  "GALU w portfelu": "GALU in wallet",
  "POL (gas)": "POL (gas)",
  "Za mało POL — transakcje (claim/deposit) wymagają gazu. Wpłać POL na adres portfela (QR powyżej).":
      "Not enough POL — transactions (claim/deposit) require gas. Send POL to your wallet address (QR above).",
  "Za mało POL — odbiór przydziału (claim) wymaga gazu. Wpłać POL na adres portfela (QR powyżej).":
      "Not enough POL — claiming your allocation requires gas. Send POL to your wallet address (QR above).",
  "Eksportuj klucz (MetaMask)": "Export key (MetaMask)",
  "wymaga PIN-u dowolnego Twojego noda":
      "requires the PIN of any of your nodes",
  "Dostępne: %s (MAX)": "Available: %s (MAX)",
  "Odblokuj": "Unlock",
  "Klucz prywatny": "Private key",
  "⚠️ Nigdy nikomu nie pokazuj tego klucza. Kto go ma, kontroluje portfel i wszystkie GALU.":
      "⚠️ Never show this key to anyone. Whoever has it controls the wallet and all GALU.",
  "MetaMask → Importuj konto → Private Key → wklej.":
      "MetaMask → Import account → Private Key → paste.",
  "Klucz skopiowany": "Key copied",
  "Odbiór POL / GALU": "Receive POL / GALU",
  "Wyślij POL na ten adres (gas na transakcje)":
      "Send POL to this address (gas for transactions)",
  "Kopiuj adres": "Copy address",

  // ── Skrypty ──────────────────────────────────────────────────
  "Usuń skrypt": "Delete script",
  "Skrypty wykonywane lokalnie na nodzie — uruchamiane przez akcje wiadomości.":
      "Scripts run locally on the node — triggered by message actions.",
  "Skrypty wykonywane lokalnie na nodzie — przez akcje wiadomości, cyklicznie (interwał) albo przyciskiem Uruchom.":
      "Scripts run locally on the node — via message actions, on a schedule (interval) or with the Run button.",
  "Pętla zatrzymana.": "Loop stopped.",
  "Pętla uruchomiona.": "Loop started.",
  "Skrypt wykonany.": "Script executed.",
  "co %s": "every %s",
  "wstrzymany": "paused",
  "Stop": "Stop",
  "Start": "Start",
  "Interwał (sekundy)": "Interval (seconds)",
  "Puste lub 0 = skrypt odpalany tylko wyzwalaczem albo przyciskiem Uruchom. Wartość (min 60) = chodzi w pętli co N sekund — start i stop przyciskiem na liście. Pętlę może mieć jeden skrypt.":
      "Empty or 0 = the script runs only from a trigger or the Run button. A value (min 60) = it runs in a loop every N seconds — start and stop with the button on the list. Only one script can have a loop.",
  "Brak skryptów. Dodaj przyciskiem +": "No scripts. Add one with +",
  "Kroki: %s": "Steps: %s",
  "Edytuj skrypt": "Edit script",
  "Nowy skrypt": "New script",
  "Dodaj krok (%s/%s)": "Add step (%s/%s)",
  "KROK %s": "STEP %s",
  "WARUNEK (opcjonalnie)": "CONDITION (optional)",
  "BODY TEMPLATE (opcjonalnie)": "BODY TEMPLATE (optional)",
  "TYTUŁ": "TITLE",
  "TREŚĆ": "BODY",
  "Wartość: {{pub.grid_v}}": "Value: {{pub.grid_v}}",
  "DEVICE ID ODBIORCY": "RECIPIENT DEVICE ID",
  "PAYLOAD (opc.)": "PAYLOAD (opt.)",
  "WYRAŻENIE": "EXPRESSION",
  "ZAPISZ DO": "STORE TO",
  "ZAPISZ DO (opc.)": "STORE TO (opt.)",
  "JSON PATH (opc.)": "JSON PATH (opt.)",
  "ENCJA": "ENTITY",
  "FUNKCJA": "FUNCTION",
  "PRÓBKI": "SAMPLES",

  // ── Akcje wiadomości / wiadomości ────────────────────────────
  "Usuń akcję": "Delete action",
  "Brak akcji. Dodaj przyciskiem +": "No actions. Add one with +",
  "Automatyczne akcje wykonywane, gdy node odbierze wiadomość o podanym ID (albo \"*\" dla wszystkich).":
      "Automatic actions run when the node receives a message with the given ID (or \"*\" for all).",
  "ID wiadomości triggera — \"alarm\", \"update\", \"*\" = wszystkie":
      "Trigger message ID — \"alarm\", \"update\", \"*\" = all",
  "powiadomienie na telefon (tytuł/treść; {{from}}, {{payload}})":
      "phone notification (title/body; {{from}}, {{payload}})",
  "URL do wywołania HTTP POST z payloadem wiadomości":
      "URL to call via HTTP POST with the message payload",
  "Zapisz encje z payloadu jako {prefix}.entity_id na nodzie":
      "Store payload entities as {prefix}.entity_id on the node",
  "ID skryptu do uruchomienia przy odebraniu wiadomości":
      "Script ID to run when the message is received",
  "Edytuj akcję": "Edit action",
  "Nowa akcja": "New action",
  "alarm, update, * (wszystkie)": "alarm, update, * (all)",
  "POWIADOMIENIE": "NOTIFICATION",
  "Tytuł — np. Od {from}": "Title — e.g. From {from}",
  "Treść — np. {message}": "Body — e.g. {message}",
  "msg  →  zapisze jako msg.*": "msg  →  stored as msg.*",
  "ID skryptu do uruchomienia": "Script ID to run",
  "Brak wiadomości w skrzynce.": "No messages in the inbox.",
  "· %s nieprzeczytanych": "· %s unread",
  "od: %s": "from: %s",
  "(brak payloadu)": "(no payload)",

  // ── Setup / Onboarding ───────────────────────────────────────
  "Włącz Bluetooth": "Turn on Bluetooth",
  "Lokalizacja (GPS) jest wyłączona — na Androidzie 11 i starszych jest wymagana do skanowania Bluetooth.":
      "Location (GPS) is off — on Android 11 and older it is required for Bluetooth scanning.",
  "Wpisz nazwę sieci WiFi": "Enter WiFi network name",
  "Łączenie przez BLE...": "Connecting via BLE...",
  "Łączenie z nodem...": "Connecting to node...",
  "Autoryzacja BLE...": "BLE authorization...",
  "Brak nonce — aktualizuj firmware": "No nonce — update firmware",
  "Zły PIN — sprawdź kod ustawiony na urządzeniu":
      "Wrong PIN — check the code set on the device",
  "Nie udało się połączyć z nodem przez Bluetooth. Upewnij się, że node jest w trybie konfiguracji (przytrzymaj przycisk ~3 s), podejdź bliżej i przełącz Bluetooth. Jeśli resetowałeś node — wróć do skanowania, bo ma teraz nową nazwę.":
      "Couldn't connect to the node over Bluetooth. Make sure the node is in setup mode (hold the button ~3 s), move closer and toggle Bluetooth. If you reset the node, go back to scanning — it now has a new name.",
  "Wpisz PIN urządzenia": "Enter the device PIN",
  "Autoryzacja nieudana": "Authorization failed",
  "Sprawdzam portfel...": "Checking wallet...",
  "Odzyskiwanie portfela z noda...": "Restoring wallet from node...",
  "Brak kopii na nodzie": "No backup on node",
  "Tworzę nowy portfel...": "Creating new wallet...",
  "Podpisywanie challenge...": "Signing challenge...",
  "Łączę z WiFi przez node...": "Connecting to WiFi via node...",
  "Łączę z nodem przez sieć...": "Connecting to node over network...",
  "Podłącz urządzenie": "Connect device",
  "Szukam...": "Searching...",
  "Znalezione urządzenia": "Found devices",
  "Brak urządzeń.\nUpewnij się, że node jest w trybie konfiguracji.":
      "No devices.\nMake sure the node is in setup mode.",
  "Podaj dane WiFi": "Enter WiFi credentials",
  "Nazwa sieci WiFi (SSID)": "WiFi network name (SSID)",
  "Hasło WiFi": "WiFi password",
  "PIN noda (zapisany w urządzeniu)": "Node PIN (set on the device)",
  "Konfiguruj": "Configure",
  "← Wróć do skanowania": "← Back to scanning",
  // ── Odtwarzanie ID noda (po reflashu) ──
  "Odtwórz ID noda": "Restore node ID",
  "Ta płytka przejmie ID i historię wybranego noda offline (np. po reflashu).":
      "This board takes over the ID and history of the selected offline node (e.g. after a reflash).",
  "Odtwarzam poprzednie ID noda...": "Restoring the node's previous ID...",
  "Ta płytka ma za stary firmware, żeby odtworzyć ID. Zaflashuj najnowszy firmware na sensmos.com/flash i spróbuj ponownie.":
      "This board's firmware is too old to restore an ID. Flash the latest firmware at sensmos.com/flash and try again.",
  "Ta płytka nie umie odtworzyć ID (firmware: %s). Zaflashuj najnowszy firmware na sensmos.com/flash i spróbuj ponownie.":
      "This board can't restore an ID (firmware: %s). Flash the latest firmware at sensmos.com/flash and try again.",
  "Usunięto nieaktywny wpis %s (node po reflashu)":
      "Removed stale entry %s (reflashed node)",
  "Nie udało się zarejestrować noda": "Failed to register node",
  "Urządzenie się resetuje — zaczekaj i spróbuj ponownie.":
      "The device is resetting — wait and try again.",
  "Może potrwać do 30 sekund": "May take up to 30 seconds",
  "Gotowe!": "Done!",
  "Przejdź do panelu (%s)": "Go to dashboard (%s)",
  "Przejdź do panelu": "Go to dashboard",
  "Twoje urządzenia. Twoje dane. Twoja sieć.":
      "Your devices. Your data. Your network.",
  "Podłącz czujnik i monitoruj okolicę":
      "Connect a sensor and monitor your area",
  "Wymieniaj dane z sąsiadami": "Exchange data with neighbors",
  "Alerty na telefon": "Alerts on your phone",
  "Połącz node": "Connect node",
  "Portfel powstaje przy pierwszym nodzie albo jest odzyskiwany z noda przez Bluetooth.":
      "The wallet is created with your first node or restored from a node via Bluetooth.",

  // ── Ustawienia noda ──────────────────────────────────────────
  "Ustawienia noda": "Node settings",
  "odebrane wiadomości na nodzie": "messages received on the node",
  "akcje na odebrane wiadomości (webhook, encje)":
      "actions on received messages (webhook, entities)",
  "automatyzacje noda": "node automations",
  "Lokalizacja": "Location",
  "współrzędne noda": "node coordinates",
  "Lokalizacja noda": "Node location",
  "Integracja (webhook)": "Integration (webhook)",
  "URL wywoływany przy zdarzeniach noda": "URL called on node events",
  "Zaufanie (trust)": "Trust",
  "ceremonia potwierdzająca fizyczne urządzenie":
      "ceremony confirming the physical device",
  "Zmień PIN": "Change PIN",
  "PIN dostępu do noda": "node access PIN",
  "Tryb serwisowy (Bluetooth)": "Service mode (Bluetooth)",
  "zmiana WiFi / odzyskiwanie portfela": "change WiFi / recover wallet",
  "Usuń node z listy": "Remove node from list",
  "Usuwa node tylko z tej apki": "Removes the node only from this app",
  "Usuń node z sieci (permanentnie)": "Delete node from network (permanent)",
  "Kasuje node i wszystkie jego dane z SENSMOS. Możesz go później dodać ponownie (onboarding przez Bluetooth). Otrzymane GALU zostają w Twoim portfelu.":
      "Removes the node and all its data from SENSMOS. You can add it back later (Bluetooth onboarding). GALU received stays in your wallet.",
  "Usunąć node z sieci?": "Delete node from network?",
  "Node %s i WSZYSTKIE jego dane zostaną trwale usunięte z SENSMOS. Możesz go później dodać ponownie (onboarding przez Bluetooth). Otrzymane GALU pozostają w Twoim portfelu.":
      "Node %s and ALL its data will be permanently removed from SENSMOS. You can add it back later (Bluetooth onboarding). GALU received stays in your wallet.",
  "Usuń permanentnie": "Delete permanently",
  "Node usunięty z sieci": "Node deleted from network",
  "Błąd usuwania: %s": "Delete error: %s",
  "Brak portfela": "No wallet",
  "Importujesz INNY portfel (%s) niż obecny (%s).\n\nTwoje nody pozostaną przypisane do obecnego portfela, dopóki nie dodasz ich ponownie przez Bluetooth (to zmieni właściciela i wymaga ponownej weryfikacji — bez resetu urządzenia). Otrzymane GALU zostają przy portfelu, który je otrzymał.":
      "You are importing a DIFFERENT wallet (%s) than the current one (%s).\n\nYour nodes stay assigned to the current wallet until you re-add them over Bluetooth (that changes the owner and requires re-verification — no device reset). GALU received stays with the wallet that received it.",

  "Moje nody w sieci": "My nodes in the network",
  "Wszystkie nody zarejestrowane na Twój portfel (wg SENSMOS)":
      "All nodes registered to your wallet (per SENSMOS)",
  "brak w tej apce": "not in this app",
  "nieaktywny": "inactive",
  "ID skopiowane: %s": "ID copied: %s",
  "Kopiuj ID noda": "Copy node ID",
  "Kopiuj ID": "Copy ID",
  "Importuj klucz prywatny": "Import private key",
  "Importuj portfel": "Import wallet",
  "Monitoruj sieć i internet": "Monitor your network and internet",
  "Korzystałeś już z SENSMOS?": "Already using SENSMOS?",
  "Wyszukaj moje nody w sieci WiFi": "Find my nodes on WiFi",
  "Wyszukaj moje nody": "Find my nodes",
  "Node dodany": "Node added",
  "Zły PIN": "Wrong PIN",
  "Szukam noda...": "Searching for node...",
  "Sprawdzam PIN...": "Checking PIN...",
  "Wpisz IP noda — PIN podasz, gdy urządzenie się odnajdzie.":
      "Enter the node IP — you'll enter the PIN once the device is found.",
  "brak portfela": "no wallet",
  "Aplikacja nie ma przypisanego portfela": "The app has no wallet assigned",
  "Zaimportuj go z klucza (zakładka Portfel) albo z noda (rozwiń swój node poniżej → Importuj portfel z noda).":
      "Import it from a key (Wallet tab) or from a node (expand your node below -> Import wallet from node).",
  "import z klucza": "import from key",
  "Klucz portfela (zaawansowane)": "Wallet key (advanced)",
  "Usunąć z tej apki?": "Remove from this app?",
  "Node zniknie tylko z tego telefonu — zostaje w sieci i dalej otrzymuje przydział GALU. Żeby usunąć go z sieci, użyj „Usuń z sieci”.":
      "The node disappears only from this phone - it stays in the network and keeps receiving GALU allocations. To remove it from the network, use Delete from network.",
  "Usuń z apki": "Remove from app",
  "import / eksport klucza prywatnego": "import / export private key",
  "Brak portfela w apce. Odzyskaj kopię zapisaną na tym nodzie.":
      "No wallet in the app. Recover the copy saved on this node.",
  "Importuj portfel z noda": "Import wallet from node",
  "Dodaj node": "Add node",
  "tworzy nowy portfel": "creates a new wallet",
  "masz już portfel (np. w MetaMask)? odzyskaj dostęp do swoich nodów":
      "already have a wallet (e.g. in MetaMask)? restore access to your nodes",
  "wklej klucz z MetaMask (0x… lub 64 hex)":
      "paste a key from MetaMask (0x… or 64 hex)",
  "Wklej klucz prywatny (np. z MetaMask). Rób to tylko na swoim telefonie.":
      "Paste a private key (e.g. from MetaMask). Only do this on your own phone.",
  "Importuj": "Import",
  "Nieprawidłowy klucz prywatny": "Invalid private key",
  "Inny portfel": "Different wallet",
  "Zaimportuj mimo to": "Import anyway",
  "Portfel zaimportowany — Twoje nody działają dalej":
      "Wallet imported — your nodes keep working",
  "Portfel zaimportowany: %s": "Wallet imported: %s",
  "Błąd importu: %s": "Import error: %s",
  "Odebrano przydział": "Allocation claimed",
  "Wszystko już odebrane": "Everything already claimed",
  "Usunąć \"%s\"?": "Delete \"%s\"?",
  "Usunąć akcję dla \"%s\"?": "Delete action for \"%s\"?",
  "Usuń z sieci": "Delete from network",
  "Trwale usuwa node z Twoich urządzeń":
      "Permanently removes the node from your devices",
  "Node POST-uje tu zdarzenia (message_received, batch_sent, sub_received, ws_connected). Puste = wyłączone.":
      "The node POSTs events here (message_received, batch_sent, sub_received, ws_connected). Empty = disabled.",
  "Integracja wyłączona": "Integration disabled",
  "Webhook zapisany": "Webhook saved",
  "Nowy PIN (min. 4 cyfry)": "New PIN (min. 4 digits)",
  "PIN zmieniony": "PIN changed",

  // ── Lokalizacja noda (GPS) ───────────────────────────────────
  "Włącz lokalizację (GPS) w telefonie": "Enable location (GPS) on your phone",
  "Brak zgody na lokalizację": "Location permission denied",
  "Pozycja GPS pobrana ✓": "GPS position acquired ✓",
  "Błąd GPS: %s": "GPS error: %s",
  "Najpierw pobierz pozycję GPS": "Get the GPS position first",
  "Lokalizacja potwierdzona i zapisana": "Location confirmed and saved",
  "Stań przy nodzie i pobierz pozycję GPS — to potwierdza, że node jest naprawdę tutaj. Miasto uzupełni się samo.":
      "Stand next to the node and grab the GPS position — this confirms the node is really here. The city fills in automatically.",
  "Pobierz GPS ponownie": "Get GPS again",
  "Pobierz moją pozycję (GPS)": "Get my position (GPS)",
  "POZYCJA GPS": "GPS POSITION",
  "dokładność ±%s m": "accuracy ±%s m",
  "Brak pozycji — naciśnij przycisk powyżej.":
      "No position — tap the button above.",
  "Rozmycie prywatności": "Privacy blur",
  "Na mapie ~200–800 m od prawdziwej pozycji (losowo)":
      "On the map ~200–800 m from the real position (random)",
  "Na mapie dokładny adres noda": "Exact node address on the map",
  "Zapisz lokalizację": "Save location",

  // ── Node manager / lista nodów ───────────────────────────────
  "Dodaj": "Add",
  "Szukaj": "Search",
  "Ręcznie": "Manual",
  "Jak dodać node?": "How to add a node?",
  "ESP32 musi być włączony i w trybie konfiguracji (świeci LED)":
      "ESP32 must be on and in configuration mode (LED lit)",
  "Bluetooth musi być włączony na telefonie":
      "Bluetooth must be enabled on your phone",
  "Telefon musi być połączony z siecią WiFi z dostępem do internetu":
      "Phone must be connected to WiFi with internet access",
  "WiFi, do której podłączysz node, musi być w zasięgu":
      "The WiFi you connect the node to must be in range",
  "Przygotuj nazwę sieci (SSID) i hasło WiFi":
      "Have your network name (SSID) and WiFi password ready",
  "Dodaj nowy node przez BLE": "Add new node via BLE",
  "Szuka nodów SENSMOS w sieci WiFi.":
      "Searches for SENSMOS nodes on the WiFi network.",
  "Szukaj w sieci": "Search network",
  "Nie znaleziono nodów w sieci.": "No nodes found on the network.",
  "Dodany": "Added",
  "Wpisz IP i PIN gdy znasz adres noda.":
      "Enter IP and PIN if you know the node's address.",
  "Adres IP noda": "Node IP address",
  "Połącz i dodaj": "Connect and add",
  "Wpisz adres IP": "Enter IP address",
  "Brak odpowiedzi z %s.": "No response from %s.",
  "Dodaję...": "Adding...",
  "Panel": "Dashboard",
  "Odśwież": "Refresh",
  "GALU saldo": "GALU balance",
  // „Pokrycie" = mnożnik geograficzny (dawniej „Scarcity"): im dalej najbliższy sąsiad,
  // tym wyżej. Trzymać przy „Sąsiedzi"/„Promień" — to jeden wiersz statystyk na karcie noda.
  "Pokrycie": "Coverage",
  "Sąsiedzi": "Neighbors",
  "Promień": "Radius",
  "Node niedostępny": "Node unavailable",
  "Brak nodów": "No nodes",
  "Dodaj node przez BLE": "Add node via BLE",

  // ── Zaufanie (trust) / tryb serwisowy ────────────────────────
  "Zaufanie noda": "Node trust",
  "Przełączam node w tryb Bluetooth…": "Switching node to Bluetooth mode…",
  "Node nie odpowiada: %s": "Node not responding: %s",
  "Node restartuje się — szukam przez Bluetooth…":
      "Node is restarting — searching over Bluetooth…",
  "Nie znalazłem noda przez Bluetooth.\nNode wróci sam do WiFi w ciągu 5 minut.":
      "Couldn't find the node over Bluetooth.\nThe node will return to WiFi on its own within 5 minutes.",
  "Połączono — przeprowadzam ceremonię…": "Connected — running the ceremony…",
  "Autoryzacja BLE nieudana (PIN?)": "BLE authorization failed (PIN?)",
  "Backend niedostępny — brak seedu ceremonii":
      "Backend unavailable — no ceremony seed",
  "Rundy challenge (%s)…": "Challenge rounds (%s)…",
  "Weryfikacja w sieci…": "Verifying on the network…",
  "Weryfikacja odrzucona: %s": "Verification rejected: %s",
  "Node zaufany — wraca do WiFi.": "Node trusted — returning to WiFi.",
  "Powtórz ceremonię": "Repeat ceremony",
  "Przeprowadź ceremonię": "Run ceremony",
  "Ceremonia zakończona — node zaufany.": "Ceremony complete — node trusted.",
  "Node zaufany": "Node trusted",
  "Node niezweryfikowany": "Node not verified",
  "Ceremonia: %s": "Ceremony: %s",
  "Przeprowadź ceremonię, aby potwierdzić,\nże to fizyczne urządzenie.":
      "Run the ceremony to confirm\nthis is a physical device.",
  "Node restartuje się w tryb Bluetooth (zostaw go włączony).":
      "The node restarts into Bluetooth mode (leave it powered on).",
  "Telefon łączy się i wykonuje szybkie rundy challenge — dowód, że urządzenie jest fizycznie obok.":
      "The phone connects and runs quick challenge rounds — proof the device is physically nearby.",
  "Node podpisuje atest swoim kluczem, Ty podpisujesz portfelem.":
      "The node signs the attestation with its key, you sign with your wallet.",
  "Sieć weryfikuje oba podpisy i oznacza node jako zaufany. Node sam wraca do WiFi.":
      "The network verifies both signatures and marks the node as trusted. The node returns to WiFi on its own.",
  "Tryb serwisowy": "Service mode",
  "Node nieosiągalny po sieci — przytrzymaj przycisk na nodzie 3 s, aż wejdzie w tryb Bluetooth…":
      "Node unreachable over the network — hold the button on the node for 3 s until it enters Bluetooth mode…",
  "Nie znalazłem noda przez Bluetooth.\nUpewnij się, że jest w trybie serwisowym (przycisk 3 s).":
      "Couldn't find the node over Bluetooth.\nMake sure it's in service mode (button, 3 s).",
  "Zapisuję WiFi…": "Saving WiFi…",
  "WiFi zapisane — node restartuje się i łączy z siecią.":
      "WiFi saved — the node restarts and connects to the network.",
  "Pobieram kopię z noda…": "Fetching backup from the node…",
  "Ten node nie ma kopii portfela": "This node has no wallet backup",
  "Brak kopii": "No backup",
  "Portfel odzyskany: %s": "Wallet recovered: %s",
  "Wejdź w tryb serwisowy": "Enter service mode",
  "Zmień sieć WiFi": "Change WiFi network",
  "wpisz nowe SSID i hasło — node przełączy się":
      "enter a new SSID and password — the node will switch",
  "Odzyskaj portfel z noda": "Recover wallet from node",
  "pobierz kopię portfela na ten telefon":
      "download the wallet backup to this phone",
  "Po co tryb serwisowy?": "Why service mode?",
  "Zmiana WiFi i odzyskiwanie portfela działają tylko przez Bluetooth (bliskość fizyczna). Node przejdzie w tryb BLE — jeśli jest nieosiągalny po sieci, przytrzymaj przycisk na nodzie ok. 3 s.":
      "Changing WiFi and recovering the wallet work only over Bluetooth (physical proximity). The node enters BLE mode — if it's unreachable over the network, hold the button on the node for about 3 s.",
  "Nowa sieć WiFi": "New WiFi network",
  "Nazwa sieci (SSID)": "Network name (SSID)",
  "Hasło": "Password",

  // ── Powiadomienia / Ustawienia / Encje / Lokalizacje / Ranking ─
  "Zapisano na %s/%s nodach": "Saved on %s/%s nodes",
  "Powiadomienia": "Notifications",
  "TOKEN PUSH (FCM)": "PUSH TOKEN (FCM)",
  "wklej token FCM…": "paste FCM token…",
  "Włącz na nodach": "Enable on nodes",
  "Wyłącz": "Disable",
  "STAN NA NODACH": "STATUS ON NODES",
  "włączone · %s…": "enabled · %s…",
  "wyłączone": "disabled",
  "Token FCM jest pobierany automatycznie i rozsyłany na nody przy starcie aplikacji. To pole pokazuje aktualny token — możesz go też ręcznie wymusić na nodach. Node przekazuje go do backendu, który wysyła powiadomienia.":
      "The FCM token is fetched automatically and pushed to nodes at app startup. This field shows the current token — you can also force it onto nodes manually. The node forwards it to the backend, which sends notifications.",
  "Lokalizacja nodów": "Node locations",
  "współrzędne wszystkich urządzeń": "coordinates of all devices",
  "token push, włącz/wyłącz na nodach": "push token, enable/disable on nodes",
  "Aplikacja": "App",
  "Wersja": "Version",
  "Brak encji": "No entities",
  "Publiczne": "Public",
  "Własne": "Own",
  "Zewnętrzne": "External",
  "Telemetria": "Telemetry",
  "Radio LoRa": "LoRa radio",
  "Wiek: %s": "Age: %s",
  "lokalna": "local",
  "Brak zapisanych nodów": "No saved nodes",
  "Ustaw współrzędne każdego noda osobno — pozycja na mapie sieci i regiony scoringu.":
      "Set coordinates for each node separately — position on the network map and scoring regions.",
  "Ranking miast": "City ranking",
  "%s nodów · %s online": "%s nodes · %s online",

  // ── Pasek nawigacji / powiadomienia ──────────────────────────
  "Nowe powiadomienie\nsprawdź skrzynkę noda":
      "New notification\ncheck the node inbox",

  // ── Komunikaty z serwisów (wyjątki → snackbar) ───────────────
  "Brak usługi SENSMOS": "SENSMOS service not found",
  "Nie połączono": "Not connected",
  "Node nie pojawił się w sieci.\nSprawdź SSID i hasło WiFi.":
      "Node didn't appear on the network.\nCheck the SSID and WiFi password.",
  "Node jest skonfigurowany i zarejestrowany, ale apka nie widzi go w tej sieci WiFi.\nTelefon jest prawdopodobnie w innej sieci niż node. Połącz telefon z tą samą siecią WiFi i dodaj node ręcznie (Szukaj nodów w sieci).":
      "The node is set up and registered, but the app can't see it on this WiFi network.\nYour phone is probably on a different network than the node. Connect the phone to the same WiFi and add the node manually (Search for nodes).",
  "Błędny PIN lub uszkodzona kopia": "Wrong PIN or corrupted backup",

  // ── Lokalizacja / weryfikacja / prywatność ───────────────────
  "Lokalizacja i weryfikacja": "Location & verification",
  "ceremonia BLE + GPS — ustawia pozycję i potwierdza urządzenie":
      "BLE + GPS ceremony — sets position and verifies the device",
  "PRYWATNOŚĆ": "PRIVACY",
  "Na mapie ~200–800 m od prawdziwej pozycji (losowo).":
      "On the map ~200–800 m from the real position (random).",
  "Na mapie dokładny adres noda.": "Exact node address on the map.",
  "Rozmycie włączone — na mapie ~200–800 m od pozycji":
      "Blur on — shown ~200–800 m from position on the map",
  "Rozmycie wyłączone — na mapie dokładny adres":
      "Blur off — exact address shown on the map",
  "Najpierw ustaw lokalizację (ceremonia powyżej).":
      "Set the location first (ceremony above).",
  "Wymaga firmware 0.27+ — zaktualizuj node.":
      "Requires firmware 0.27+ — update the node.",
  "Wymaga firmware 0.25+ — zaktualizuj node.":
      "Requires firmware 0.25+ — update the node.",
  "Tryb prywatny (ghost)": "Private mode (ghost)",
  "Ukryty z mapy, przydział 0 GALU. Dane działają lokalnie; za subskrypcje płacisz.":
      "Hidden from map, 0 GALU allocation. Data works locally; you still pay for subscriptions.",
  "Tryb prywatny włączony — node ukryty z mapy":
      "Private mode on — node hidden from the map",
  "Tryb prywatny wyłączony": "Private mode off",
  "Pobieram pozycję GPS...": "Getting GPS position...",
  "Zaraz poprosimy o lokalizację (GPS) — potwierdza, że node jest fizycznie tutaj. Bez niej node działa, ale otrzymuje znacznie mniejszy przydział.":
      "We'll ask for location (GPS) — it confirms the node is physically here. Without it the node works but receives a much smaller allocation.",
  "Brak lokalizacji — node niewidoczny na mapie i nie otrzymuje przydziału.":
      "No location — node not shown on the map and receives no allocation.",
  "Ustaw lokalizację": "Set location",
  "Połącz się z siecią noda, aby ustawić lokalizację.":
      "Connect to the node's network to set the location.",
  "Połącz się z siecią WiFi noda, aby zobaczyć encje i zmienić ustawienia.":
      "Connect to the node's WiFi to view entities and change settings.",

  // ── Widok noda: chmura vs sieć lokalna ───────────────────────
  "raportuje": "reporting",
  "Raportują": "Reporting",
  "cisza": "silent",
  "brak danych z chmury": "no cloud data",
  "W sieci": "On network",
  "Zdalnie": "Remote",
  "przed chwilą": "just now",
  "Usuń z listy": "Remove from list",
  "Usunąć z aplikacji?": "Remove from the app?",
  "Node %s zniknie z tej listy. W sieci SENSMOS zostaje bez zmian — nie należy do Twojego portfela, więc nie możesz go stamtąd usunąć.":
      "Node %s will disappear from this list. It stays unchanged in the SENSMOS network — it does not belong to your wallet, so you cannot remove it from there.",
  "Usuń z aplikacji": "Remove from app",
  "Usunięto z aplikacji: %s": "Removed from the app: %s",
  "Zastąpić portfel w aplikacji?": "Replace the wallet in the app?",
  "W aplikacji jest już inny portfel. Odzysk go NADPISZE.":
      "The app already holds a different wallet. Restoring will OVERWRITE it.",
  "Obecny w aplikacji:": "Currently in the app:",
  "Kopia na nodzie:": "Backup on the node:",
  "Jeśli obecny portfel nie został nigdzie wyeksportowany, stracisz do niego dostęp razem ze środkami. Klucza nie da się odtworzyć.":
      "If the current wallet has not been exported anywhere, you will lose access to it and to its funds. The key cannot be recreated.",
  "Nadpisz": "Overwrite",
  "Sprawdzam kopię na nodzie…": "Checking the backup on the node…",
  "Na nodzie jest kopia TEGO SAMEGO portfela — nic nie zmieniam.":
      "The node holds a backup of THE SAME wallet — nothing changed.",
  "Pełne ID": "Full ID",
  "Adres IP": "IP address",
  "Skopiowano %s": "Copied %s",
  "Pod tym adresem jest inny node (%s) — ta płytka została przeflashowana i ma nową tożsamość.":
      "A different node is at this address (%s) — this board was reflashed and has a new identity.",
  "Ten node nie ma zapisanego adresu IP — apka zna go tylko z chmury. Połącz telefon z siecią noda i wyszukaj go lokalnie.":
      "This node has no saved IP address — the app only knows it from the cloud. Connect your phone to the node's network and search for it locally.",
  "Wyszukaj noda w tej sieci": "Search for the node on this network",
  "Szukam w sieci...": "Searching the network...",
  "Nie znaleziono noda w tej sieci. Upewnij się, że telefon jest w tej samej sieci WiFi co node.":
      "Node not found on this network. Make sure your phone is on the same WiFi network as the node.",
  "Node znaleziony: %s": "Node found: %s",
  "Rozmyj dokładną pozycję": "Blur the exact position",
  "Na mapie pokazujemy punkt przesunięty o 200-800 m. Wyłącz tylko, jeśli chcesz publikować dokładny adres.":
      "On the map we show a point shifted by 200-800 m. Turn this off only if you want to publish the exact address.",
  "Node w ogóle nie pojawi się na mapie. Otrzymuje mniejszy przydział, bo nie współtworzy publicznego pokrycia sieci.":
      "The node will not appear on the map at all. It receives a smaller allocation because it does not contribute to the network's public coverage.",
  "Tryb prywatny — node nie jest pokazywany na mapie i otrzymuje obniżony przydział, bo nie współtworzy publicznego pokrycia sieci.":
      "Private mode — the node is not shown on the map and receives a reduced allocation, because it does not contribute to the network's public coverage.",
  "Brak potwierdzonej lokalizacji GPS — ten node prawie nie otrzymuje przydziału. Podejdź do niego z telefonem i ustaw lokalizację.":
      "No confirmed GPS location — this node receives almost no allocation. Walk up to it with your phone and set the location.",
  "Sprawdzam połączenie...": "Checking connection...",
  "Nie można zarejestrować noda — aplikacja nie ma połączenia z internetem. Telefon musi być online przez cały czas rejestracji. Połącz się z siecią i spróbuj ponownie.":
      "Cannot register the node — the app has no internet connection. Your phone must stay online for the whole registration. Connect to a network and try again.",
  "Utracono połączenie z internetem — nie udało się zarejestrować noda. Telefon musi być online przez cały czas rejestracji.":
      "Internet connection lost — the node could not be registered. Your phone must stay online for the whole registration.",
  "Serwer odrzucił rejestrację noda.":
      "The server rejected the node registration.",
  "Node dodany, ale weryfikacja się nie powiodła — bez niej node nie otrzymuje przydziału. Powtórz ceremonię w ustawieniach noda (Zaufanie).":
      "Node added, but verification failed — without it the node receives no allocation. Repeat the ceremony in the node settings (Trust).",
  // ── Panel HA: typy kafelków + akcje ──
  "Typ kafelka": "Tile type",
  "Wykres": "Chart",
  "Odczyt": "Reading",
  "Przełącznik": "Switch",
  "Światło": "Light",
  "Przycisk": "Button",
  "Uruchom": "Run",
  "uruchomiono": "started",
  "Nie udało się uruchomić": "Couldn't run it",
  "brak historii": "no history",
  "Gotowe": "Done",
  "OK": "OK",
  "Przydział nalicza się po ok. 4 godzinach online w danej dobie — zero na starcie jest normalne.":
      "Allocations start after roughly 4 hours online within a day — zero at first is normal.",

  // ── Parowanie noda (klucz w telefonie, kanał wyłącznie po LAN) ──
  "Zdalny dostęp": "Remote access",
  "Zapamiętaj hasło na tym telefonie": "Remember the password on this phone",
  "sparowany — terminal i panel HA działają z dowolnego miejsca":
      "paired — terminal and HA panel work from anywhere",
  "NIESPAROWANY — sparuj teraz, będąc w sieci noda":
      "NOT PAIRED — pair now, while you're on the node's network",
  "Sparuj": "Pair",
  "Sparuj node": "Pair node",
  "Node sparowany.": "Node paired.",
  "Node sparowany — możesz się połączyć.": "Node paired — you can connect now.",
  "Node niesparowany": "Node not paired",
  "Najpierw sparuj node powyżej.": "Pair the node above first.",
  "Nie znam tego noda na tym telefonie.": "This phone doesn't know that node.",
  "Zdalny dostęp wymaga jednorazowego sparowania w tej samej sieci WiFi co node.":
      "Remote access needs a one-time pairing on the same Wi-Fi network as the node.",
  "Zdalny dostęp wymaga jednorazowego sparowania: telefon zapisze w nodzie tajny klucz, którego nasz serwer nigdy nie zobaczy. Bez niego nikt — łącznie z nami — nie otworzy tunelu do Twojej sieci.\n\nMusisz być teraz w tej samej sieci WiFi co node.":
      "Remote access needs a one-time pairing: your phone stores a secret key on the node that our server never sees. Without it nobody — us included — can open a tunnel into your network.\n\nYou need to be on the same Wi-Fi network as the node right now.",
  "Wyłączyć zdalny dostęp?": "Turn off remote access?",
  "Node skasuje wszystkie klucze — terminal i panel HA przestaną działać ze WSZYSTKICH telefonów, także innych domowników. Ponowne włączenie wymaga bycia w sieci noda.":
      "The node will erase every key — the terminal and the HA panel will stop working on ALL phones, including other people in your home. Turning it back on requires being on the node's network.",
  "Zdalny dostęp wyłączony.": "Remote access turned off.",
  "Zły PIN noda.": "Wrong node PIN.",
  "Nie widzę noda w tej sieci — połącz telefon z tym samym WiFi co node.":
      "Can't see the node on this network — connect your phone to the same Wi-Fi as the node.",
  "Node nie ma zapisanych kluczy (przeflashowany?) — sparuj go ponownie, będąc w jego sieci WiFi.":
      "The node has no saved keys (reflashed?) — pair it again while on its Wi-Fi network.",
  "Nowa płytka przejęła ID noda — zdalny dostęp wymaga ponownego sparowania: Ustawienia noda → Zdalny dostęp, będąc w jego sieci WiFi.":
      "A new board took over this node's ID — remote access requires pairing again: Node settings → Remote access, while on its Wi-Fi network.",
  "Odtwarzam parowanie...": "Restoring pairing...",
  "Uwaga: to lekka wersja proxy, nie pełny tunel — jedno połączenie naraz, bez WebSocketów i strumieni. Proste panele HTTP zadziałają, ciężkie aplikacje nie.":
      "Note: this is a lightweight proxy, not a full tunnel — one connection at a time, no WebSockets or streams. Simple HTTP panels will work, heavy apps won't.",
  "Zdalny dostęp sparowany ponownie.": "Remote access paired again.",
  "Node odrzucił parowanie (HTTP %s).": "The node refused pairing (HTTP %s).",
  "Node odrzucił żądanie (HTTP %s).": "The node refused the request (HTTP %s).",
  "Node nie jest sparowany z tym telefonem — sparuj go, będąc w tej samej sieci WiFi.":
      "This node isn't paired with this phone — pair it while on the same Wi-Fi network.",
  "Wymagane sparowanie": "Pairing required",
  "Rozumiem": "Got it",
  "Wymaga sparowania noda — tylko w jego sieci WiFi":
      "Needs node pairing — only on its Wi-Fi network",
  "Node niesparowany — tunel nie ruszy. Sparuj, będąc w jego sieci WiFi.":
      "Node not paired — the tunnel won't open. Pair it while on its Wi-Fi network.",
  "Ta integracja otwiera tunel do Twojej sieci, a zgodę na to daje sam node — nie nasz serwer. Trzeba zapisać w nim klucz, będąc w tej samej sieci WiFi: Ustawienia noda → Zdalny dostęp.\n\nIntegrację dodam już teraz, ale połączy się dopiero po sparowaniu.":
      "This integration opens a tunnel into your network, and only the node itself can allow that — not our server. You need to store a key on it while on the same Wi-Fi: Node settings → Remote access.\n\nI'll add the integration now, but it will only connect once the node is paired.",
  // ── 1.5.39/40: MQTT + LoRa awaryjne + push przez BE ──────────
  "MQTT (lokalny broker)": "MQTT (local broker)",
  "publikacja statusu i encji do Mosquitto / Home Assistant":
      "publish status and entities to Mosquitto / Home Assistant",
  "LoRa awaryjne": "LoRa emergency",
  "encje nadawane radiem przy padzie internetu":
      "entities broadcast over radio when internet is down",
  // ── 1.5.51: sekcja LoRa (odbiór/wysyłka/inbox) + Wydatki usług ──
  "awaryjne, odbiór czujników, wysyłka, inbox":
      "emergency, sensor receive, send, inbox",
  "Ten node nie ma radia LoRa (albo firmware bez LoRa).":
      "This node has no LoRa radio (or firmware without LoRa).",
  "Encje nadawane beaconem przy padzie internetu + komendy z Panelu Emergency.":
      "Entities broadcast when internet is down + commands from the Emergency Panel.",
  "Odbiór ramek (czujniki LoRa)": "Frame receive (LoRa sensors)",
  "dzień użycia": "day of use",
  "Fraza-klucz zostaje TYLKO na nodzie — tę samą wpisz w swoje czujniki. Serwer przekazuje ramki na ślepo.":
      "The key phrase stays ONLY on the node — enter the same one in your sensors. The server relays frames blindly.",
  "klucz ustawiony — wpisz, by zmienić": "key set — type to change",
  "fraza-klucz": "key phrase",
  "klucz ustawiony": "key set",
  "brak klucza": "no key",
  "Przyjmuj ramki jawne (bez szyfrowania)":
      "Accept plain frames (no encryption)",
  "Uwaga: jawną ramkę może nadać każdy, kto zna adres noda.":
      "Note: anyone who knows the node address can send a plain frame.",
  "Słuchaj czujników stale (tryb Punkt)": "Listen to sensors all the time (Point mode)",
  "id noda to 8 znaków 0-9 a-f.": "The node id is 8 characters 0-9 a-f.",
  "Numer czujnika 1–255.": "Sensor number 1–255.",
  "Pytanie o odpowiedź: 0–120 minut.": "Asking for a reply: 0–120 minutes.",
  "Wysłane jako #%s. Czekam na potwierdzenie z domu (do 3 minut).": "Sent as #%s. Waiting for confirmation from home (up to 3 minutes).",
  "Poprzednia wiadomość jeszcze czeka na potwierdzenie.": "The previous message is still waiting for confirmation.",
  "Najpierw ustaw dom.": "Set up home first.",
  "czeka na potwierdzenie": "waiting for confirmation",
  "ostatnia dostarczona": "last one delivered",
  "ostatnia bez potwierdzenia": "last one not confirmed",
  "gotowy": "ready",
  "Dom bez internetu": "Home without internet",
  "Wiadomość idzie radiem prosto do Twojego noda w domu, bez serwera i bez internetu. Home Assistant w domu dostaje ją z noda w sieci lokalnej, a nod odsyła potwierdzenie.": "The message goes by radio straight to your node at home, with no server and no internet. Home Assistant at home gets it from the node over the local network, and the node sends back a confirmation.",
  "Wymaga firmware komunikatora 0.17-kom lub nowszego.": "Needs messenger firmware 0.17-kom or newer.",
  "Tablica ogłoszeń osiedla": "Neighbourhood notice board",
  "Powtarzaj ogłoszenia moich grup": "Repeat my groups' notices",
  "Komunikator z zasilacza, np. na balkonie, co pół godziny powtarza przez dobę ostatnie ogłoszenia Twoich grup, więc dotrą też do sąsiadów, którzy byli poza zasięgiem. Teraz na tablicy: %s.": "A messenger on mains power, e.g. on a balcony, repeats the latest notices of your groups every half hour for a day, so neighbours who were out of range get them too. On the board now: %s.",
  "Wymaga firmware komunikatora 0.19-kom lub nowszego.": "Needs messenger firmware 0.19-kom or newer.",
  "Limit czasu nadawania na tę godzinę. Następny punkt za chwilę.": "Airtime limit for this hour reached. The next point comes shortly.",
  "Brak pozycji GPS. Wyjdź pod niebo.": "No GPS fix. Step out under the open sky.",
  "Test zasięgu do domu": "Range test to home",
  "Kopiuj GeoJSON": "Copy GeoJSON",
  "Skopiowano punkty (GeoJSON)": "Points copied (GeoJSON)",
  "Idź z komunikatorem tam, gdzie chcesz mieć łączność z domem. Co 2 minuty apka zapisze punkt: zielony, gdy dom odpowiedział, czerwony, gdy cisza. Trzymaj ekran włączony.": "Walk with the messenger wherever you want to reach home. Every 2 minutes the app saves a point: green when home answered, red when it stayed silent. Keep the screen on.",
  "Punkty: %s · dom odpowiedział: %s · cisza: %s": "Points: %s · home answered: %s · silent: %s",
  "Ostatnio: RSSI %s dBm, SNR %s dB": "Last: RSSI %s dBm, SNR %s dB",
  "Zatrzymaj test": "Stop test",
  "Zacznij test": "Start test",
  "Każdy punkt to krótkie nadanie w paśmie 868 MHz, które ma limit czasu nadawania; godzina testu to około 30 punktów. Dom musi mieć blueprint komunikator_dom w wersji z testem zasięgu.": "Each point is a short transmission on 868 MHz, which has an airtime limit; an hour of testing is about 30 points. Home needs the komunikator_dom blueprint version with the range test.",
  "Mapa miejsc, z których dom Cię słyszy": "Map of places where home hears you",
  "Wymaga firmware komunikatora 0.18-kom lub nowszego.": "Needs messenger firmware 0.18-kom or newer.",
  "Nod": "Node",
  "Wiadomość do domu": "Message home",
  "Wyślij do domu": "Send home",
  "id noda w domu (8 znaków)": "Home node id (8 characters)",
  "Fraza-klucz noda": "Node key phrase",
  "Numer czujnika (sub)": "Sensor number (sub)",
  "Pytaj o odpowiedź co (min)": "Ask for a reply every (min)",
  "id i frazę znajdziesz w apce: nod w domu → LoRa → Odbiór ramek. Ten nod ustaw w trybie Punkt, żeby słyszał komunikator cały czas.": "You find the id and phrase in the app: home node → LoRa → Frame reception. Put that node in Point mode so it hears the messenger all the time.",
  "Wyłącz dom": "Turn home off",
  "Ustaw dom": "Set up home",
  "Wiadomość radiem prosto do noda w domu i do Home Assistant, bez internetu.": "A message by radio straight to the home node and Home Assistant, no internet.",
  "Zmień": "Change",
  "Zapisane. Dostaniesz powiadomienie, gdy woda zacznie szybko rosnąć.": "Saved. You will get a notification when the water starts rising fast.",
  "Alert wyłączony.": "Alert turned off.",
  "Alert sąsiedzki: woda": "Neighbourly alert: water",
  "Sąsiedzi z czujnikiem poziomu wody nad rzeką, potokiem albo stawem udostępniają odczyty w otwartych danych Sensmos. Gdy na którejś stacji w pobliżu Twojego noda woda szybko rośnie, dostaniesz powiadomienie na telefon.": "Neighbours with a water level sensor by a river, stream or pond share readings in Sensmos open data. When the water rises fast at a station near your node, you get a notification on your phone.",
  "Powiadamiaj mnie": "Notify me",
  "Promień: %s km": "Radius: %s km",
  "Przyrost: %s cm w 3 godziny": "Rise: %s cm in 3 hours",
  "To pomoc sąsiedzka z czujników amatorskich, nie oficjalne ostrzeżenie. Komunikaty służb i IMGW mają pierwszeństwo. Jedno powiadomienie najwyżej co 6 godzin.": "This is neighbourly help from amateur sensors, not an official warning. Messages from the authorities and the national weather and water service come first. At most one notification every 6 hours.",
  "powiadomienie, gdy woda rośnie u sąsiadów w pobliżu": "a notification when water rises at neighbours nearby",
  "Czujnik LoRa Sensmos z apki": "Sensmos LoRa sensor from the app",
  "Kanał domowy Sensmos (EU). Nie zmieniaj tych wartości.": "Sensmos home channel (EU). Do not change these values.",
  "Fraza musi mieć co najmniej 8 znaków": "The phrase needs at least 8 characters",
  "Fraza zapisana na nodzie": "Phrase saved on the node",
  "Nie udało się zapisać frazy": "Could not save the phrase",
  "Dodaj czujnik LoRa": "Add a LoRa sensor",
  "Apka przygotuje plik ESPHome dla płytki z radiem SX1262. Czujnik nadaje do tego noda, a encje pojawią się w Home Assistant jako sensor.sensmos_lora_<sub>_*.": "The app prepares an ESPHome file for a board with an SX1262 radio. The sensor sends to this node, and the entities show up in Home Assistant as sensor.sensmos_lora_<sub>_*.",
  "Płytka": "Board",
  "Nazwa czujnika": "Sensor name",
  "Fraza-klucz": "Key phrase",
  "Ten node ma już klucz. Wpisz tę samą frazę, której używają Twoje czujniki. Ustawienie nowej odetnie dotychczasowe czujniki.": "This node already has a key. Type the same phrase your sensors use. Setting a new one cuts off the existing sensors.",
  "Node nie ma jeszcze klucza. Apka wylosowała frazę: zapisz ją na nodzie, a ta sama trafi do pliku czujnika.": "The node has no key yet. The app picked a random phrase: save it on the node, and the same one goes into the sensor file.",
  "Ustaw nową": "Set new",
  "Zapisz na nodzie": "Save on the node",
  "Najpierw zapisz frazę na nodzie, inaczej node odrzuci ramki czujnika.": "Save the phrase on the node first, otherwise the node refuses the sensor's frames.",
  "Fraza w pliku musi być tą samą, co na nodzie.": "The phrase in the file must be the same as on the node.",
  "Wklej plik w ESPHome (dodatek HA albo esphome.io/web), wgraj na płytkę i gotowe.": "Paste the file into ESPHome (the HA add-on or esphome.io/web), flash the board and you are done.",
  "Skopiowano": "Copied",
  "Kopiuj YAML": "Copy YAML",
  "Odbiór: node w zasięgu w trybie Punkt słyszy czujnik cały czas (LoRa → Odbiór ramek). Hub 0.2.0-beta5 dodaje też alarm, gdy czujnik zamilknie.": "Reception: a node in range in Point mode hears the sensor all the time (LoRa → Frame reception). Hub 0.2.0-beta5 also raises an alarm when the sensor goes silent.",
  "Temperatura (DS18B20)": "Temperature (DS18B20)",
  "Drzwi / brama (kontaktron)": "Door / gate (reed switch)",
  "Zalanie (sonda)": "Water leak (probe)",
  "Node stoi na kanale domowym i słyszy czujniki oraz komunikator cały czas.": "The node stays on the home channel and hears sensors and the messenger all the time.",
  "Skaner zmienia kanał co 10 min, więc czujniki słyszy tylko przez część godziny. Włącz, jeśli ten node odbiera Twoje czujniki.": "A scanner switches channel every 10 min, so it hears sensors only part of each hour. Turn this on if this node receives your sensors.",
  "Node jest offline — spróbuj, gdy wróci do sieci": "The node is offline. Try again when it is back online.",
  "Wyślij ramkę": "Send a frame",
  "adresat (id8)": "recipient (id8)",
  "treść (do 128 B)": "payload (up to 128 B)",
  "Podaj dst (8 hex) i treść": "Enter dst (8 hex) and payload",
  "Zakolejkowane — nadanie w ciągu kilku(nastu) sekund":
      "Queued — transmitting within seconds",
  "Inbox LoRa": "LoRa inbox",
  "Pusto — ramki i komendy odebrane przez LoRa pojawią się tutaj.":
      "Empty — frames and commands received over LoRa will appear here.",
  "Wydatki usług": "Service expenses",
  "Program testów": "Testers programme",
  // ── Pomysły: „Czego brakuje?” (1.6.5) ──
  "Czego Ci brakuje w Sensmosie?": "What is missing in Sensmos for you?",
  "Co w Sensmosie najbardziej Cię irytuje?": "What annoys you most in Sensmos?",
  "Do czego używasz swojego noda albo do czego chciałbyś go używać?": "What do you use your node for, or what would you like to use it for?",
  "Napisz choć jedno zdanie (min. 10 znaków).": "Write at least one sentence (min. 10 characters).",
  "Bez linków, proszę. Opisz pomysł słowami.": "No links, please. Describe the idea in words.",
  "Na dziś wystarczy, dziękujemy! Spróbuj jutro.": "That's enough for today, thank you! Try again tomorrow.",
  "Nie udało się wysłać (%s).": "Could not send (%s).",
  "Brak połączenia z serwerem. Spróbuj później.": "No connection to the server. Try again later.",
  "Dziękujemy! Twój pomysł jest na sensmos.com/roadmap.": "Thank you! Your idea is on sensmos.com/roadmap.",
  "Jedno zdanie wystarczy. Pomysły widać publicznie na sensmos.com/roadmap, najpopularniejsze trafiają do planu.": "One sentence is enough. Ideas are public on sensmos.com/roadmap and the most popular go into the plan.",
  "np. chcę widzieć temperaturę z mojej stacji pogodowej w apce": "e.g. I want to see the temperature from my weather station in the app",
  "Nie teraz": "Not now",
  "Zgłoś pomysł": "Suggest an idea",
  "czego brakuje w Sensmosie, trafia na roadmapę": "what is missing in Sensmos, goes to the roadmap",
  "testuj nowe wersje, wysyłaj raporty, zbieraj punkty": "test new versions, send reports, collect points",
  "Testujesz nowe wersje apki, hubu i firmware według scenariuszy, a serwer zalicza je automatycznie. Przydział GALU z puli testów, co miesiąc według punktów. Bez maila: liczy się tylko portfel.": "You test new versions of the app, hub and firmware by scenarios and the server checks them automatically. GALU allocation from the test pool, every month by points. No e-mail: only your wallet counts.",
  "Jesteś w programie": "You are in the programme",
  "Zapis do programu": "Join the programme",
  "Nick (opcjonalny, widoczny w rankingu)": "Nick (optional, shown in the ranking)",
  "Płytka ESP32": "ESP32 board",
  "brak": "none",
  "Mam Sensmos Hub (Docker)": "I run Sensmos Hub (Docker)",
  "Mam Home Assistant": "I run Home Assistant",
  "Tryb testera": "Tester mode",
  "most Modbus TCP dla HA i odczyt dowolnych rejestrów (falownik, licznik, pompa ciepła)": "Modbus TCP bridge for HA and reading any registers (inverter, meter, heat pump)",
  "Ten nod ma za stary firmware — Modbus wymaga nowszej wersji": "This node's firmware is too old — Modbus needs a newer version",
  "Nowy rejestr": "New register",
  "Rejestr": "Register",
  "Nazwa (np. moc_pv)": "Name (e.g. pv_power)",
  "Adres": "Address",
  "Slave (puste = domyślny)": "Slave (empty = default)",
  "Funkcja": "Function",
  "Typ": "Type",
  "Mnożnik": "Multiplier",
  "Jednostka": "Unit",
  "Młodsze słowo pierwsze": "Low word first",
  "Podłącz moduł RS485 (np. MAX485) do urządzenia (falownik, licznik, pompa ciepła, rekuperator…) i do pinów ESP32. Wszystko działa w Twojej sieci, bez chmury.": "Connect an RS485 module (e.g. MAX485) to the device (inverter, meter, heat pump, ventilation unit…) and to the ESP32 pins. Everything works in your own network, no cloud.",
  "Połączenie RS485": "RS485 connection",
  "Prędkość": "Baud rate",
  "Parzystość": "Parity",
  "Most Modbus TCP": "Modbus TCP bridge",
  "Włącz most (port 502)": "Enable bridge (port 502)",
  "Home Assistant, Node-RED i inne programy łączą się z nodem jak z bramką Modbus TCP i czytają dowolne rejestry.": "Home Assistant, Node-RED and other software connect to the node like a Modbus TCP gateway and read any registers.",
  "Zezwól na zapis": "Allow writes",
  "Pozwala programom w sieci zmieniać ustawienia urządzenia. Włącz tylko, jeśli wiesz, co robisz.": "Lets software on your network change the device's settings. Turn on only if you know what you are doing.",
  "Wklej do configuration.yaml w Home Assistancie i dopisz własne czujniki (sensors:) z adresami rejestrów.": "Paste into configuration.yaml in Home Assistant and add your own sensors (sensors:) with register addresses.",
  "Klient połączony · odpowiedzi %s · błędy %s": "Client connected · replies %s · errors %s",
  "Brak połączonego klienta": "No client connected",
  "Odczyt przez nod": "Reading by the node",
  "Nod sam czyta rejestry co 10 s": "The node reads the registers itself every 10 s",
  "Wartości pojawiają się na karcie noda, w integracji Sensmos w HA i w danych sieci.": "Values show up on the node card, in the Sensmos integration in HA and in the network data.",
  "Gotowa lista podmienia rejestry i od razu zapisuje.": "A ready list replaces the registers and saves right away.",
  "Dodaj rejestr": "Add register",
  "Czekam na pierwszą odpowiedź… (błędy: %s)": "Waiting for the first reply… (errors: %s)",
  "Udostępnij instalatorowi": "Share with installer",
  "instalator PV widzi produkcję, baterię i alarmy (tylko podgląd)": "your PV installer sees production, battery and alarms (view only)",
  "Podaj adres portfela instalatora (0x…)": "Enter the installer's wallet address (0x…)",
  "Udostępniono instalatorowi": "Shared with the installer",
  "Beta: niezweryfikowane na prawdziwym falowniku. Zgłoś, czy wartości i kierunek baterii się zgadzają.": "Beta: not yet verified on a real inverter. Report whether the values and the battery direction match.",
  "Zgłoś wynik": "Report result",
  "Podpiąć ten plugin do noda %s?": "Attach this plugin to node %s?",
  "Podepnij": "Attach",
  "Zaproszenie od: %s. Sprawdź, czy to Twój instalator i czy adres zgadza się z tym, który Ci podał.": "Invitation from: %s. Check that this is your installer and that the address matches the one they gave you.",
  "instalator bez nazwy": "installer without a name",
  "Najpierw dodaj noda, potem otwórz zaproszenie ponownie.": "Add a node first, then open the invitation again.",
  "Który nod udostępnić instalatorowi?": "Which node do you want to share with the installer?",
  "Twój instalator PV zobaczy na sensmos.com/installer produkcję, baterię, sieć i alarmy tego noda. Tylko podgląd, bez sterowania. Możesz odebrać dostęp w każdej chwili.": "Your PV installer will see this node's production, battery, grid and alarms on sensmos.com/installer. View only, no control. You can take access back at any time.",
  "Adres portfela instalatora (0x…)": "Installer's wallet address (0x…)",
  "Nazwa instalacji dla instalatora (opcjonalnie)": "Installation name for the installer (optional)",
  "Udostępnij": "Share",
  "Ten nod nie jest nikomu udostępniony.": "This node is not shared with anyone.",
  "Odbierz dostęp": "Take access back",
  "Falownik PV": "PV inverter",
  "odczyt falownika przez RS485 (Modbus), lokalnie i w HA": "read the inverter over RS485 (Modbus), locally and in HA",
  "Ten nod ma za stary firmware — falownik wymaga nowszej wersji": "This node's firmware is too old — the inverter needs a newer version",
  "Nod odpowiedział %s": "The node answered %s",
  "Nod odrzucił ustawienia: %s": "The node rejected the settings: %s",
  "Podłącz moduł RS485 (np. MAX485) do portu BMS/RS485 falownika i do pinów ESP32. Nod tylko czyta dane falownika, niczego w nim nie zmienia.": "Connect an RS485 module (e.g. MAX485) to the inverter's BMS/RS485 port and to the ESP32 pins. The node only reads the inverter's data and never changes anything in it.",
  "Model falownika": "Inverter model",
  "DE/RE: -1, gdy moduł RS485 przełącza kierunek sam.": "DE/RE: -1 when the RS485 module switches direction by itself.",
  "Włącz odczyt": "Start reading",
  "Czekam na pierwszą odpowiedź falownika… (błędy: %s)": "Waiting for the inverter's first answer… (errors: %s)",
  "Ostatni odczyt %s s temu · udane %s · błędy %s": "Last reading %s s ago · ok %s · errors %s",
  "Nie widzę urządzenia w sieci. Połącz telefon z tą samą siecią Wi-Fi co nod i spróbuj ponownie.": "Can't see the device on the network. Connect the phone to the same Wi-Fi as the node and try again.",
  "Mam Home Assistanta — nod bez płytki": "I have Home Assistant — a node without a board",
  "Sensmos Hub w Home Assistant": "Sensmos Hub in Home Assistant",
  "Dodatek zamienia komputer z Twoim Home Assistantem w noda: bez płytki, mierzy łącze i otwiera tunel do HA. Pole owner możesz zostawić puste (dodatek od 0.2.0-beta4): uruchom dodatek, wróć tu i wybierz „Znajdź Huba w sieci”, a PIN pokaże Home Assistant w powiadomieniu. Starszy dodatek: wklej adres portfela jako owner.": "The add-on turns the computer running your Home Assistant into a node: no board, it measures your link and opens the tunnel to HA. You can leave the owner field empty (add-on 0.2.0-beta4 or newer): start the add-on, come back here and choose “Find the hub on the network”; Home Assistant shows the PIN in a notification. Older add-on: paste your wallet address as owner.",
  "Znajdź Huba w sieci": "Find the hub on the network",
  "Ten Hub nie ma jeszcze właściciela. Najpierw utwórz portfel w apce, potem dodaj Huba.": "This hub has no owner yet. Create a wallet in the app first, then add the hub.",
  "Przypisuję Huba do portfela...": "Assigning the hub to your wallet...",
  "Ten Hub jest już przypisany do innego portfela.": "This hub is already assigned to another wallet.",
  "Hub nie mógł się zarejestrować: %s": "The hub could not register: %s",
  "Skopiowano adres portfela": "Wallet address copied",
  "Kopiuj adres portfela": "Copy wallet address",
  "Otwórz w Home Assistant": "Open in Home Assistant",
  "Czujniki Huba": "Hub sensors",
  "czujniki z Home Assistanta i wybór, które udostępnić": "sensors from Home Assistant and which ones to share",
  "Ten Hub jest za stary — zaktualizuj go do 0.2.0-beta1 lub nowszego": "This hub is too old — update it to 0.2.0-beta1 or newer",
  "Hub odpowiedział %s": "The hub answered %s",
  "Zapisano wybór czujników": "Sensor choice saved",
  "włączony": "on",
  "wyłączony": "off",
  "Hub czyta czujniki, które zna Twój Home Assistant. Zaznacz te, które chcesz udostępnić sieci Sensmos; reszta zostaje tylko w domu.": "The hub reads the sensors your Home Assistant knows. Tick the ones you want to share with the Sensmos network; the rest stays at home.",
  "Hub nie ma dostępu do Home Assistanta. W dodatku HA działa sam; w Dockerze ustaw HUB_HA_URL i HUB_HA_TOKEN.": "The hub has no access to Home Assistant. The HA add-on works on its own; in Docker set HUB_HA_URL and HUB_HA_TOKEN.",
  "Home Assistant: %s": "Home Assistant: %s",
  "Home Assistant nie zgłasza żadnych czujników z wartością.": "Home Assistant reports no sensors with a value.",
  "Zapisz wybór (%s udostępnionych)": "Save choice (%s shared)",
  "Udostępnione odczyty Hub wysyła do sieci co 5 minut, tak jak nod ESP32 (od Huba 0.2.0-beta1). Reszta czujników nie opuszcza domu.": "The hub sends shared readings to the network every 5 minutes, like an ESP32 node (from hub 0.2.0-beta1). The other sensors never leave your home.",
  "Pytam Huba o podpis w sieci domowej…": "Asking the hub to sign on your home network…",
  "Włącz lokalizację telefonu — Hub dostaje pozycję z telefonu": "Turn on the phone's location — the hub takes its position from the phone",
  "Serwer nie wydał ziarna ceremonii": "The server did not issue a ceremony seed",
  "Ten Hub jest za stary — zaktualizuj go do 0.1.2 lub nowszego": "This hub is too old — update it to 0.1.2 or newer",
  "Hub odmówił podpisu (%s)": "The hub refused to sign (%s)",
  "Hub podpisał nie ten atest": "The hub signed the wrong attestation",
  "Telefon musi być w tej samej sieci Wi-Fi co Hub (wyłącz dane komórkowe i VPN)": "The phone must be on the same Wi-Fi as the hub (turn off mobile data and VPN)",
  "Serwer odrzucił potwierdzenie: %s": "The server rejected the confirmation: %s",
  "Telefon musi być w tej samej sieci Wi-Fi co Hub.": "The phone must be on the same Wi-Fi as the hub.",
  "Hub podpisuje jednorazowe wyzwanie swoim kluczem, Ty podpisujesz portfelem.": "The hub signs a one-time challenge with its key, you sign with your wallet.",
  "Sieć sprawdza oba podpisy i to, że telefon i Hub łączą się z internetem z tego samego adresu.": "The network checks both signatures and that the phone and the hub reach the internet from the same address.",
  "Potwierdzony Hub otrzymuje GALU z połową wagi noda ESP32.": "A confirmed hub receives GALU at half the allocation weight of an ESP32 node.",
  "Brak nodów w aplikacji": "No nodes in the app",
  "Wybierz nod": "Pick a node",
  "Pytam nod o logi…": "Asking the node for its logs…",
  "Logi noda wysłane (paczka #%s, %s linii)": "Node logs sent (package #%s, %s lines)",
  "To nie jest nod z Twojego portfela": "This node is not on your wallet",
  "Nod nie odpowiedział: logi wymagają firmware 1.12 lub nowszego i noda online": "The node did not answer: logs need firmware 1.12 or newer and the node online",
  "Wyślij logi noda": "Send node logs",
  "więcej logów, raporty oznaczone scenariuszem, wersje beta apki w „Sprawdź aktualizację”": "more logs, reports tagged with the scenario, beta versions of the app in “Check for updates”",
  "Zapisz zmiany": "Save changes",
  "Zapisz się": "Sign up",
  "Zapisano do programu testów": "Signed up for the testers programme",
  "Wyślij raport": "Send a report",
  "Paczka diagnostyczna: wersja, urządzenie, logi apki bez tokenów i kluczy. Serwer dodatkowo wycina sekrety.": "Diagnostic package: version, device, app logs without tokens or keys. The server strips secrets as well.",
  "Scenariusz (id, opcjonalnie)": "Scenario (id, optional)",
  "Co się stało (opcjonalnie)": "What happened (optional)",
  "Co się stało (wymagane przy „Nie działa”)": "What happened (required for \"Does not work\")",
  "Opisz, co zrobiłeś i co się stało (min. 10 znaków). Wersje i logi dołączą się same.": "Describe what you did and what happened (at least 10 characters). Versions and logs are attached automatically.",
  "Logi noda dołączają się automatycznie.": "Node logs are being attached automatically.",
  "Działa": "Works",
  "Nie działa": "Does not work",
  "Raport #%s wysłany": "Report #%s sent",
  "Wysłane raporty: %s": "Reports sent: %s",
  "Odblokuj portfel, aby podpisać": "Unlock the wallet to sign",
  "Brak połączenia z serwerem": "No connection to the server",
  "Przydziały portfela": "Wallet allocations",
  "za nody i za usługi — per miesiąc i per epoka": "for nodes and services — per month and per epoch",
  "nody %s · usługi %s": "nodes %s · services %s",
  "Brak przydziałów — node otrzymuje GALU od pierwszej pełnej epoki online.": "No allocations yet — a node receives GALU from its first full epoch online.",
  "MIESIĄCE": "MONTHS",
  "EPOKI": "EPOCHS",
  "Epoka %s": "Epoch %s",
  "w toku": "in progress",
  "ryczałty dobowe — ostatnie 30 dni": "daily flat fees — last 30 days",
  "Brak naliczeń — płatne funkcje nie były używane.":
      "No charges — paid features were not used.",
  "LoRa: odbiór ramek (AES)": "LoRa: frame receive (AES)",
  "LoRa: odbiór ramek jawnych": "LoRa: plain frame receive",
  "LoRa: wysyłka ramek": "LoRa: frame send",
  "Tunel (SSH / HA / panel)": "Tunnel (SSH / HA / panel)",
  "Nie można połączyć z nodem: %s": "Cannot reach the node: %s",
  "Ten node nie obsługuje MQTT — zaktualizuj firmware do 0.90 lub nowszego.":
      "This node does not support MQTT — update the firmware to 0.90 or newer.",
  "Podaj adres brokera": "Enter the broker address",
  "Zapisano — node łączy się z brokerem":
      "Saved — the node is connecting to the broker",
  "Połączony z brokerem · wysłano %s wiadomości":
      "Connected to the broker · %s messages sent",
  "Łączenie... %s": "Connecting... %s",
  "Włączone": "Enabled",
  "Wyłączone": "Disabled",
  "Node publikuje do brokera w Twojej sieci: status (online/offline), diagnostykę, encje (z auto-wykryciem w Home Assistant) i wiadomości. Działa też bez internetu — temat net/wan mówi, czy internet w domu żyje.":
      "The node publishes to a broker on your network: status (online/offline), diagnostics, entities (auto-discovered by Home Assistant) and messages. Works without internet too — the net/wan topic tells you whether your home's internet is alive.",
  "Adres brokera (IP w LAN)": "Broker address (LAN IP)",
  "Użytkownik (opcjonalnie)": "Username (optional)",
  "Hasło (opcjonalnie)": "Password (optional)",
  "Zapisywanie...": "Saving...",
  "Ten node nie obsługuje trybu awaryjnego — wymaga firmware 0.91+ na płytce z radiem LoRa (SX1262, wariant -lora).":
      "This node does not support emergency mode — it needs firmware 0.91+ on a board with a LoRa radio (SX1262, -lora variant).",
  "Zapisano — node nada te encje przy awarii":
      "Saved — the node will broadcast these entities during an outage",
  "TRYB AWARYJNY AKTYWNY — node nadaje te encje przez LoRa":
      "EMERGENCY MODE ACTIVE — the node is broadcasting these entities over LoRa",
  "Gdy node straci internet, dołączy wybrane encje (max %s) do ramki radiowej LoRa. Jeśli usłyszy go sąsiedni node albo brama, dostaniesz powiadomienie z ostatnimi wartościami — mimo że Twój dom jest offline.":
      "When the node loses internet, it attaches the selected entities (max %s) to its LoRa radio frame. If a neighboring node or gateway hears it, you get a notification with the last values — even though your home is offline.",
  "Node nie ma jeszcze żadnych encji.": "The node has no entities yet.",
  "Maksymalnie %s encje": "At most %s entities",
  "Zapisz (%s/%s)": "Save (%s/%s)",
  "Zarejestrowane w SENSMOS": "Registered with SENSMOS",
  "Brak tokenu FCM (usługi Google niedostępne?)":
      "No FCM token (Google services unavailable?)",
  "Niezarejestrowane": "Not registered",
  "Zarejestruj ponownie": "Register again",
  "Rejestrowanie...": "Registering...",
  "Token zarejestrowany — powiadomienia aktywne na tym urządzeniu.":
      "Token registered — notifications are active on this device.",
  "Rejestracja nie powiodła się — sprawdź internet i spróbuj ponownie.":
      "Registration failed — check your internet and try again.",
  "Powiadomienia rejestrują się automatycznie przy starcie aplikacji — jedna rejestracja obejmuje wszystkie Twoje nody (akcje skryptów, wiadomości, alarm o utracie łączności przez LoRa). Wyłączysz je w systemowych ustawieniach powiadomień.":
      "Notifications register automatically when the app starts — one registration covers all your nodes (script actions, messages, the LoRa connectivity-loss alarm). You can turn them off in the system notification settings.",
  "Brak powiadomień": "No notifications",
  // ── 1.5.42: plugin Raport łącza ──────────────────────────────
  "Raport łącza": "Connection report",
  "Jakość łącza w przeglądarce (beta)": "Connection quality in browser (beta)",
  "Łącze": "Link",
  "Okres": "Period",
  "ostatnie %s dni": "last %s days",
  "Przerwy w dostępie do internetu": "Internet outages",
  "Łączny czas bez internetu": "Total time without internet",
  "Najdłuższa przerwa": "Longest outage",
  "Pomiar niezależny, 24/7, stempel czasu NTP":
      "Independent measurement, 24/7, NTP timestamps",
  "%s dni": "%s days",
  "Twój internet (wina dostawcy)": "Your internet (provider's fault)",
  "przerw": "outages",
  "bez internetu": "without internet",
  "najdłuższa": "longest",
  "Pozostałe %s przerw to chwilowe prace po stronie SENSMOS — nie liczą się do raportu.":
      "The remaining %s interruptions were brief SENSMOS maintenance — they don't count toward the report.",
  "Raport skopiowany — wklej go do reklamacji":
      "Report copied — paste it into your complaint",
  "Kopiuj raport": "Copy report",
  "Brak zaników w tym okresie — łącze działało bez przerw. 🎉":
      "No outages in this period — your connection ran uninterrupted. 🎉",
  "internet nie działał (wina dostawcy)":
      "internet was down (provider's fault)",
  "serwis SENSMOS — nie liczy się do raportu":
      "SENSMOS maintenance — not counted in the report",
  // ── 1.5.43: plugin Panel LAN ─────────────────────────────────
  "Panel LAN": "LAN panel",
  "HTTP w LAN": "HTTP on LAN",
  "Urządzenie %s zamknęło połączenie bez odpowiedzi. Sprawdź adres IP i port oraz czy urządzenie działa po zwykłym HTTP (HTTPS przez tunel nie działa).": "The device %s closed the connection without answering. Check the IP address and port, and that the device serves plain HTTP (HTTPS does not work through the tunnel).",
  "Nie udało się połączyć z %s przez tunel.": "Could not connect to %s through the tunnel.",
  "Dodaj panel": "Add panel",
  "Edytuj panel": "Edit panel",
  "Nazwa": "Name",
  "Adres w LAN": "LAN address",
  "Tylko HTTP. Ciężkie panele (UniFi, HA) nie zadziałają — tunel jest wolny.":
      "HTTP only. Heavy panels (UniFi, HA) won't work — the tunnel is slow.",
  "Dodaj panele WWW z sieci noda (router, drukarka, Pi-hole…) — otworzysz je stąd z dowolnego miejsca, przez tunel.":
      "Add web panels from the node's network (router, printer, Pi-hole…) — you'll open them from anywhere, through the tunnel.",
  "Otwieram tunel do noda…": "Opening the tunnel to the node…",
  "Podaj adres w LAN": "Enter the LAN address",
  "LoRa awaryjne — słyszany radiem": "LoRa emergency — heard over radio",
  "LoRa awaryjne — bez internetu, słyszany %s temu przez %s":
      "LoRa emergency — no internet, heard %s ago by %s",
  // ── Panel Emergency (model v2) ──
  "Panel Emergency": "Emergency Panel",
  "Panel Emergency — encje i komenda": "Emergency Panel — entities & command",
  "Node bez internetu — nadaje przez LoRa":
      "Node offline — transmitting over LoRa",
  "Node ma łączność z serwerem (WS)": "Node is connected to the server (WS)",
  "Ostatnia ramka %s temu · usłyszał %s": "Last frame %s ago · heard by %s",
  "Brak ramek emergency — czekam na pierwszy beacon":
      "No emergency frames yet — waiting for the first beacon",
  "Ostatni kontakt WS: %s temu": "Last WS contact: %s ago",
  "Encje awaryjne": "Emergency entities",
  "Nie wybrano encji awaryjnych (Ustawienia noda → LoRa awaryjne)":
      "No emergency entities selected (Node settings → Emergency LoRa)",
  "odebrano %s temu": "received %s ago",
  "Komenda do noda": "Command to node",
  "Max 8 znaków. Node przekaże ją do inboxu, MQTT/HA i webhooka (jeśli ustawiony).":
      "Max 8 chars. The node forwards it to the inbox, MQTT/HA and the webhook (if set).",
  "Webhook przy komendzie (opcjonalny)": "Webhook on command (optional)",
  "Gdy node odbierze komendę przez LoRa, wyśle POST na ten adres w Twojej sieci (np. UniFi Protect). Komenda trafia też do inboxu i MQTT/HA.":
      "When the node receives a command over LoRa, it POSTs to this address on your network (e.g. UniFi Protect). The command also goes to the inbox and MQTT/HA.",
  "Wyślij przez LoRa": "Send via LoRa",
  "Komenda w kolejce — poleci przez najbliższy przekaźnik":
      "Command queued — will go out via the nearest relay",
  "Historia komend": "Command history",
  "ODEBRANA przez node": "RECEIVED by node",
  "wysłana": "sent",
  "nieudana": "failed",
  "w kolejce": "queued",
  "Wpisz komendę: 1-8 znaków ASCII, bez spacji":
      "Enter a command: 1-8 ASCII chars, no spaces",
  "Złe hasło": "Wrong password",
  "%s temu": "%s ago",
  "Tryb LoRa uzbraja się ~2 min po padzie; ramka leci co ~4 min":
      "LoRa mode arms ~2 min after the outage; a frame goes out every ~4 min",
  "Komenda LoRa jest dostępna, gdy node straci łączność z serwerem":
      "The LoRa command is available when the node loses its server connection",
  "LoRa awaryjne — ostatni epizod %s temu":
      "LoRa emergency — last episode %s ago",
  "Limit komend wyczerpany — spróbuj za ~%s min":
      "Command limit reached — try again in ~%s min",
  "Komendy w tej godzinie: %s/%s — airtime LoRa jest wspólny":
      "Commands this hour: %s/%s — LoRa airtime is shared",

  // ── 1.5.52: token ownera, lista celów SSH, widgety ──────────
  "Błędne hasło portfela.": "Wrong wallet password.",
  "Pytamy ostatni raz: apka zapamięta osobny klucz dostępu do tuneli, więc portfel może zostać zamknięty.":
      "Last time we ask: the app stores a separate tunnel access key, so the wallet can stay locked.",
  "Nie udało się wydać tokenu dostępu.": "Could not issue the access token.",
  "Podaj adres w sieci noda.": "Enter an address on the node’s network.",
  "Nowe połączenie": "New connection",
  "Edytuj połączenie": "Edit connection",
  "Maszyna w sieci noda — otworzysz ją stąd z dowolnego miejsca, przez tunel.":
      "A machine on the node’s network — open it from anywhere, through the tunnel.",
  "Cel widgetu „Terminal\"": "Target of the “Terminal” widget",
  "Widget na pulpicie otworzy od razu to połączenie, bez pytania.":
      "The home-screen widget opens this connection straight away, without asking.",
  "Cel widgetu na pulpicie": "Home-screen widget target",
  "Połączenie jednorazowe": "One-off connection",
  "Podaj adres w LAN.": "Enter an address on the LAN.",
  "Cel widgetu „Panel HA\"": "Target of the “HA panel” widget",
  "Widget na pulpicie otworzy od razu ten node, bez pytania.":
      "The home-screen widget opens this node straight away, without asking.",
  "Wybierz node — plugin zostanie do niego podpięty.":
      "Pick a node — the plugin will be added to it.",
  "Dodaj połączenie": "Add connection",
  "Nazwa celu": "Target name",
  "Panel WWW w sieci noda — router, drukarka, Pi-hole. Otworzysz go stąd z dowolnego miejsca, przez tunel.":
      "A web panel on the node’s network — router, printer, Pi-hole. Open it from anywhere, through the tunnel.",
  "Dodaj maszyny z sieci noda (serwer, NAS, Raspberry) — otworzysz je stąd z dowolnego miejsca, przez tunel.":
      "Add machines from the node’s network (server, NAS, Raspberry) — open them from anywhere, through the tunnel.",
  "Powiadomienia aktywne": "Notifications are on",
  "Nieaktywne — dotknij, aby włączyć": "Off — tap to turn on",
  "Nie udało się włączyć powiadomień.": "Could not turn notifications on.",
  "Nowy PIN musi mieć co najmniej 4 znaki.":
      "The new PIN must be at least 4 characters.",
  "Zły obecny PIN. Jeśli zmieniałeś go z innego telefonu, wpisz tamten; po przeflashowaniu noda PIN wraca do 123456.":
      "Wrong current PIN. If you changed it from another phone, enter that one; after re-flashing a node the PIN goes back to 123456.",
  "Za dużo prób — node blokuje zmianę na 30 sekund.":
      "Too many attempts — the node blocks changes for 30 seconds.",
  "Node odrzucił zmianę (HTTP %s).": "The node rejected the change (HTTP %s).",
  "Nie widzę noda pod %s — połącz telefon z tą samą siecią WiFi.":
      "No response from %s — connect the phone to the same WiFi network.",
  "PIN chroni lokalne API noda: ustawienia, skrypty, MQTT i tryb serwisowy. Zmiana działa tylko w sieci noda.":
      "The PIN protects the node’s local API: settings, scripts, MQTT and service mode. Changing it only works on the node’s network.",
  "Obecny PIN": "Current PIN",
  "Nowy PIN (min. 4 znaki)": "New PIN (at least 4 characters)",
  "Po zmianie inne telefony z tym nodem zachowają stary PIN — trzeba go tam poprawić w tym samym miejscu.":
      "After the change, other phones paired with this node keep the old PIN — fix it there in the same place.",
  "Node ma za stare oprogramowanie — zaktualizuj je.":
      "The node firmware is too old — please update it.",
  "Node ma za stare oprogramowanie (%s) — zaktualizuj je do 1.01 lub nowszego.":
      "The node firmware is too old (%s) — update it to 1.01 or newer.",
  "Ramka odrzucona — zerwane szyfrowanie tunelu.":
      "Frame rejected — the tunnel encryption broke.",
  "Zapisuję PIN…": "Saving the PIN…",
  "Ustaw nowy PIN": "Set a new PIN",
  "gdy PIN się rozjechał albo go nie pamiętasz":
      "when the PIN drifted apart or you do not remember it",
  "Nowy PIN": "New PIN",
  "Połączenie serwisowe jest już autoryzowane — starego PIN-u nie trzeba znać.":
      "The service connection is already authorised — you do not need to know the old PIN.",
  "PIN ustawiony. Inne telefony z tym nodem trzeba poprawić osobno.":
      "PIN set. Other phones paired with this node have to be fixed separately.",
  "Ustawiam PIN na nodzie...": "Setting the PIN on the node...",
  "Bez PIN-u sprzed zmiany nie odczytam kopii portfela z noda.":
      "Without the PIN from before the change I cannot read the wallet copy from the node.",
  "PIN sprzed zmiany": "PIN from before the change",
  "Kopia portfela na nodzie jest zaszyfrowana PIN-em, który obowiązywał w chwili jej zapisu. Podaj tamten PIN — nowy jest już ustawiony i zostaje.":
      "The wallet copy on the node is encrypted with the PIN that was in force when it was saved. Enter that PIN — the new one is already set and stays.",
  "Poprzedni PIN": "Previous PIN",
  "Pomiń": "Skip",
  "Odczytaj": "Read it",
  "Wiadomość": "Message",
  "Zwiń do paska": "Collapse to the bar",

  // ── 1.5.57: Store (Dysk) ──────────────────────────────
  "Zmniejsz o 1 GB (−%s GALU/dobę)": "Shrink by 1 GB (−%s GALU/day)",
  "Zmniejszam…": "Shrinking…",
  "Wykupić pakiet %s GB za %s GALU na dobę?":
      "Buy a %s GB package for %s GALU a day?",
  "Opłata nalicza się za każdą dobę, także przy pustym pakiecie. Pakiet zamkniesz w każdej chwili.":
      "You are charged for every day, an empty package included. You can close it at any time.",
  "Zamykam pakiet…": "Closing the package…",
  "Zamknij pakiet": "Close the package",
  "Zamknąć pakiet?": "Close the package?",
  "Usunie %s plików u sprzedawców. Opłaty kończą się z tą dobą, ponowny zakup zaczyna od zera.":
      "This deletes %s files at the sellers. Charges stop with today; buying again starts from scratch.",
  "Pakiet zamknięty": "Package closed",
  "Dodatki": "Additions",
  "Brama LoRa": "LoRa gateway",
  "meldunków: %s": "reports: %s",
  "od %s": "since %s",
  "offline": "offline",
  "oferowane %s GB · zajęte %s GB": "offered %s GB · %s GB used",
  "kopii u Ciebie: %s · dowody 7 dni: %s ✓ %s ✗":
      "copies held: %s · proofs 7d: %s ✓ %s ✗",
  "otrzymane 7 dni: %s · łącznie: %s GALU": "received 7d: %s · total: %s GALU",
  "Odłączyć %s?": "Detach %s?",
  "Token przystawki zostanie odebrany, agent natychmiast traci dostęp.":
      "The attachment's token is revoked; the agent loses access immediately.",
  "Odłącz": "Detach",
  "Odłączono": "Detached",
  "Miejsce na pliki u innych właścicieli nodów, szyfrowane w telefonie.":
      "Space for your files at other node owners, encrypted on the phone.",
  "Kup miejsce": "Buy storage",
  "plików: %s · %s GALU na dobę": "files: %s · %s GALU per day",
  "Zaległość: %s dni — wysyłki wstrzymane, doładuj GALU":
      "Arrears: %s days — uploads paused, top up GALU",
  "Ukryj kartę": "Hide the card",
  "Karta ukryta — włączysz ją w Ustawieniach":
      "Card hidden — turn it back on in Settings",
  "Storage na ekranie nodów": "Storage on the nodes screen",
  "karta pakietu pod listą nodów": "package card under the node list",
  "Obiekt bez klucza (wysyłka testowa) — nie da się odszyfrować":
      "Object without a key (test upload) — cannot be decrypted",
  "Dysk": "Storage",
  "Miejsce w sieci": "Space in the network",
  "Sprzedawców online: %s": "Sellers online: %s",
  "Wolnych pakietów: %s": "Free packages: %s",
  "Tryb testowy": "Test mode",
  "Wykup pakiet %s GB (%s GALU/dobę)": "Buy a %s GB package (%s GALU/day)",
  "Brak wolnego miejsca — wróć później": "No free space — come back later",
  "Pakiet %s GB · zajęte %s GB": "Package %s GB · %s GB used",
  "%s GALU na dobę · kopii: %s": "%s GALU per day · copies: %s",
  "Dokup 1 GB (+%s GALU/dobę)": "Add 1 GB (+%s GALU/day)",
  "Dodaj plik": "Add a file",
  "Brak plików": "No files yet",
  "kopii: %s": "copies: %s",
  "Wykupuję pakiet…": "Buying the package…",
  "Dokupuję…": "Adding space…",
  "Szyfrowanie…": "Encrypting…",
  "Test odtworzenia": "Test restore",
  "Cotygodniowy test odtworzenia": "Weekly restore test",
  "Pobiera jeden losowy plik teraz i co 7 dni, gdy Dysk jest otwarty.": "Downloads one random file now and every 7 days while Store is open.",
  "Testuję odtworzenie…": "Testing restore…",
  "Test odtworzenia OK": "Restore test OK",
  "Pobieranie nie powiodło się. Nod nieznany.": "Download failed. Node unknown.",
  "Błąd pobierania. Nody uczestniczące w próbie · %s": "Download failed. Nodes involved · %s",
  "Nody pakietu · %s": "Package nodes · %s",
  "Błąd integralności pliku": "Integrity check failed",
  "Nie udało się wykonać testu odtworzenia.": "Could not run the restore test.",
  "Nie udało się zapisać ustawień testu.": "Could not save the test settings.",
  "Pobieranie…": "Downloading…",
  "Odszyfrowywanie…": "Decrypting…",
  "Pobrano: %s": "Saved: %s",
  "Plik jest pusty": "The file is empty",
  "Za duży plik do pobrania na telefon (limit %s MB)":
      "Too large to download to the phone (limit %s MB)",
  "Usunąć %s?": "Delete %s?",
  "Portfel wymagany": "Wallet required",

  // ── dopisane 2026-09-09: brakowało tłumaczeń, obcojęzyczny user widział polski tekst ──
  "%s GB · %s GALU na dobę": "%s GB · %s GALU per day",
  "Do wyboru teraz: %s GB": "Available right now: %s GB",
  "LoRa": "LoRa",
  "Sprzedawców gotowych: %s · wolne w sieci: %s GB":
      "Sellers ready: %s · free in the network: %s GB",
  "Twoje pliki szyfruje telefon kluczem z portfela. Sprzedawcy trzymają szyfrogram w %s kopiach u różnych właścicieli i nie mogą go odczytać.":
      "Your phone encrypts the files with a key from your wallet. Sellers hold the ciphertext in %s copies at different owners and cannot read it.",
  "Wykup %s GB": "Buy %s GB",
  "Zobacz, ile miejsca ma sieć": "See how much space the network has",
  // ── archiwum pomiarów 2026-09-09 ──
  "Archiwum pomiarów": "Measurement archive",
  "Pomiary z Twoich nodów kasujemy po 48 godzinach. Włącz, a raz na dobę wylądują w tym pakiecie — zaszyfrowane Twoim kluczem, więc my ich nie odczytamy. Rok historii jednego noda to kilka MB.":
      "We delete measurements from your nodes after 48 hours. Switch this on and once a day they land in this package — encrypted with your key, so we cannot read them. A year of one node's history is a few MB.",
  "Wstrzymane: %s — przestaw przełącznik, żeby wznowić.":
      "Paused: %s — flip the switch to resume.",
  "Ostatnia zapisana doba: %s": "Last archived day: %s",
  "Pierwsza paczka pojawi się po najbliższej pełnej dobie.":
      "The first bundle appears after the next full day.",
  "Włączam archiwum…": "Turning the archive on…",
  "Wyłączam archiwum…": "Turning the archive off…",
  // ── konto bez noda 2026-09-09 ──
  "Chcę tylko miejsce na pliki": "I just want space for files",
  "Zakładamy portfel, node nie jest potrzebny.":
      "We create a wallet for you; no node needed.",
  "Portfel gotowy: %s. Zapisz klucz (Portfel → Klucz prywatny) — bez noda to jedyna kopia.":
      "Wallet ready: %s. Save the key (Wallet → Private key) — without a node it is the only copy.",
  "albo bez własnego sprzętu": "or without hardware of your own",
  "GALU dostaniesz od kogoś, kto ma nody, albo wpłacisz je w portfelu.":
      "You can get GALU from someone who runs nodes, or deposit it in your wallet.",
  // ── obietnice na ekranie powitalnym 2026-09-09 ──
  "Twoja domowa sieć z dowolnego miejsca — bez VPN-u":
      "Your home network from anywhere — no VPN",
  "Home Assistant bez abonamentu": "Home Assistant without a subscription",
  "LoRa działa, gdy internet nie działa":
      "LoRa works when the internet doesn't",
  "Zaszyfrowane miejsce na pliki u innych":
      "Encrypted space for files at other people's",
  "Zatrzymaj": "Stop",
  "Księgowanie odbioru…": "Booking the claim…",
  "Wysłano: %s": "Sent: %s",
  "bezpośrednio": "direct",
  "przez serwer": "via the server",
  "Dostępna nowsza wersja: sensmos-store.py":
      "A newer version is available: sensmos-store.py",
  "Nie udało się sprawdzić stanu pakietu": "Could not check the package",
  "To nie znaczy, że coś zginęło — Twoje pliki leżą u sprzedawców niezależnie od tego połączenia. Spróbuj za chwilę.":
      "It does not mean anything is lost — your files sit on the sellers' disks regardless of this connection. Try again in a moment.",
  "Sprawdzam…": "Checking…",
  "Sparowane urządzenia": "Paired devices",
  "komputery i Home Assistant z dostępem do konta": "computers and Home Assistant with access to this account",
  "Sparuj urządzenie": "Pair a device",
  "to urządzenie": "this device",
  "Dostęp znika natychmiast. Jeśli to token tego telefonu, powiadomienia i tunele odłączą się do czasu ponownego zalogowania.":
      "Access ends at once. If this is this phone's token, notifications and tunnels drop until it signs in again.",
  "Urządzenie sparowane z kontem wchodzi tokenem, nie portfelem. Portfel zostaje w telefonie i nigdy go nie opuszcza.":
      "A paired device gets in with a token, not the wallet. The wallet stays on this phone and never leaves it.",
  "Nic jeszcze nie sparowano.": "Nothing paired yet.",
  "bez nazwy": "unnamed",
  "ostatnio: %s": "last used: %s",
  "Urządzenie, które parujesz (np. komputer albo Home Assistant), pokaże kod. Wpisz go tutaj — albo zeskanuj, jeśli widać kod QR.":
      "The device you're pairing (e.g. a computer or Home Assistant) shows a code. Type it here — or scan it if a QR code is shown.",
  "Kod z urządzenia": "Code from the device",
  "Zeskanuj": "Scan",
  "Zeskanuj kod": "Scan the code",
  "Sprawdź kod": "Check the code",
  "„%s\" prosi o dostęp do konta": "“%s” is asking for access to the account",
  "Zaznacz, co temu urządzeniu wolno. Możesz to odebrać w każdej chwili.":
      "Tick what this device may do. You can take it back at any time.",
  "Może czytać pliki": "May read files",
  "Bez tego urządzenie wyśle pliki i zobaczy listę, ale nie otworzy żadnego. Odłączenie odbiera dostęp do konta, ale NIE odbiera klucza, który już dostało.":
      "Without this the device can upload and see the list, but cannot open anything. Unpairing takes back account access, but NOT the key it already received.",
  "Szukam…": "Looking…",
  "Paruję…": "Pairing…",
  "Włącz lokalizację w telefonie": "Turn on location on your phone",
  "Pozycja jest za daleko od miejsca, z którego łączy się brama (%s). Brama jest sparowana, ale bez pozycji nie otrzymuje przydziału.": "The position is too far from where the gateway connects from (%s). The gateway is paired, but without a position it receives no allocation.",
  "Pozycja jest w innym kraju niż łącze bramy. Brama jest sparowana, ale bez pozycji nie otrzymuje przydziału.": "The position is in a different country than the gateway's connection. The gateway is paired, but without a position it receives no allocation.",
  "Nie udało się ustawić pozycji (%s).": "Could not set the position (%s).",
  "EUI bramy to 16 znaków szesnastkowych": "The gateway EUI is 16 hexadecimal characters",
  "Podaj pozycję bramy": "Enter the gateway position",
  "Brama nie wysyła teraz danych do sensmos.com:1700. Dopisz ten adres w forwarderze bramy i spróbuj za minutę.": "The gateway is not sending to sensmos.com:1700 right now. Add this address in the gateway's forwarder and try again in a minute.",
  "Ta brama jest już sparowana z innym portfelem.": "This gateway is already paired with another wallet.",
  "Brama sparowana": "Gateway paired",
  "Brama LoRaWAN": "LoRaWAN gateway",
  "Dodaj bramę LoRaWAN": "Add LoRaWAN gateway",
  "W panelu bramy (packet forwarder → dodatkowy serwer) dopisz serwer sensmos.com:1700. Gdy brama zacznie do nas wysyłać, wpisz tu jej EUI. Brama słyszy nody Sensmos, nadaje beacon i otrzymuje przydział jak node.": "In the gateway's panel (packet forwarder → additional server) add the server sensmos.com:1700. Once the gateway starts sending to us, enter its EUI here. The gateway hears Sensmos nodes, transmits a beacon and receives an allocation like a node.",
  "EUI bramy": "Gateway EUI",
  "Nazwa (opcjonalnie)": "Name (optional)",
  "np. brama na dachu": "e.g. rooftop gateway",
  "Szerokość": "Latitude",
  "Długość": "Longitude",
  "Jestem przy bramie — użyj pozycji telefonu": "I'm at the gateway — use the phone's position",
  "Pozycja musi zgadzać się z krajem i okolicą, z której łączy się brama.": "The position must match the country and area the gateway connects from.",
  "Sparuj z portfelem": "Pair with wallet",
  "Bez pozycji — brama nie otrzymuje przydziału. Ustaw pozycję.": "No position — the gateway receives no allocation. Set the position.",
  "Nazwa i pozycja": "Name and position",
  "Odepnij bramę": "Unpair gateway",
  "Dodaj bramę LoRaWAN (np. RAK, Dragino)": "Add LoRaWAN gateway (e.g. RAK, Dragino)",
  "Nowa pozycja odrzucona — zostaje poprzednia, brama dalej otrzymuje przydział.": "New position rejected — the previous one stays, the gateway keeps receiving its allocation.",
  "Wpisana pozycja jest za daleko od miejsca, z którego łączy się brama (%s). Przyjęliśmy przybliżoną pozycję z łącza.": "The entered position is too far from where the gateway connects from (%s). We used an approximate position from its connection.",
  "Wpisana pozycja jest w innym kraju niż łącze bramy. Przyjęliśmy przybliżoną pozycję z łącza.": "The entered position is in a different country than the gateway's connection. We used an approximate position from its connection.",
  "Podaj obie współrzędne albo zostaw obie puste": "Enter both coordinates or leave both empty",
  "Pozycja jest opcjonalna — bez niej bierzemy przybliżoną z łącza bramy. Wpisana musi zgadzać się z krajem i okolicą łącza.": "The position is optional — without it we use an approximate one from the gateway's connection. An entered position must match the country and area of that connection.",
  "Pozycja: wpisana": "Position: entered",
  "Pozycja: przybliżona z łącza bramy": "Position: approximate, from the gateway's connection",
  "Bez pozycji — brama nie otrzymuje przydziału.": "No position — the gateway receives no allocation.",
  "Słyszy nodów: %s · słyszą ją: %s (24 h)": "Hears nodes: %s · heard by: %s (24 h)",
  "Ramki Sensmos (24 h): %s": "Sensmos frames (24 h): %s",
  "Beacon: jeszcze nie nadany": "Beacon: not sent yet",
  "Beacon: przed chwilą": "Beacon: just now",
  "Beacon: %s temu": "Beacon: %s ago",
  "brama odrzuciła (%s)": "gateway rejected it (%s)",
  "Otrzymane: %s GALU": "Received: %s GALU",
  "Odpiąć bramę?": "Unpair this gateway?",
  "Brama %s zniknie z Twojego portfela i przestanie otrzymywać przydział. Możesz ją później sparować ponownie po EUI. Otrzymane GALU zostają w portfelu.": "Gateway %s will be removed from your wallet and stop receiving allocations. You can pair it again later by its EUI. GALU already received stays in your wallet.",
  "Brama odpięta": "Gateway unpaired",
  "Zapisano": "Saved",
  "Zegar telefonu odbiega o ponad godzinę — włącz automatyczny czas i spróbuj ponownie.": "Your phone's clock is off by more than an hour — turn on automatic time and try again.",
  "Nie udało się sparować bramy (%s).": "Could not pair the gateway (%s).",
  // ── Urządzenie LoRa (komunikator) — parowanie z portfelem (1.5.81) ──
  "Dodaj urządzenie LoRa (komunikator)": "Add LoRa device (communicator)",
  "Dodaj urządzenie LoRa": "Add LoRa device",
  "Szukam urządzeń w sieci…": "Looking for devices on the network…",
  "Połącz telefon z tą samą siecią WiFi co urządzenie.": "Connect your phone to the same WiFi network as the device.",
  "Nie znaleziono urządzenia w tej sieci. Sprawdź, czy urządzenie jest podłączone do Twojego WiFi (pierwsze uruchomienie: sieć SENSMOS-…, hasło 12345678).": "No device found on this network. Check that the device is connected to your WiFi (first start: network SENSMOS-…, password 12345678).",
  "Szukaj ponownie": "Search again",
  "Komunikator": "Communicator",
  "Urządzenie w sieci nie odpowiada. Spróbuj ponownie.": "The device on the network isn't responding. Try again.",
  "Urządzenie potwierdza parowanie przez radio…": "The device is confirming pairing over radio…",
  "ID urządzenia to 8 znaków szesnastkowych": "The device ID is 8 hexadecimal characters",
  "Urządzenie sparowane": "Device paired",
  "Nie dotarło potwierdzenie z urządzenia. Sprawdź, czy jest w zasięgu noda lub bramy Sensmos, i spróbuj ponownie.": "No confirmation arrived from the device. Check that it's within range of a Sensmos node or gateway and try again.",
  "Serwer jeszcze nie słyszał tego urządzenia. Włącz je w zasięgu noda lub bramy Sensmos i spróbuj za minutę.": "The server hasn't heard this device yet. Switch it on within range of a Sensmos node or gateway and try again in a minute.",
  "To urządzenie jest sparowane z innym portfelem.": "This device is paired with another wallet.",
  "Ktoś właśnie paruje to urządzenie. Spróbuj za 3 minuty.": "Someone is pairing this device right now. Try again in 3 minutes.",
  "Nie udało się sparować (%s).": "Could not pair (%s).",
  // ── Urządzenie LoRa (komunikator) — wiadomości z telefonu (1.5.82) ──
  "Urządzenia LoRa": "LoRa devices",
  "Urządzenie LoRa": "LoRa device",
  "słyszą: %s": "heard by: %s",
  "nikt w ostatnich 6 h": "no one in the last 6 h",
  "Wiadomość idzie przez bramę Sensmos, która słyszy urządzenie. Wiadomości z urządzenia przychodzą jako powiadomienia (dzwonek).": "Messages go out through a Sensmos gateway that hears the device. Messages from the device arrive as notifications (bell).",
  "Wiadomość do urządzenia": "Message to the device",
  "wysłano radiem": "sent over radio",
  "doręczono ✓": "delivered ✓",
  "nie doręczono": "not delivered",
  "Wiadomość jest pusta, dłuższa niż 100 bajtów albo zawiera niedozwolone znaki.": "The message is empty, longer than 100 bytes or contains disallowed characters.",
  "To urządzenie nie jest sparowane z Twoim portfelem.": "This device isn't paired with your wallet.",
  "Nie udało się wysłać wiadomości (%s).": "Could not send the message (%s).",
  // ── Komunikator przez BLE — zakładka „Komunikator” (1.5.83) ──
  "Komunikator łączy się z telefonem przez Bluetooth. Telefon jest ekranem i klawiaturą, a komunikator wysyła i odbiera wiadomości radiem.": "The communicator connects to your phone over Bluetooth. The phone is the screen and keyboard; the communicator sends and receives messages over radio.",
  "Dodaj swój komunikator": "Add your communicator",
  "Dodaj komunikator": "Add communicator",
  "Moje komunikatory przez internet": "My communicators over the internet",
  "Wiadomości": "Messages",
  "Urządzenie": "Device",
  "Połączono": "Connected",
  "Łączę z komunikatorem…": "Connecting to the communicator…",
  "Brak połączenia — łączę ponownie…": "Not connected — reconnecting…",
  "Łączę z %s…": "Connecting to %s…",
  "Telefon poprosi o PIN — znajdziesz go na ekranie komunikatora (domyślnie 123456).": "Your phone will ask for a PIN — you'll find it on the communicator's screen (default 123456).",
  "Brak komunikatorów w pobliżu. Włącz komunikator i trzymaj go blisko telefonu.": "No communicators nearby. Switch the communicator on and keep it close to your phone.",
  "Nie udało się połączyć z komunikatorem. Sprawdź PIN i spróbuj ponownie.": "Could not connect to the communicator. Check the PIN and try again.",
  "Brak wiadomości. Wiadomość wysłana stąd idzie radiem na Twoje konto Sensmos (Home Assistant i powiadomienia).": "No messages. A message sent from here goes over radio to your Sensmos account (Home Assistant and notifications).",
  "Wiadomość do Twojego konta Sensmos": "Message to your Sensmos account",
  "Brak pasma radiowego, spróbuj za chwilę": "No radio airtime left, try again in a moment",
  "Radio komunikatora nie działa.": "The communicator's radio isn't working.",
  "Komunikator nie odpowiada.": "The communicator isn't responding.",
  "Komunikator odrzucił polecenie (%s).": "The communicator rejected the command (%s).",
  "Radio działa": "Radio is working",
  "Nadawanie w ostatniej godzinie: %s s z %s s": "Transmitting in the last hour: %s s of %s s",
  "Komunikator ma domyślny PIN 123456 — zmień go, żeby nikt obcy się z nim nie połączył.": "The communicator has the default PIN 123456 — change it so no stranger can connect to it.",
  "Nazwa komunikatora": "Communicator name",
  "Nazwa może mieć najwyżej 10 znaków.": "The name can be at most 10 characters.",
  "Widoczność": "Visibility",
  "Wybierz, kto może Cię zobaczyć.": "Choose who can see you.",
  "Ukryty": "Hidden",
  "W pobliżu": "Nearby",
  "Na mapie": "On the map",
  "Nie ma Cię na mapie ani w „w pobliżu”. Sieć i tak przenosi Twoje wiadomości.": "You're not on the map or in “nearby”. The network still carries your messages.",
  "Inne komunikatory słyszane przez te same bramy widzą Cię na liście „w pobliżu”.": "Other communicators heard by the same gateways see you in their “nearby” list.",
  "Kropka na publicznej mapie przy bramie, która Cię słyszy (przybliżona, bez GPS).": "A dot on the public map next to the gateway that hears you (approximate, no GPS).",
  "Bezpieczeństwo": "Security",
  "PIN, o który telefon pyta przy pierwszym połączeniu z komunikatorem.": "The PIN a phone asks for when it first connects to the communicator.",
  "Nowy PIN Bluetooth (6 cyfr)": "New Bluetooth PIN (6 digits)",
  "PIN to dokładnie 6 cyfr.": "The PIN is exactly 6 digits.",
  "PIN zmieniony. Inne telefony muszą wpisać nowy PIN.": "PIN changed. Other phones must enter the new PIN.",
  "Przypisz do mojego portfela": "Assign to my wallet",
  "Nieprzypisany": "Not assigned",
  "Przypisany do Twojego portfela": "Assigned to your wallet",
  "Przypisany do innego portfela (%s)": "Assigned to another wallet (%s)",
  "Zapomnij komunikator": "Forget communicator",
  "Zapomnieć ten komunikator?": "Forget this communicator?",
  "Zapomnij": "Forget",
  "Ten telefon nie jest już sparowany z komunikatorem. Zapomnij go i dodaj ponownie.": "This phone is no longer paired with the communicator. Forget it and add it again.",
  // ── Komunikator: podłączenie bez PIN-u i okien, konto (1.5.84) ──
  "Bez PIN-u każdy telefon w zasięgu Bluetooth może się podłączyć.": "Without a PIN any phone within Bluetooth range can connect.",
  "Dodaj do konta": "Add to account",
  "Dodano do konta": "Added to account",
  "Komunikator potwierdza przez radio…": "The communicator is confirming over radio…",
  "Konto": "Account",
  "Ktoś właśnie dodaje ten komunikator do konta. Spróbuj za 3 minuty.": "Someone is adding this communicator to an account right now. Try again in 3 minutes.",
  "Na Twoim koncie": "On your account",
  "Na koncie": "On account",
  "Na pewno?": "Sure?",
  "Na innym koncie (%s)": "On another account (%s)",
  "Nazwa zapisana": "Name saved",
  "Nie dotarło potwierdzenie z komunikatora. Sprawdź, czy jest w zasięgu noda lub bramy Sensmos, i spróbuj ponownie.": "No confirmation came from the communicator. Check that it's within range of a Sensmos node or gateway and try again.",
  "Nie jest na koncie. Działa i bez tego.": "Not on an account. It works without one too.",
  "Nie udało się odpiąć (%s).": "Couldn't remove it from the account (%s).",
  "Nie udało się odpiąć — sprawdź internet.": "Couldn't remove it from the account — check your internet.",
  "Nie udało się dodać do konta (%s).": "Couldn't add it to the account (%s).",
  "Nie udało się podłączyć komunikatora. Trzymaj go blisko telefonu i spróbuj ponownie.": "Couldn't connect the communicator. Keep it close to your phone and try again.",
  "Nowy PIN komunikatora": "New communicator PIN",
  "Odpięty od konta": "Removed from account",
  "Odłącz komunikator": "Disconnect communicator",
  "PIN": "PIN",
  "PIN komunikatora": "Communicator PIN",
  "PIN usunięty": "PIN removed",
  "Podaj PIN komunikatora.": "Enter the communicator's PIN.",
  "Podaj PIN ›": "Enter PIN ›",
  "Podłącz": "Connect",
  "Podłączony": "Connected",
  "Stuknij jeszcze raz, żeby odłączyć": "Tap again to disconnect",
  "Stuknij jeszcze raz, żeby usunąć PIN": "Tap again to remove the PIN",
  "Telefony, które nie znają PIN-u, poproszą o niego przy podłączeniu.": "Phones that don't know the PIN will ask for it when connecting.",
  "Telefony, które nie znają PIN-u, poproszą o niego przy podłączeniu. Ten telefon zapamięta go sam.": "Phones that don't know the PIN will ask for it when connecting. This phone remembers it by itself.",
  "Ten komunikator jest na innym koncie.": "This communicator is on another account.",
  "Ten komunikator ma PIN. Podaj go raz — telefon go zapamięta.": "This communicator has a PIN. Enter it once — your phone will remember it.",
  "Ustaw PIN": "Set PIN",
  "Usuń PIN": "Remove PIN",
  "Za dużo prób. Spróbuj ponownie za minutę.": "Too many attempts. Try again in a minute.",
  "Zapisz PIN": "Save PIN",
  "Zły PIN.": "Wrong PIN.",
  // ── Komunikator: W pobliżu (1.5.85) ──
  "%s min temu": "%s min ago",
  "%s h temu": "%s h ago",
  "Brama Sensmos": "Sensmos gateway",
  "Nod Sensmos": "Sensmos node",
  "Podłącz komunikator, żeby zobaczyć, kto jest w pobliżu.": "Connect the communicator to see who's nearby.",
  "Na razie nikogo. Komunikatory ogłaszają się co kilkanaście minut, bramy i nody co pół godziny.": "Nobody yet. Communicators announce themselves every 15 minutes or so, gateways and nodes every half hour.",
  "Ogłoś się teraz": "Announce now",
  // ── Komunikator: grupy (1.5.86) ──
  "Grupy": "Groups",
  "Grupa": "Group",
  "odcisk": "fingerprint",
  "w sieci": "on the network",
  "czeka na potwierdzenie sieci": "waiting for network confirmation",
  "Podłącz komunikator, żeby zobaczyć jego grupy.": "Connect the communicator to see its groups.",
  "Brak grup. Grupa to wspólny klucz: kto go ma, pisze i czyta. Klucz przekazujesz sam — domownikom, znajomym, na Discordzie.": "No groups. A group is a shared key: whoever has it can write and read. You hand the key out yourself — to family, friends, on Discord.",
  "Nowa grupa": "New group",
  "Masz już %s grup": "You already have %s groups",
  "Klucz musi mieć co najmniej 8 znaków. Najlepiej wylosuj go.": "The key must be at least 8 characters. Best to generate one.",
  "Komunikator ma już 8 grup.": "The communicator already has 8 groups.",
  "Nazwa (widzisz ją tylko Ty)": "Name (only you see it)",
  "Klucz grupy": "Group key",
  "Wylosuj": "Generate",
  "Kto ma ten sam klucz, jest w tej grupie — przekaż go sam (domownikom, znajomym, na Discordzie). Możesz też wkleić klucz, który ktoś Ci dał. Serwer Sensmos dostaje tylko odcisk klucza, nie klucz.": "Whoever has the same key is in this group — hand it out yourself (family, friends, Discord). You can also paste a key someone gave you. The Sensmos server only gets the key's fingerprint, not the key.",
  "Zapisz grupę": "Save group",
  "Wiadomość do grupy": "Message to the group",
  "Brak wiadomości. Wiadomość leci radiem do członków grupy w zasięgu i przez sieć do pozostałych.": "No messages. A message goes over radio to group members in range and over the network to the rest.",
  // ── Komunikator: rozmowy i sposób wysyłania (1.5.87) ──
  "Rozmowy": "Chats",
  "Twoje ID: %s": "Your ID: %s",
  "Odblokuj portfel, żeby uruchomić rozmowy.": "Unlock your wallet to start chats.",
  "Brak rozmów. Dodaj kontakt po jego ID albo z listy „W pobliżu”.": "No chats. Add a contact by their ID or from the “Nearby” list.",
  "Dodaj kontakt": "Add contact",
  "ID to 8 znaków: cyfry 0–9 i litery a–f.": "An ID is 8 characters: digits 0–9 and letters a–f.",
  "Nie znaleziono. To ID musi być choć raz w sieci i mieć widoczność „W pobliżu” lub „Na mapie”.": "Not found. This ID must have been on the network at least once, with visibility “Nearby” or “On the map”.",
  "ID komunikatora": "Communicator ID",
  "Znajdź": "Find",
  "Nazwa kontaktu": "Contact name",
  "Brak internetu i podłączonego komunikatora — wiadomość nie wyszła.": "No internet and no connected communicator — the message wasn't sent.",
  "Brak wiadomości.": "No messages.",
  "Sposób wysyłania": "Sending method",
  "Automatycznie": "Automatic",
  "Zawsze radiem": "Always by radio",
  "Wiadomości wychodzą tylko przez ten komunikator (radio).": "Messages go out only through this communicator (radio).",
  "Najpierw internet; bez internetu przez ten komunikator (radio).": "Internet first; without internet through this communicator (radio).",
  "Kopiuj klucz grupy": "Copy group key",
  // ── Komunikator: nazwy, W pobliżu, ekran startowy (1.5.88) ──
  "Chcę korzystać bez noda (tylko portfel)": "I want to use it without a node (wallet only)",
  "Moja nazwa": "My name",
  "Ustaw swoją nazwę": "Set your name",
  "Moja nazwa — widzą ją inni przy Twoich wiadomościach": "My name — others see it next to your messages",
  "Najwyżej 10 znaków. Inni widzą ją przy Twoich wiadomościach i na liście „W pobliżu”. Idzie też radiem, bez internetu.": "Up to 10 characters. Others see it next to your messages and in the “Nearby” list. It also travels over radio, without internet.",
  "Zmień nazwę": "Rename",
  "Komunikator bez właściciela": "Communicator without an owner",
  // ── Komunikator: prawdziwe przyczyny niewysłania (1.5.89) ──
  "Serwer odrzucił wiadomość (%s).": "The server rejected the message (%s).",
  "Ustawione „Zawsze radiem”, a komunikator nie jest podłączony — wiadomość nie wyszła.": "“Always by radio” is set, but the communicator isn't connected — the message wasn't sent.",
  "„Zawsze radiem” — komunikator nie jest podłączony.": "“Always by radio” — the communicator isn't connected.",
  "Nie ma już tego kontaktu.": "This contact no longer exists.",
  "Nie ma już tej grupy.": "This group no longer exists.",
  // ── Komunikator: wybór wyświetlacza (1.5.90) ──
  "Wyświetlacz": "Display",
  "Brak": "None",
  "OLED 0,96″ (Heltec V3)": "OLED 0.96″ (Heltec V3)",
  "Heltec Wireless Paper V1.0": "Heltec Wireless Paper V1.0",
  "Heltec Wireless Paper V1.1": "Heltec Wireless Paper V1.1",
  "Heltec Wireless Paper V1.1.1 / V1.2": "Heltec Wireless Paper V1.1.1 / V1.2",
  "OLED, gdy odpowiada; Heltec bez OLED → Wireless Paper V1.1.1 / V1.2.": "OLED when it responds; a Heltec without OLED → Wireless Paper V1.1.1 / V1.2.",
  "ekran nie odpowiada — wybierz inny typ": "the screen is not responding — pick another type",
  "Ekranem jest telefon.": "Your phone is the screen.",
  "bez ekranu": "no screen",
  "Działa teraz: %s": "Active now: %s",
  "Zmiana restartuje komunikator.": "Changing it restarts the communicator.",
  "Komunikator restartuje się z nowym ekranem…": "The communicator is restarting with the new screen…",
  // komunikator: aktualizacja przez Bluetooth (0.20-kom)
  "Aktualizacja": "Update",
  "Aktualizacja nie mieści się w tym komunikatorze. Zaktualizuj go raz przez USB.": "This update does not fit this communicator. Update it once over USB.",
  "Aktualizacja z telefonu przez Bluetooth działa od firmware 0.20-kom. Tę wersję zaktualizuj raz przez USB, potem już z apki.": "Updating from the phone over Bluetooth works from firmware 0.20-kom. Update this version once over USB, after that from the app.",
  "Aktualizuj": "Update",
  "Dostępna wersja %s": "Version %s available",
  "FW %s": "FW %s",
  "Komunikator odrzucił aktualizację (podpis się nie zgadza).": "The communicator rejected the update (signature does not match).",
  "Masz aktualną wersję": "You are up to date",
  "Nie udało się pobrać aktualizacji — sprawdź internet.": "Could not download the update — check your internet.",
  "Ok. %s kB przez Bluetooth, kilka minut. W razie kłopotu komunikator sam wraca na poprzednią wersję.": "About %s kB over Bluetooth, a few minutes. If anything goes wrong, the communicator returns to the previous version by itself.",
  "Plik dotarł uszkodzony. Spróbuj jeszcze raz.": "The file arrived damaged. Try again.",
  "Pobieram %s…": "Downloading %s…",
  "Przerwane połączenie Bluetooth. Komunikator został na starej wersji; spróbuj jeszcze raz bliżej.": "Bluetooth connection lost. The communicator stayed on the old version; try again closer.",
  "Ta wersja już jest w komunikatorze.": "The communicator already has this version.",
  "Wersja %s jeszcze się sprawdza (zatwierdzi się sama po półtorej minuty pracy).": "Version %s is still being checked (it confirms itself after a minute and a half of running).",
  "Wersja %s nie wystartowała poprawnie, więc komunikator wrócił na poprzednią.": "Version %s did not start correctly, so the communicator went back to the previous one.",
  "Wgrane. Komunikator uruchamia się na %s i sam zatwierdzi wersję po półtorej minuty pracy; gdyby nie wstał, wróci na poprzednią.": "Done. The communicator is restarting on %s and confirms the version itself after a minute and a half; if it does not come up, it returns to the previous one.",
  "Wgrywam przez Bluetooth — trzymaj telefon przy komunikatorze.": "Installing over Bluetooth — keep the phone next to the communicator.",
  // komunikator: mosty Meshtastic/MeshCore w apce
  "Bez mostu": "No bridge",
  "Most do grupy Sensmos": "Bridge to a Sensmos group",
  "Mosty": "Bridges",
  "Najpierw dołącz do grupy albo ją utwórz (zakładka Grupy).": "First join or create a group (Groups tab).",
  "Nie podłączone": "Not connected",
  "Nie widzę żadnego radia. Sprawdź, czy ma włączony Bluetooth i jest blisko.": "No radio found. Check that its Bluetooth is on and it is close.",
  "Podłącz %s": "Connect %s",
  "Podłącz przez Bluetooth swoje radio Meshtastic albo MeshCore (obok komunikatora Sensmos). Kanały radia widać tutaj jak rozmowy, a most przenosi je do grupy Sensmos i z powrotem. Radio nadaje w swojej sieci; Sensmos nie nadaje w Meshtastic ani MeshCore.": "Connect your Meshtastic or MeshCore radio over Bluetooth (next to the Sensmos communicator). Its channels show up here like chats, and the bridge carries them to a Sensmos group and back. The radio transmits on its own network; Sensmos never transmits on Meshtastic or MeshCore.",
  "Podłącz radio": "Connect radio",
  "Podłączone": "Connected",
  "Most do tej grupy działa teraz na bramie Sensmos (%s), więc telefon nie przenosi wiadomości. Kanały i rozmowy w apce działają dalej.": "The bridge to this group is now running on a Sensmos gateway (%s), so the phone does not relay messages. Channels and chats in the app keep working.",
  "Pominięte przez limit godzinowy: %s": "Skipped by the hourly limit: %s",
  "Radio nie przyjęło wiadomości. Sprawdź połączenie Bluetooth.": "The radio did not accept the message. Check the Bluetooth connection.",
  "Użyj radia MeshCore z firmware „companion radio” (BLE). Przy pierwszym połączeniu telefon może zapytać o PIN radia. Apka MeshCore nie może być w tym czasie połączona z radiem.": "Use a MeshCore radio with the companion radio (BLE) firmware. On the first connection the phone may ask for the radio PIN. The MeshCore app must not be connected to the radio at the same time.",
  "W grupie Sensmos napisz „m tekst”, żeby poszło na kanał Meshtastic, albo „c tekst” do MeshCore. Z kanałów wiadomości przychodzą jako „M nazwa: tekst” i „C nazwa: tekst”. Most działa, gdy apka jest uruchomiona; do grupy najwyżej 20 wiadomości na godzinę.": "In the Sensmos group write “m text” to send it to the Meshtastic channel, or “c text” for MeshCore. Channel messages arrive as “M name: text” and “C name: text”. The bridge works while the app is running; up to 20 messages an hour into the group.",
  "Włącz Bluetooth w radiu Meshtastic. Przy pierwszym połączeniu telefon zapyta o PIN: jest na ekranie radia (bez ekranu zwykle 123456). Apka Meshtastic nie może być w tym czasie połączona z radiem.": "Turn on Bluetooth on the Meshtastic radio. On the first connection the phone asks for a PIN: it is on the radio screen (usually 123456 without a screen). The Meshtastic app must not be connected to the radio at the same time.",
  "Łącz też Meshtastic z MeshCore": "Also link Meshtastic with MeshCore",
  "Łączę…": "Connecting…",
  // Moduły i tryb instalatora (1.7.1)
  "Co chcesz robić w Sensmosie?": "What do you want to do with Sensmos?",
  "Moduły": "Modules",
  "Wybierz moduły. Schowane znikną z nawigacji, możesz je włączyć w każdej chwili w Ustawieniach.": "Pick your modules. Hidden ones disappear from the navigation; you can turn them back on any time in Settings.",
  "Node": "Node",
  "nody Sensmos, czujniki, LoRa, terminal i tunel": "Sensmos nodes, sensors, LoRa, terminal and tunnel",
  "wiadomości przez sieć Sensmos, mosty Meshtastic i MeshCore": "messages over the Sensmos network, Meshtastic and MeshCore bridges",
  "Sensmos Hub i integracja z Home Assistantem": "Sensmos Hub and the Home Assistant integration",
  "Tryb instalatora": "Installer mode",
  "nadzór Home Assistantów klientów (Sensmos Pro), za darmo do 10 obiektów": "monitor your clients' Home Assistant setups (Sensmos Pro), free up to 10 sites",
  "Instalator": "Installer",
  "Zapisz plik": "Save file",
  "Zapisano plik": "File saved",
  "Nie udało się zapisać pliku": "Could not save the file",
  "Brak połączenia z sensmos.com": "No connection to sensmos.com",
  "Node, Komunikator, Home Assistant, tryb instalatora": "Node, Communicator, Home Assistant, installer mode",
  "Pomiary sieci": "Network measurements",
  "telefon mierzy internet dla UpFromWhere, tylko na Wi-Fi i podczas ładowania": "your phone measures the internet for UpFromWhere, only on Wi-Fi while charging",
  "Telefon jako nod pomiarowy": "Phone as a measurement node",
  "pingi, trasy i prędkość internetu z domu, tylko Wi-Fi i ładowanie": "pings, routes and internet speed from home, Wi-Fi and charging only",
  "Czeka na Wi-Fi: pomiary idą tylko przez Wi-Fi.": "Waiting for Wi-Fi: measurements run on Wi-Fi only.",
  "Czeka na ładowanie: pomiary idą tylko, gdy telefon się ładuje.": "Waiting for charging: measurements run only while the phone is charging.",
  "Telefon został odłączony na serwerze. Włącz pomiary ponownie.": "This phone was disconnected on the server. Turn measurements on again.",
  "Najpierw załóż konto (portfel) w apce.": "Create an account (wallet) in the app first.",
  "Pomiary z telefonów są chwilowo wstrzymane na serwerze.": "Phone measurements are paused on the server for now.",
  "Masz już najwięcej telefonów pomiarowych na jedno konto.": "You already have the maximum number of measuring phones for one account.",
  "Ostatni przebieg nie przeszedł (%s). Spróbujemy ponownie.": "The last run failed (%s). We will try again.",
  "Włączone. Pierwszy pomiar za kilka minut, gdy telefon będzie na Wi-Fi i ładowaniu.": "On. The first measurement runs in a few minutes once the phone is on Wi-Fi and charging.",
  "Wyłączone. Telefon nic więcej nie mierzy.": "Off. The phone no longer measures anything.",
  "Wysłano wyników: %s": "Results sent: %s",
  "Telefon mierzy jakość internetu z Twojego domu dla mapy i rankingów UpFromWhere: pingi do routerów dostawców, trasy (traceroute), DNS i co kilka godzin krótki test prędkości.": "Your phone measures your home internet quality for the UpFromWhere map and rankings: pings to provider routers, routes (traceroute), DNS and a short speed test every few hours.",
  "Działa tylko, gdy telefon jest na Wi-Fi i się ładuje (np. w nocy). Nie używa danych komórkowych ani baterii.": "It runs only while the phone is on Wi-Fi and charging (for example at night). It does not use mobile data or battery.",
  "Prywatność: telefon mierzy wyłącznie publiczne adresy w internecie, nigdy Twojej sieci domowej. Adresy z Twojej sieci nie wychodzą z telefonu, a lokalizacja jest zaokrąglana do kratki ok. 5 km.": "Privacy: the phone only measures public internet addresses, never your home network. Addresses from your network never leave the phone, and location is rounded to a grid of about 5 km.",
  "Telefon otrzymuje mniejszy przydział GALU niż fizyczny nod Sensmos, bo jego lokalizacji nie da się potwierdzić tak samo.": "A phone receives a smaller GALU allocation than a physical Sensmos node, because its location cannot be confirmed the same way.",
  "Włącz pomiary": "Turn on measurements",
  "możesz wyłączyć w każdej chwili": "you can turn it off at any time",
  "Ostatni pomiar": "Last measurement",
  "Wyników w ostatnim przebiegu": "Results in the last run",
  "Wyników łącznie": "Results in total",
  "Przyjętych dziś przez serwer": "Accepted by the server today",
  "Przydział GALU dziś": "GALU allocation today",
  "Zmierz teraz": "Measure now",
  "Node, Komunikator, Home Assistant, tryb instalatora, pomiary sieci": "Node, Communicator, Home Assistant, installer mode, network measurements",
  "Na razie tylko na Androidzie.": "Android only for now.",
  "Pomiary są wstrzymane. Włącz je ponownie, żeby wznowić.": "Measurements are paused. Turn them on again to resume.",
  "Serwer nie przyjął podpisu. Sprawdź datę i godzinę w telefonie.": "The server did not accept the signature. Check the date and time on your phone.",
  "Ten telefon jest przypisany do innego konta.": "This phone is linked to another account.",
  "Za dużo prób z tej sieci. Spróbuj za godzinę.": "Too many attempts from this network. Try again in an hour.",
};

/// Nadpisania niemieckie. Brak wpisu → fallback EN → klucz (PL).
const Map<String, String> _deMap = {
  "Odbierz na sensmos.com/my": "Auf sensmos.com/my einlösen",
  "GALU NA POLYGONIE": "GALU AUF POLYGON",
  "Odbiór przydziału i przelewy GALU są w panelu sensmos.com/my, przez MetaMask. Żeby MetaMask miał ten sam adres, dodaj do niego klucz z „Zapisz kopię zapasową” poniżej.": "Einlösen der Zuteilung und GALU-Überweisungen findest du im Panel sensmos.com/my, über MetaMask. Damit MetaMask dieselbe Adresse hat, füge dort den Schlüssel aus „Backup speichern (privater Schlüssel)“ unten hinzu.",
  "Otwórz sensmos.com/my": "sensmos.com/my öffnen",
  "Zerwane połączenie — wracam tam, gdzie skończyło":
      "Verbindung abgerissen — es geht weiter, wo es aufhörte",
  // ── Store: wybór liczby kopii + odparowanie (1.5.74) ──
  "Ile kopii": "Wie viele Kopien",
  "%s · zalecane": "%s · empfohlen",
  "Host, który zamilknie, wypada z pakietu dopiero po trzech dobach i dopiero wtedy kopia odbudowuje się gdzie indziej. Przy dwóch kopiach plik wisi przez ten czas na jednym dysku, przy trzech — na dwóch.":
      "Ein Host, der verstummt, fällt erst nach drei Tagen aus dem Paket, und erst dann wird die Kopie anderswo neu aufgebaut. Bei zwei Kopien hängt die Datei diese Zeit an einer einzigen Platte, bei drei an zweien.",
  "Odbudowa: %s z %s kopii na miejscu":
      "Wiederaufbau: %s von %s Kopien vorhanden",
  "Zmieniam liczbę kopii…": "Zahl der Kopien wird geändert…",
  "Twoje pliki szyfruje telefon kluczem z portfela. Sprzedawcy trzymają szyfrogram u różnych właścicieli i nie mogą go odczytać.":
      "Dein Telefon verschlüsselt jede Datei mit einem Schlüssel aus deinem Wallet. Die Anbieter halten den Geheimtext bei verschiedenen Besitzern und können ihn nicht lesen.",
  "Dostęp znika natychmiast. Urządzenie nie wejdzie już na to konto, dopóki nie sparujesz go od nowa.":
      "Der Zugang ist sofort weg. Das Gerät kommt nicht mehr in dieses Konto, bis du es erneut koppelst.",
  "Ten folder jest pusty": "Dieser Ordner ist leer",
  "Wróć wyżej": "Eine Ebene h\u00f6her",
  "plików: %s": "%s Dateien",
  "Wczytuję nazwy: %s z %s": "Namen werden gelesen: %s von %s",
  "Nowy folder": "Neuer Ordner",
  "zdjęcia": "Fotos",
  "Folder mieszka w zaszyfrowanej nazwie pliku — serwer go nie widzi. Powstanie razem z pierwszym plikiem, który tu wyślesz.":
      "Ein Ordner lebt im verschlüsselten Dateinamen — der Server sieht ihn nie. Er entsteht mit der ersten Datei, die du hierher sendest.",
  "Przejdź": "Los",
  "Pokaż więcej (%s)": "%s weitere anzeigen",
  // ── Node-Alias/Tag (1.5.49) ──
  "Nazwa / tag noda": "Node-Name / Tag",
  "Twoja etykieta, żeby łatwiej rozpoznać node — np. Garaż albo Router.":
      "Dein eigenes Label, um den Node leichter zu erkennen — z. B. Garage oder Router.",
  // ── Wallet: Passwort / Senden / QR / Saldo-Umbau (1.5.48) ──
  "W SENSMOS": "IN SENSMOS",
  "Otrzymane GALU — do odbioru na portfel on-chain albo do wykorzystania na usługi (Store, LoRa).":
      "Erhaltenes GALU — auf die On-Chain-Wallet abholen oder für Dienste ausgeben (Store, LoRa).",
  "Odbiór wymaga POL na gaz — patrz portfel on-chain poniżej.":
      "Abholen braucht POL für Gas — siehe On-Chain-Wallet unten.",
  "Przenosi GALU z portfela on-chain do Sensmos — na opłacanie usług (Store, LoRa).":
      "Überträgt GALU von der On-Chain-Wallet nach Sensmos — zum Bezahlen von Diensten (Store, LoRa).",
  "Twoje własne środki na portfelu. Nie płacą za usługi — do tego służy Wpłata.":
      "Dein eigenes Guthaben on-chain. Es bezahlt keine Dienste — dafür ist Einzahlen da.",
  "Otrzymane": "Erhalten",
  "Wydane": "Ausgegeben",
  "PORTFEL ON-CHAIN (Polygon)": "ON-CHAIN-WALLET (Polygon)",
  "Wyślij": "Senden",
  "Wyślij %s": "%s senden",
  "Brak %s w portfelu": "Kein %s im Wallet",
  "Za mało POL — zostaw rezerwę na gas":
      "Nicht genug POL — lass eine Reserve für Gas",
  "Nieprawidłowy adres odbiorcy": "Ungültige Empfängeradresse",
  "Podaj kwotę": "Betrag eingeben",
  "Za mało POL na gas — dopłać POL, aby wysłać":
      "Nicht genug POL für Gas — POL aufladen, um zu senden",
  "Poprzednia transakcja jeszcze czeka w sieci — spróbuj za kilka minut.":
      "Deine vorherige Transaktion wartet noch im Netzwerk — versuche es in ein paar Minuten erneut.",
  "Za mało POL na opłatę sieci.":
      "Nicht genug POL für die Netzwerkgebühr.",
  "Opłaty w sieci Polygon właśnie skoczyły — spróbuj ponownie za chwilę.":
      "Die Gebühren im Polygon-Netzwerk sind gerade gestiegen — versuche es gleich noch einmal.",
  "Sieć nie potwierdziła transakcji w 90 s — sprawdź saldo za kilka minut.":
      "Das Netzwerk hat die Transaktion nicht innerhalb von 90 s bestätigt — prüfe dein Guthaben in ein paar Minuten.",
  "Wysyłanie…": "Senden…",
  "Wysłano %s %s": "%s %s gesendet",
  "Transakcja odrzucona przez kontrakt": "Transaktion zurückgewiesen",
  "Adres odbiorcy (0x…)": "Empfängeradresse (0x…)",
  "Skanuj QR": "QR scannen",
  "W kodzie QR nie ma poprawnego adresu":
      "Der QR-Code enthält keine gültige Adresse",
  "Gas zapłacisz w POL. Wysyłka jest nieodwracalna — sprawdź adres.":
      "Gas wird in POL bezahlt. Die Überweisung ist unumkehrbar — prüfe die Adresse.",
  "Zostawiam 0.1 POL na gas. Wysyłka jest nieodwracalna — sprawdź adres.":
      "0,1 POL werden für Gas zurückbehalten. Die Überweisung ist unumkehrbar — prüfe die Adresse.",
  "Potwierdź wysyłkę": "Überweisung bestätigen",
  "Wysyłasz %s %s": "Du sendest %s %s",
  "na adres:": "an Adresse:",
  "Tej operacji NIE można cofnąć.":
      "Dieser Vorgang kann NICHT rückgängig gemacht werden.",
  "Za mało POL — odbiór przydziału (claim) wymaga gazu. Wpłać POL na adres portfela (QR na górze).":
      "Nicht genug POL — das Einlösen der Zuteilung (Claim) benötigt Gas. Sende POL an deine Wallet-Adresse (QR oben).",
  "Zeskanuj adres (QR)": "Adresse scannen (QR)",
  "Skieruj aparat na kod QR z adresem portfela":
      "Richte die Kamera auf einen QR-Code mit einer Wallet-Adresse",
  "Hasło portfela": "Wallet-Passwort",
  "Zalecane": "Empfohlen",
  "Klucz zaszyfrowany hasłem. Zapomniane hasło zresetujesz przy nodzie (tryb serwisowy + PIN).":
      "Schlüssel mit Passwort verschlüsselt. Vergessenes Passwort setzt du am Node zurück (Servicemodus + PIN).",
  "Zaszyfruj klucz hasłem — chroni środki, gdyby ktoś wykradł dane aplikacji. Zapomniane hasło zresetujesz przy nodzie.":
      "Verschlüssle den Schlüssel mit einem Passwort — es schützt dein Guthaben, falls jemand die App-Daten stiehlt. Vergessenes Passwort setzt du am Node zurück.",
  "Włącz hasło": "Passwort aktivieren",
  "Wyłącz hasło": "Passwort deaktivieren",
  "Ustaw hasło portfela": "Wallet-Passwort festlegen",
  "Powtórz hasło": "Passwort wiederholen",
  "Zapamiętaj PIN swojego noda — to jedyna droga odzysku, jeśli zapomnisz hasła.":
      "Merke dir die PIN deines Nodes — sie ist der einzige Weg zur Wiederherstellung, wenn du das Passwort vergisst.",
  "Hasła nie są takie same": "Passwörter stimmen nicht überein",
  "Hasło włączone — portfel zaszyfrowany.":
      "Passwort aktiviert — Wallet verschlüsselt.",
  "Wyłączyć hasło?": "Passwort deaktivieren?",
  "Klucz wróci do ochrony samego telefonu. Podaj obecne hasło.":
      "Der Schlüssel wird nur noch durch das Telefon geschützt. Gib dein aktuelles Passwort ein.",
  "Hasło wyłączone.": "Passwort deaktiviert.",
  "Twoje pliki szyfruje klucz z portfela, więc bez odblokowania nie ma czym ich otworzyć ani sprawdzić miejsca w sieci.": "Deine Dateien verschlüsselt ein Schlüssel aus dem Wallet — ohne Entsperren gibt es nichts, womit man sie öffnen oder den Platz im Netz prüfen könnte.",
  "Odblokuj portfel": "Wallet entsperren",
  "Portfel jest chroniony hasłem. Podaj je, aby wykonywać operacje.":
      "Das Wallet ist passwortgeschützt. Gib es ein, um Vorgänge auszuführen.",
  "Zapomniałem": "Vergessen",
  "Odzyskaj portfel z noda (Ustawienia noda → tryb serwisowy Bluetooth) — to zresetuje hasło.":
      "Stelle dein Wallet über den Node wieder her (Node-Einstellungen → Bluetooth-Servicemodus) — das setzt das Passwort zurück.",
  "Portfel zablokowany": "Wallet gesperrt",
  "Podaj hasło, aby odblokować portfel.":
      "Gib dein Passwort ein, um das Wallet zu entsperren.",
  "Zapomniałem hasła": "Passwort vergessen",
  "Portfel zablokowany — odblokuj hasłem, aby wykonać operację.":
      "Wallet gesperrt — mit Passwort entsperren, um den Vorgang auszuführen.",
  "Błędne hasło": "Falsches Passwort",
  "Kopia zapasowa i odzysk": "Backup und Wiederherstellung",
  "zapisz klucz offline albo odzyskaj portfel":
      "Schlüssel offline speichern oder Wallet wiederherstellen",
  "Zapisz kopię zapasową": "Backup speichern (privater Schlüssel)",
  "to klucz prywatny portfela — zapisz go offline na wypadek utraty telefonu i noda":
      "das ist der private Schlüssel deines Wallets — bewahre ihn offline auf, falls du Telefon und Node verlierst",
  "Zapisz klucz prywatny portfela": "Privaten Schlüssel des Wallets sichern",
  "Kopia zapasowa to klucz prywatny Twojego portfela. Bez niej usunięcie aplikacji, reset albo utrata telefonu może oznaczać utratę GALU.":
      "Das Backup ist der private Schlüssel deines Wallets. Ohne ihn kann das Deinstallieren der App, ein Reset oder der Verlust des Telefons den Verlust deiner GALU bedeuten.",
  "Odzyskaj portfel z kopii": "Wallet aus Backup wiederherstellen",
  "wpisz zapisany klucz — tylko jeśli sam go stworzyłeś":
      "gespeicherten Schlüssel eingeben — nur wenn du ihn selbst erstellt hast",
  "Wpisz klucz z własnej kopii zapasowej, aby odzyskać portfel. Rób to tylko na swoim telefonie i tylko kluczem, który sam stworzyłeś.":
      "Gib den Schlüssel aus deinem eigenen Backup ein, um das Wallet wiederherzustellen. Tu das nur auf deinem eigenen Telefon und nur mit einem Schlüssel, den du selbst erstellt hast.",
  "Przepisz na kartkę i schowaj. To Twoja kopia zapasowa na wypadek utraty telefonu — nie służy do wklejania w innych aplikacjach.":
      "Schreibe ihn auf Papier und bewahre ihn sicher auf. Es ist dein Backup, falls du dein Telefon verlierst — nicht zum Einfügen in andere Apps.",
  "⚠️ To jest klucz do Twoich środków. NIKT — ani my, ani żadna strona, giełda czy „pomoc na forum\" — nie ma prawa Cię o niego prosić. Nie wysyłaj go, nie wklejaj online, nie rób zdjęcia. Zapisz go na papierze i trzymaj offline.":
      "⚠️ Das ist der Schlüssel zu deinem Guthaben. NIEMAND — weder wir noch eine Website, Börse oder ‚Forum-Hilfe' — darf danach fragen. Sende ihn nicht, füge ihn nicht online ein, fotografiere ihn nicht. Schreibe ihn auf Papier und bewahre ihn offline auf.",

  // ── Panel HA: typy kafelków + akcje ──
  "Typ kafelka": "Kacheltyp",
  "Wykres": "Diagramm",
  "Odczyt": "Messwert",
  "Przełącznik": "Schalter",
  "Światło": "Licht",
  "Przycisk": "Taste",
  "Uruchom": "Ausführen",
  "uruchomiono": "ausgeführt",
  "Nie udało się uruchomić": "Konnte nicht ausgeführt werden",
  "brak historii": "kein Verlauf",
  "Gotowe": "Fertig",
  "Usuń z listy": "Aus der Liste entfernen",
  "Usunąć z aplikacji?": "Aus der App entfernen?",
  "Node %s zniknie z tej listy. W sieci SENSMOS zostaje bez zmian — nie należy do Twojego portfela, więc nie możesz go stamtąd usunąć.":
      "Node %s verschwindet aus dieser Liste. Im SENSMOS-Netzwerk bleibt er unverändert — er gehört nicht zu deiner Wallet, du kannst ihn dort also nicht entfernen.",
  "Usuń z aplikacji": "Aus der App entfernen",
  "Usunięto z aplikacji: %s": "Aus der App entfernt: %s",
  "Zastąpić portfel w aplikacji?": "Wallet in der App ersetzen?",
  "W aplikacji jest już inny portfel. Odzysk go NADPISZE.":
      "Die App enthält bereits eine andere Wallet. Die Wiederherstellung ÜBERSCHREIBT sie.",
  "Obecny w aplikacji:": "Aktuell in der App:",
  "Kopia na nodzie:": "Kopie auf dem Node:",
  "Jeśli obecny portfel nie został nigdzie wyeksportowany, stracisz do niego dostęp razem ze środkami. Klucza nie da się odtworzyć.":
      "Wenn die aktuelle Wallet nirgends exportiert wurde, verlierst du den Zugang zu ihr und zu ihrem Guthaben. Der Schlüssel lässt sich nicht wiederherstellen.",
  "Nadpisz": "Überschreiben",
  "Sprawdzam kopię na nodzie…": "Prüfe die Kopie auf dem Node…",
  "Na nodzie jest kopia TEGO SAMEGO portfela — nic nie zmieniam.":
      "Auf dem Node liegt eine Kopie DERSELBEN Wallet — nichts geändert.",
  "Pełne ID": "Vollständige ID",
  "Adres IP": "IP-Adresse",
  "Skopiowano %s": "Kopiert %s",
  "Pod tym adresem jest inny node (%s) — ta płytka została przeflashowana i ma nową tożsamość.":
      "Unter dieser Adresse ist ein anderer Node (%s) — diese Platine wurde neu geflasht und hat eine neue Identität.",
  "Ten node nie ma zapisanego adresu IP — apka zna go tylko z chmury. Połącz telefon z siecią noda i wyszukaj go lokalnie.":
      "Dieser Node hat keine gespeicherte IP-Adresse — die App kennt ihn nur aus der Cloud. Verbinde das Telefon mit dem Netzwerk des Nodes und suche ihn lokal.",
  "Wyszukaj noda w tej sieci": "Node in diesem Netzwerk suchen",
  "Szukam w sieci...": "Suche im Netzwerk...",
  "Nie znaleziono noda w tej sieci. Upewnij się, że telefon jest w tej samej sieci WiFi co node.":
      "Node in diesem Netzwerk nicht gefunden. Stelle sicher, dass das Telefon im selben WLAN ist wie der Node.",
  "Node znaleziony: %s": "Node gefunden: %s",
  "Rozmyj dokładną pozycję": "Genaue Position unscharf machen",
  "Na mapie pokazujemy punkt przesunięty o 200-800 m. Wyłącz tylko, jeśli chcesz publikować dokładny adres.":
      "Auf der Karte zeigen wir einen um 200-800 m verschobenen Punkt. Schalte das nur aus, wenn du die genaue Adresse veröffentlichen willst.",
  "Node w ogóle nie pojawi się na mapie. Otrzymuje mniejszy przydział, bo nie współtworzy publicznego pokrycia sieci.":
      "Der Node erscheint gar nicht auf der Karte. Er erhält eine geringere Zuteilung, weil er nicht zur öffentlichen Netzabdeckung beiträgt.",
  "Tryb prywatny — node nie jest pokazywany na mapie i otrzymuje obniżony przydział, bo nie współtworzy publicznego pokrycia sieci.":
      "Privater Modus — der Node wird nicht auf der Karte gezeigt und erhält eine reduzierte Zuteilung, da er nicht zur öffentlichen Netzabdeckung beiträgt.",
  "Brak potwierdzonej lokalizacji GPS — ten node prawie nie otrzymuje przydziału. Podejdź do niego z telefonem i ustaw lokalizację.":
      "Kein bestätigter GPS-Standort — dieser Node erhält fast keine Zuteilung. Geh mit dem Telefon zu ihm und setze den Standort.",
  "Sprawdzam połączenie...": "Verbindung wird geprüft...",
  "Nie można zarejestrować noda — aplikacja nie ma połączenia z internetem. Telefon musi być online przez cały czas rejestracji. Połącz się z siecią i spróbuj ponownie.":
      "Node kann nicht registriert werden — die App hat keine Internetverbindung. Das Telefon muss während der gesamten Registrierung online sein. Verbinde dich mit einem Netzwerk und versuche es erneut.",
  "Utracono połączenie z internetem — nie udało się zarejestrować noda. Telefon musi być online przez cały czas rejestracji.":
      "Internetverbindung verloren — der Node konnte nicht registriert werden. Das Telefon muss während der gesamten Registrierung online sein.",
  "Serwer odrzucił rejestrację noda.":
      "Der Server hat die Node-Registrierung abgelehnt.",
  "Node dodany, ale weryfikacja się nie powiodła — bez niej node nie otrzymuje przydziału. Powtórz ceremonię w ustawieniach noda (Zaufanie).":
      "Node hinzugefügt, aber die Verifizierung schlug fehl — ohne sie gibt es keine Zuteilung. Wiederhole die Zeremonie in den Node-Einstellungen (Vertrauen).",
  "Przydział nalicza się po ok. 4 godzinach online w danej dobie — zero na starcie jest normalne.":
      "Zuteilungen beginnen nach etwa 4 Stunden online pro Tag — null am Anfang ist normal.",
  // ── RemoteTerminal / Panel (auto) ──
  "Łączę z relayem…": "Verbinde mit Relay…",
  "Brak portfela w apce": "Keine Wallet in der App",
  "Node jest offline — nie połączysz się z nim, dopóki nie wróci do sieci.":
      "Node ist offline — keine Verbindung möglich, bis er wieder online ist.",
  "Remote access WŁĄCZONY — ten node będzie rzadziej wybierany do monitorów":
      "Fernzugriff AN — dieser Node wird seltener für Monitore ausgewählt",
  "Otwieram tunel → %s:%s…": "Öffne Tunnel → %s:%s…",
  "Sesja zakończona": "Sitzung beendet",
  "Rozłączono": "Getrennt",
  "Terminal": "Terminal",
  "Rozłącz": "Trennen",
  "Remote access na nodzie": "Fernzugriff auf dem Node",
  "Pozwala łączyć się z urządzeniami w sieci noda. Włączony node jest rzadziej wybierany do monitorów.":
      "Ermöglicht Verbindungen zu Geräten im Netzwerk des Nodes. Ein aktivierter Node wird seltener für Monitore ausgewählt.",
  "Host w sieci noda": "Host im Netzwerk des Nodes",
  "Port": "Port",
  "Użytkownik SSH": "SSH-Benutzer",
  "Hasło SSH": "SSH-Passwort",
  "SSH jest szyfrowany end-to-end — node i nasze serwery przekazują tylko zaszyfrowane bajty.":
      "SSH ist Ende-zu-Ende-verschlüsselt — der Node und unsere Server leiten nur verschlüsselte Bytes weiter.",
  "Połącz": "Verbinden",
  "Najpierw włącz remote access powyżej.":
      "Aktiviere zuerst oben den Fernzugriff.",
  "Podaj PIN noda": "Node-PIN eingeben",
  "Integracje": "Integrationen",
  "Dodaj integrację": "Integration hinzufügen",
  "Odpiąć integrację?": "Integration entfernen?",
  "Odepnij": "Entfernen",
  "Wymaga FW > 0.70": "Benötigt FW > 0.70",
  "Wszystko już podpięte": "Alles bereits hinzugefügt",
  "Usuń node z sieci": "Node aus Netzwerk entfernen",
  "Integracje wymagają noda online (połączonego z chmurą).":
      "Integrationen erfordern ein Online-Node (mit der Cloud verbunden).",
  "Panel HA": "HA-Panel",
  "Ustawienia HA": "HA-Einstellungen",
  "Home Assistant": "Home Assistant",
  "Host HA (IP w sieci noda)": "HA-Host (IP im Node-Netz)",
  "Long-lived token": "Long-Lived-Token",
  "Podaj host i token": "Host und Token angeben",
  "Podłącz HA w sieci noda przez tunel. Użyj wewnętrznego adresu HTTP (np. 192.168.1.10:8123) — tunel i tak szyfruje.":
      "Verbinde HA im Node-Netz über den Tunnel. Nutze die interne HTTP-Adresse (z. B. 192.168.1.10:8123) — der Tunnel verschlüsselt ohnehin.",
  "Token wygenerujesz w HA: Profil → Long-Lived Access Tokens.":
      "Token in HA erstellen: Profil → Long-Lived Access Tokens.",
  "Usuń integrację": "Integration entfernen",
  "Pokaż": "Anzeigen",
  "Ukryj": "Verbergen",
  "Łączę z HA…": "Verbinde mit HA…",
  "Node jest offline — wróci, gdy odzyska sieć.":
      "Node ist offline — kommt zurück, sobald es wieder Netz hat.",
  "HA nie odpowiada — sprawdź adres i token":
      "HA antwortet nicht — Adresse und Token prüfen",
  "Pusty dashboard": "Leeres Dashboard",
  "Dodaj kafelek": "Kachel hinzufügen",
  "Nie udało się pobrać encji": "Entitäten konnten nicht geladen werden",
  "Szukaj encji…": "Entitäten suchen…",
  "Nazwa kafelka": "Kachelname",
  "Odśwież encje z HA": "Entitäten von HA aktualisieren",
  "Zły PIN — remote access nie włączony":
      "Falsche PIN — Fernzugriff nicht aktiviert",
  "Remote access wyłączony": "Fernzugriff aus",
  "Połączenie zerwane — dotknij „Spróbuj ponownie\".":
      "Verbindung getrennt — tippe auf „Erneut versuchen“.",
  "Spróbuj ponownie": "Erneut versuchen",
  "W tej sieci": "In diesem Netzwerk",
  "Zdalny terminal": "Fernterminal",
  "Dostępne zawsze": "Immer verfügbar",
  "Terminal wymaga noda online (połączonego z chmurą).":
      "Das Terminal erfordert einen Online-Node (mit der Cloud verbunden).",
  "Sieć lokalna (tylko w sieci noda)":
      "Lokales Netzwerk (nur im Netzwerk des Nodes)",
  "Ustaw lokalizację (BLE + GPS)": "Standort festlegen (BLE + GPS)",
  "Połącz telefon z siecią WiFi noda, żeby zobaczyć encje i zmienić ustawienia.":
      "Verbinde dein Telefon mit dem WLAN des Nodes, um Entitäten zu sehen und Einstellungen zu ändern.",
  "Ten node nie jest dodany lokalnie — połącz się z jego siecią i dodaj go, by konfigurować.":
      "Dieser Node ist nicht lokal hinzugefügt — verbinde dich mit seinem Netzwerk und füge ihn hinzu, um ihn zu konfigurieren.",
  "Online": "Online",
  "Z lokalizacją": "Mit Standort",
  "online": "online",
  // ── Self-update ──────────────────────────────────────────────
  "Sprawdź aktualizację": "Nach Updates suchen",
  "nowa wersja i lista zmian": "neue Version und Änderungsliste",
  "Masz najnowszą wersję (%s)": "Du hast die neueste Version (%s)",
  "Dostępna aktualizacja %s": "Update %s verfügbar",
  "Dostępna wersja beta %s": "Beta-Version %s verfügbar",
  "Później": "Später",
  "Pobierz": "Herunterladen",
  "Nie udało się sprawdzić aktualizacji": "Update-Prüfung fehlgeschlagen",
  // ── Wspólne ──────────────────────────────────────────────────
  "Anuluj": "Abbrechen",
  "Zapisz": "Speichern",
  "Usuń": "Löschen",
  "Zamknij": "Schließen",
  "Kopiuj": "Kopieren",
  "Edytuj": "Bearbeiten",
  "Dalej": "Weiter",
  "Błąd": "Fehler",
  "błąd": "Fehler",
  "Błąd: %s": "Fehler: %s",
  "Błąd %s": "Fehler %s",
  "Błąd ładowania: %s": "Ladefehler: %s",
  "Błędny PIN": "Falsche PIN",
  "PIN noda": "Node-PIN",
  "Skanowanie...": "Suche läuft...",
  "Łączę...": "Verbinde...",
  "JAK TO DZIAŁA": "SO FUNKTIONIERT ES",
  "Ustawienia": "Einstellungen",
  "Język": "Sprache",
  "wymuś język aplikacji": "App-Sprache erzwingen",
  "Systemowy": "System",
  "Logi": "Protokolle",
  "błędy i zdarzenia aplikacji": "App-Fehler und -Ereignisse",
  "Skopiowano logi": "Protokolle kopiert",
  "Brak logów": "Keine Protokolle",
  "Nie odpowiada (offline?)": "Antwortet nicht (offline?)",
  "Poza siecią": "Außerhalb des Netzwerks",
  "Błędna odpowiedź noda": "Ungültige Node-Antwort",
  "Niedostępny": "Nicht verfügbar",
  "Nody": "Nodes",
  "Encje": "Entitäten",
  "Skrypty": "Skripte",
  "Akcje": "Aktionen",
  "Odebrane": "Posteingang",
  "Wymagane": "Erforderlich",
  "Wyczyść": "Leeren",

  // ── Portfel ──────────────────────────────────────────────────
  "Portfel": "Wallet",
  "Wpłać GALU na nody": "GALU auf Nodes einzahlen",
  "Za mało GALU w portfelu": "Nicht genug GALU im Wallet",
  "Zatwierdzanie GALU (approve)…": "GALU wird freigegeben (approve)…",
  "Approve nie powiodło się": "Approve fehlgeschlagen",
  "Wpłacanie…": "Einzahlung läuft…",
  "Wpłacono %s GALU": "%s GALU eingezahlt",
  "Wpłata odrzucona przez kontrakt": "Einzahlung zurückgesetzt (revert)",
  "Brak przydziału": "Keine Zuteilung",
  "Przydział z epoki %s już odebrany":
      "Zuteilung für Epoche %s bereits eingelöst",
  "Odbieranie przydziału…": "Zuteilung wird eingelöst…",
  "Odebrano przydział (epoka %s)": "Zuteilung eingelöst (Epoche %s)",
  "Odbiór odrzucony przez kontrakt": "Claim zurückgesetzt (revert)",
  "Brak nodów — eksport wymaga PIN-u noda":
      "Keine Nodes — Export erfordert eine Node-PIN",
  "Brak połączenia z żadnym nodem": "Keine Verbindung zu einem Node",
  "ADRES PORTFELA": "WALLET-ADRESSE",
  "Adres skopiowany": "Adresse kopiert",
  "SALDO W SIECI (GALU)": "NETZWERK-GUTHABEN (GALU)",
  "Do wydania na nody": "Verfügbar für Nodes",
  "Do odebrania (claim)": "Abholbar (Claim)",
  "Wypłata w toku": "Claim läuft",
  "Wpłata w toku": "Einzahlung läuft",
  "Otrzymane (przydziały)": "Erhalten (Zuteilungen)",
  "Wpłacone (Twój kapitał)": "Eingezahlt (dein Kapital)",
  "Zdeponowane": "Eingezahlt",
  "Odebrano": "Abgeholt",
  "Odbierz (Claim)": "Abholen (Claim)",
  "Wpłać (Deposit)": "Einzahlen (Deposit)",
  "SALDO ON-CHAIN (Polygon)": "ON-CHAIN-GUTHABEN (Polygon)",
  "GALU w portfelu": "GALU im Wallet",
  "POL (gas)": "POL (Gas)",
  "Za mało POL — transakcje (claim/deposit) wymagają gazu. Wpłać POL na adres portfela (QR powyżej).":
      "Zu wenig POL — Transaktionen (Claim/Deposit) brauchen Gas. Sende POL an deine Wallet-Adresse (QR oben).",
  "Za mało POL — odbiór przydziału (claim) wymaga gazu. Wpłać POL na adres portfela (QR powyżej).":
      "Zu wenig POL — das Einlösen der Zuteilung braucht Gas. Sende POL an deine Wallet-Adresse (QR oben).",
  "Eksportuj klucz (MetaMask)": "Schlüssel exportieren (MetaMask)",
  "wymaga PIN-u dowolnego Twojego noda":
      "erfordert die PIN eines beliebigen deiner Nodes",
  "Dostępne: %s (MAX)": "Verfügbar: %s (MAX)",
  "Odblokuj": "Entsperren",
  "Klucz prywatny": "Privater Schlüssel",
  "⚠️ Nigdy nikomu nie pokazuj tego klucza. Kto go ma, kontroluje portfel i wszystkie GALU.":
      "⚠️ Zeige diesen Schlüssel niemandem. Wer ihn hat, kontrolliert das Wallet und alle GALU.",
  "MetaMask → Importuj konto → Private Key → wklej.":
      "MetaMask → Konto importieren → Private Key → einfügen.",
  "Klucz skopiowany": "Schlüssel kopiert",
  "Odbiór POL / GALU": "POL / GALU empfangen",
  "Wyślij POL na ten adres (gas na transakcje)":
      "Sende POL an diese Adresse (Gas für Transaktionen)",
  "Kopiuj adres": "Adresse kopieren",

  // ── Skrypty ──────────────────────────────────────────────────
  "Usuń skrypt": "Skript löschen",
  "Skrypty wykonywane lokalnie na nodzie — uruchamiane przez akcje wiadomości.":
      "Skripte laufen lokal auf dem Node — ausgelöst durch Nachrichten-Aktionen.",
  "Skrypty wykonywane lokalnie na nodzie — przez akcje wiadomości, cyklicznie (interwał) albo przyciskiem Uruchom.":
      "Skripte laufen lokal auf dem Node — über Nachrichten-Aktionen, zyklisch (Intervall) oder mit dem Ausführen-Button.",
  "Pętla zatrzymana.": "Schleife gestoppt.",
  "Pętla uruchomiona.": "Schleife gestartet.",
  "Skrypt wykonany.": "Skript ausgeführt.",
  "co %s": "alle %s",
  "wstrzymany": "pausiert",
  "Stop": "Stopp",
  "Start": "Start",
  "Interwał (sekundy)": "Intervall (Sekunden)",
  "Puste lub 0 = skrypt odpalany tylko wyzwalaczem albo przyciskiem Uruchom. Wartość (min 60) = chodzi w pętli co N sekund — start i stop przyciskiem na liście. Pętlę może mieć jeden skrypt.":
      "Leer oder 0 = das Skript läuft nur über einen Auslöser oder den Ausführen-Button. Ein Wert (min 60) = es läuft in einer Schleife alle N Sekunden — Start und Stopp mit dem Button in der Liste. Nur ein Skript kann eine Schleife haben.",
  "Brak skryptów. Dodaj przyciskiem +": "Keine Skripte. Mit + hinzufügen",
  "Kroki: %s": "Schritte: %s",
  "Edytuj skrypt": "Skript bearbeiten",
  "Nowy skrypt": "Neues Skript",
  "Dodaj krok (%s/%s)": "Schritt hinzufügen (%s/%s)",
  "KROK %s": "SCHRITT %s",
  "WARUNEK (opcjonalnie)": "BEDINGUNG (optional)",
  "BODY TEMPLATE (opcjonalnie)": "BODY-TEMPLATE (optional)",
  "TYTUŁ": "TITEL",
  "TREŚĆ": "INHALT",
  "Wartość: {{pub.grid_v}}": "Wert: {{pub.grid_v}}",
  "DEVICE ID ODBIORCY": "EMPFÄNGER DEVICE-ID",
  "PAYLOAD (opc.)": "PAYLOAD (opt.)",
  "WYRAŻENIE": "AUSDRUCK",
  "ZAPISZ DO": "SPEICHERN NACH",
  "ZAPISZ DO (opc.)": "SPEICHERN NACH (opt.)",
  "JSON PATH (opc.)": "JSON-PFAD (opt.)",
  "ENCJA": "ENTITÄT",
  "FUNKCJA": "FUNKTION",
  "PRÓBKI": "PROBEN",

  // ── Akcje wiadomości / wiadomości ────────────────────────────
  "Usuń akcję": "Aktion löschen",
  "Brak akcji. Dodaj przyciskiem +": "Keine Aktionen. Mit + hinzufügen",
  "Automatyczne akcje wykonywane, gdy node odbierze wiadomość o podanym ID (albo \"*\" dla wszystkich).":
      "Automatische Aktionen, wenn der Node eine Nachricht mit der angegebenen ID empfängt (oder \"*\" für alle).",
  "ID wiadomości triggera — \"alarm\", \"update\", \"*\" = wszystkie":
      "Trigger-Nachrichten-ID — \"alarm\", \"update\", \"*\" = alle",
  "powiadomienie na telefon (tytuł/treść; {{from}}, {{payload}})":
      "Benachrichtigung aufs Handy (Titel/Inhalt; {{from}}, {{payload}})",
  "URL do wywołania HTTP POST z payloadem wiadomości":
      "URL für HTTP POST mit dem Nachrichten-Payload",
  "Zapisz encje z payloadu jako {prefix}.entity_id na nodzie":
      "Payload-Entitäten als {prefix}.entity_id auf dem Node speichern",
  "ID skryptu do uruchomienia przy odebraniu wiadomości":
      "Skript-ID, die beim Empfang der Nachricht ausgeführt wird",
  "Edytuj akcję": "Aktion bearbeiten",
  "Nowa akcja": "Neue Aktion",
  "alarm, update, * (wszystkie)": "alarm, update, * (alle)",
  "POWIADOMIENIE": "BENACHRICHTIGUNG",
  "Tytuł — np. Od {from}": "Titel — z. B. Von {from}",
  "Treść — np. {message}": "Inhalt — z. B. {message}",
  "msg  →  zapisze jako msg.*": "msg  →  gespeichert als msg.*",
  "ID skryptu do uruchomienia": "Auszuführende Skript-ID",
  "Brak wiadomości w skrzynce.": "Keine Nachrichten im Posteingang.",
  "· %s nieprzeczytanych": "· %s ungelesen",
  "od: %s": "von: %s",
  "(brak payloadu)": "(kein Payload)",

  // ── Setup / Onboarding ───────────────────────────────────────
  "Włącz Bluetooth": "Bluetooth einschalten",
  "Lokalizacja (GPS) jest wyłączona — na Androidzie 11 i starszych jest wymagana do skanowania Bluetooth.":
      "Standort (GPS) ist aus — auf Android 11 und älter ist er für das Bluetooth-Scannen erforderlich.",
  "Wpisz nazwę sieci WiFi": "WLAN-Namen eingeben",
  "Łączenie przez BLE...": "Verbindung über BLE...",
  "Łączenie z nodem...": "Verbindung zum Node...",
  "Autoryzacja BLE...": "BLE-Autorisierung...",
  "Brak nonce — aktualizuj firmware": "Keine Nonce — Firmware aktualisieren",
  "Zły PIN — sprawdź kod ustawiony na urządzeniu":
      "Falsche PIN — prüfe den auf dem Gerät gesetzten Code",
  "Nie udało się połączyć z nodem przez Bluetooth. Upewnij się, że node jest w trybie konfiguracji (przytrzymaj przycisk ~3 s), podejdź bliżej i przełącz Bluetooth. Jeśli resetowałeś node — wróć do skanowania, bo ma teraz nową nazwę.":
      "Bluetooth-Verbindung zum Node fehlgeschlagen. Stelle sicher, dass der Node im Einrichtungsmodus ist (Taste ~3 s halten), geh näher heran und schalte Bluetooth aus/ein. Falls du den Node zurückgesetzt hast, geh zurück zum Scannen — er hat jetzt einen neuen Namen.",
  "Wpisz PIN urządzenia": "Geräte-PIN eingeben",
  "Autoryzacja nieudana": "Autorisierung fehlgeschlagen",
  "Sprawdzam portfel...": "Wallet wird geprüft...",
  "Odzyskiwanie portfela z noda...":
      "Wallet wird vom Node wiederhergestellt...",
  "Brak kopii na nodzie": "Keine Sicherung auf dem Node",
  "Tworzę nowy portfel...": "Neues Wallet wird erstellt...",
  "Podpisywanie challenge...": "Challenge wird signiert...",
  "Łączę z WiFi przez node...": "WLAN-Verbindung über den Node...",
  "Łączę z nodem przez sieć...": "Verbindung zum Node über das Netzwerk...",
  "Podłącz urządzenie": "Gerät verbinden",
  "Szukam...": "Suche...",
  "Znalezione urządzenia": "Gefundene Geräte",
  "Brak urządzeń.\nUpewnij się, że node jest w trybie konfiguracji.":
      "Keine Geräte.\nStelle sicher, dass der Node im Konfigurationsmodus ist.",
  "Podaj dane WiFi": "WLAN-Zugangsdaten eingeben",
  "Nazwa sieci WiFi (SSID)": "WLAN-Name (SSID)",
  "Hasło WiFi": "WLAN-Passwort",
  "PIN noda (zapisany w urządzeniu)": "Node-PIN (im Gerät gespeichert)",
  "Konfiguruj": "Konfigurieren",
  "← Wróć do skanowania": "← Zurück zur Suche",
  // ── Odtwarzanie ID noda (po reflashu) ──
  "Odtwórz ID noda": "Node-ID wiederherstellen",
  "Ta płytka przejmie ID i historię wybranego noda offline (np. po reflashu).":
      "Dieses Board übernimmt ID und Verlauf des gewählten Offline-Nodes (z. B. nach einem Reflash).",
  "Odtwarzam poprzednie ID noda...":
      "Vorherige Node-ID wird wiederhergestellt...",
  "Ta płytka ma za stary firmware, żeby odtworzyć ID. Zaflashuj najnowszy firmware na sensmos.com/flash i spróbuj ponownie.":
      "Die Firmware dieses Boards ist zu alt, um eine ID wiederherzustellen. Flashe die neueste Firmware auf sensmos.com/flash und versuche es erneut.",
  "Ta płytka nie umie odtworzyć ID (firmware: %s). Zaflashuj najnowszy firmware na sensmos.com/flash i spróbuj ponownie.":
      "Dieses Board kann keine ID wiederherstellen (Firmware: %s). Flashe die neueste Firmware auf sensmos.com/flash und versuche es erneut.",
  "Usunięto nieaktywny wpis %s (node po reflashu)":
      "Inaktiven Eintrag %s entfernt (Node nach Reflash)",
  "Nie udało się zarejestrować noda": "Node-Registrierung fehlgeschlagen",
  "Urządzenie się resetuje — zaczekaj i spróbuj ponownie.":
      "Das Gerät startet neu — warte und versuche es erneut.",
  "Może potrwać do 30 sekund": "Kann bis zu 30 Sekunden dauern",
  "Gotowe!": "Fertig!",
  "Przejdź do panelu (%s)": "Zum Dashboard (%s)",
  "Przejdź do panelu": "Zum Dashboard",
  "Twoje urządzenia. Twoje dane. Twoja sieć.":
      "Deine Geräte. Deine Daten. Dein Netzwerk.",
  "Podłącz czujnik i monitoruj okolicę":
      "Sensor anschließen und die Umgebung überwachen",
  "Wymieniaj dane z sąsiadami": "Daten mit Nachbarn austauschen",
  "Alerty na telefon": "Alarme aufs Handy",
  "Połącz node": "Node verbinden",
  "Portfel powstaje przy pierwszym nodzie albo jest odzyskiwany z noda przez Bluetooth.":
      "Das Wallet wird mit dem ersten Node erstellt oder per Bluetooth vom Node wiederhergestellt.",

  // ── Ustawienia noda ──────────────────────────────────────────
  "Ustawienia noda": "Node-Einstellungen",
  "odebrane wiadomości na nodzie": "auf dem Node empfangene Nachrichten",
  "akcje na odebrane wiadomości (webhook, encje)":
      "Aktionen auf empfangene Nachrichten (Webhook, Entitäten)",
  "automatyzacje noda": "Node-Automatisierungen",
  "Lokalizacja": "Standort",
  "współrzędne noda": "Node-Koordinaten",
  "Lokalizacja noda": "Node-Standort",
  "Integracja (webhook)": "Integration (Webhook)",
  "URL wywoływany przy zdarzeniach noda":
      "URL, die bei Node-Ereignissen aufgerufen wird",
  "Zaufanie (trust)": "Vertrauen (Trust)",
  "ceremonia potwierdzająca fizyczne urządzenie":
      "Zeremonie zur Bestätigung des physischen Geräts",
  "Zmień PIN": "PIN ändern",
  "PIN dostępu do noda": "Zugriffs-PIN des Nodes",
  "Tryb serwisowy (Bluetooth)": "Servicemodus (Bluetooth)",
  "zmiana WiFi / odzyskiwanie portfela":
      "WLAN ändern / Wallet wiederherstellen",
  "Usuń node z listy": "Node von der Liste entfernen",
  "Usuwa node tylko z tej apki": "Entfernt den Node nur aus dieser App",
  "Usuń node z sieci (permanentnie)":
      "Node aus dem Netzwerk löschen (dauerhaft)",
  "Kasuje node i wszystkie jego dane z SENSMOS. Możesz go później dodać ponownie (onboarding przez Bluetooth). Otrzymane GALU zostają w Twoim portfelu.":
      "Löscht den Node und alle seine Daten aus SENSMOS. Du kannst ihn später wieder hinzufügen (Bluetooth-Onboarding). Erhaltene GALU bleiben in deinem Wallet.",
  "Usunąć node z sieci?": "Node aus dem Netzwerk löschen?",
  "Node %s i WSZYSTKIE jego dane zostaną trwale usunięte z SENSMOS. Możesz go później dodać ponownie (onboarding przez Bluetooth). Otrzymane GALU pozostają w Twoim portfelu.":
      "Node %s und ALLE seine Daten werden dauerhaft aus SENSMOS gelöscht. Du kannst ihn später wieder hinzufügen (Bluetooth-Onboarding). Erhaltene GALU bleiben in deinem Wallet.",
  "Usuń permanentnie": "Dauerhaft löschen",
  "Node usunięty z sieci": "Node aus dem Netzwerk gelöscht",
  "Błąd usuwania: %s": "Löschfehler: %s",
  "Brak portfela": "Kein Wallet",
  "Importujesz INNY portfel (%s) niż obecny (%s).\n\nTwoje nody pozostaną przypisane do obecnego portfela, dopóki nie dodasz ich ponownie przez Bluetooth (to zmieni właściciela i wymaga ponownej weryfikacji — bez resetu urządzenia). Otrzymane GALU zostają przy portfelu, który je otrzymał.":
      "Du importierst ein ANDERES Wallet (%s) als das aktuelle (%s).\n\nDeine Nodes bleiben dem aktuellen Wallet zugeordnet, bis du sie erneut über Bluetooth hinzufügst (das ändert den Besitzer und erfordert eine erneute Verifizierung — ohne Geräte-Reset). Erhaltene GALU bleiben bei dem Wallet, das sie erhalten hat.",

  "Moje nody w sieci": "Meine Nodes im Netzwerk",
  "Wszystkie nody zarejestrowane na Twój portfel (wg SENSMOS)":
      "Alle auf dein Wallet registrierten Nodes (laut SENSMOS)",
  "brak w tej apce": "nicht in dieser App",
  "nieaktywny": "inaktiv",
  "ID skopiowane: %s": "ID kopiert: %s",
  "Kopiuj ID noda": "Node-ID kopieren",
  "Kopiuj ID": "ID kopieren",
  "Importuj klucz prywatny": "Privaten Schlüssel importieren",
  "Importuj portfel": "Wallet importieren",
  "Monitoruj sieć i internet": "Netzwerk und Internet überwachen",
  "Korzystałeś już z SENSMOS?": "Hast du SENSMOS schon genutzt?",
  "Wyszukaj moje nody w sieci WiFi": "Meine Nodes im WLAN suchen",
  "Wyszukaj moje nody": "Meine Nodes suchen",
  "Node dodany": "Node hinzugefügt",
  "Zły PIN": "Falsche PIN",
  "Szukam noda...": "Node wird gesucht...",
  "Sprawdzam PIN...": "PIN wird geprüft...",
  "Wpisz IP noda — PIN podasz, gdy urządzenie się odnajdzie.":
      "Gib die Node-IP ein — die PIN folgt, sobald das Gerät gefunden ist.",
  "brak portfela": "kein Wallet",
  "Aplikacja nie ma przypisanego portfela":
      "Der App ist kein Wallet zugeordnet",
  "Zaimportuj go z klucza (zakładka Portfel) albo z noda (rozwiń swój node poniżej → Importuj portfel z noda).":
      "Importiere es aus einem Schlüssel (Tab Wallet) oder von einem Node (Node unten aufklappen -> Wallet vom Node importieren).",
  "import z klucza": "Import aus Schlüssel",
  "Klucz portfela (zaawansowane)": "Wallet-Schlüssel (fortgeschritten)",
  "Usunąć z tej apki?": "Aus dieser App entfernen?",
  "Node zniknie tylko z tego telefonu — zostaje w sieci i dalej otrzymuje przydział GALU. Żeby usunąć go z sieci, użyj „Usuń z sieci”.":
      "Der Node verschwindet nur von diesem Handy — er bleibt im Netzwerk und erhält weiter GALU-Zuteilungen. Zum Entfernen aus dem Netzwerk nutze Aus dem Netzwerk löschen.",
  "Usuń z apki": "Aus der App entfernen",
  "import / eksport klucza prywatnego":
      "Import / Export des privaten Schlüssels",
  "Brak portfela w apce. Odzyskaj kopię zapisaną na tym nodzie.":
      "Kein Wallet in der App. Stelle die auf diesem Node gespeicherte Kopie wieder her.",
  "Importuj portfel z noda": "Wallet vom Node importieren",
  "Dodaj node": "Node hinzufügen",
  "tworzy nowy portfel": "erstellt ein neues Wallet",
  "masz już portfel (np. w MetaMask)? odzyskaj dostęp do swoich nodów":
      "hast du schon ein Wallet (z. B. MetaMask)? Stelle den Zugriff auf deine Nodes wieder her",
  "wklej klucz z MetaMask (0x… lub 64 hex)":
      "Schlüssel aus MetaMask einfügen (0x… oder 64 Hex)",
  "Wklej klucz prywatny (np. z MetaMask). Rób to tylko na swoim telefonie.":
      "Füge einen privaten Schlüssel ein (z. B. aus MetaMask). Nur auf deinem eigenen Handy tun.",
  "Importuj": "Importieren",
  "Nieprawidłowy klucz prywatny": "Ungültiger privater Schlüssel",
  "Inny portfel": "Anderes Wallet",
  "Zaimportuj mimo to": "Trotzdem importieren",
  "Portfel zaimportowany — Twoje nody działają dalej":
      "Wallet importiert — deine Nodes laufen weiter",
  "Portfel zaimportowany: %s": "Wallet importiert: %s",
  "Błąd importu: %s": "Importfehler: %s",
  "Odebrano przydział": "Zuteilung eingelöst",
  "Wszystko już odebrane": "Alles bereits abgeholt",
  "Usunąć \"%s\"?": "\"%s\" löschen?",
  "Usunąć akcję dla \"%s\"?": "Aktion für \"%s\" löschen?",
  "Usuń z sieci": "Aus dem Netzwerk löschen",
  "Trwale usuwa node z Twoich urządzeń":
      "Entfernt den Node dauerhaft aus deinen Geräten",
  "Node POST-uje tu zdarzenia (message_received, batch_sent, sub_received, ws_connected). Puste = wyłączone.":
      "Der Node POSTet hier Ereignisse (message_received, batch_sent, sub_received, ws_connected). Leer = deaktiviert.",
  "Integracja wyłączona": "Integration deaktiviert",
  "Webhook zapisany": "Webhook gespeichert",
  "Nowy PIN (min. 4 cyfry)": "Neue PIN (mind. 4 Ziffern)",
  "PIN zmieniony": "PIN geändert",

  // ── Lokalizacja noda (GPS) ───────────────────────────────────
  "Włącz lokalizację (GPS) w telefonie": "Standort (GPS) am Handy einschalten",
  "Brak zgody na lokalizację": "Standortberechtigung verweigert",
  "Pozycja GPS pobrana ✓": "GPS-Position erfasst ✓",
  "Błąd GPS: %s": "GPS-Fehler: %s",
  "Najpierw pobierz pozycję GPS": "Zuerst die GPS-Position abrufen",
  "Lokalizacja potwierdzona i zapisana": "Standort bestätigt und gespeichert",
  "Stań przy nodzie i pobierz pozycję GPS — to potwierdza, że node jest naprawdę tutaj. Miasto uzupełni się samo.":
      "Stell dich neben den Node und rufe die GPS-Position ab — das bestätigt, dass der Node wirklich hier ist. Die Stadt wird automatisch ergänzt.",
  "Pobierz GPS ponownie": "GPS erneut abrufen",
  "Pobierz moją pozycję (GPS)": "Meine Position abrufen (GPS)",
  "POZYCJA GPS": "GPS-POSITION",
  "dokładność ±%s m": "Genauigkeit ±%s m",
  "Brak pozycji — naciśnij przycisk powyżej.":
      "Keine Position — tippe auf den Button oben.",
  "Rozmycie prywatności": "Privatsphäre-Unschärfe",
  "Na mapie ~200–800 m od prawdziwej pozycji (losowo)":
      "Auf der Karte ~200–800 m von der echten Position (zufällig)",
  "Na mapie dokładny adres noda": "Exakte Node-Adresse auf der Karte",
  "Zapisz lokalizację": "Standort speichern",

  // ── Node manager / lista nodów ───────────────────────────────
  "Dodaj": "Hinzufügen",
  "Szukaj": "Suchen",
  "Ręcznie": "Manuell",
  "Jak dodać node?": "Wie füge ich einen Node hinzu?",
  "ESP32 musi być włączony i w trybie konfiguracji (świeci LED)":
      "Der ESP32 muss eingeschaltet und im Konfigurationsmodus sein (LED leuchtet)",
  "Bluetooth musi być włączony na telefonie":
      "Bluetooth muss am Handy aktiviert sein",
  "Telefon musi być połączony z siecią WiFi z dostępem do internetu":
      "Das Handy muss mit einem WLAN mit Internetzugang verbunden sein",
  "WiFi, do której podłączysz node, musi być w zasięgu":
      "Das WLAN für den Node muss in Reichweite sein",
  "Przygotuj nazwę sieci (SSID) i hasło WiFi":
      "Halte WLAN-Namen (SSID) und Passwort bereit",
  "Dodaj nowy node przez BLE": "Neuen Node über BLE hinzufügen",
  "Szuka nodów SENSMOS w sieci WiFi.": "Sucht SENSMOS-Nodes im WLAN.",
  "Szukaj w sieci": "Im Netzwerk suchen",
  "Nie znaleziono nodów w sieci.": "Keine Nodes im Netzwerk gefunden.",
  "Dodany": "Hinzugefügt",
  "Wpisz IP i PIN gdy znasz adres noda.":
      "Gib IP und PIN ein, wenn du die Node-Adresse kennst.",
  "Adres IP noda": "Node-IP-Adresse",
  "Połącz i dodaj": "Verbinden und hinzufügen",
  "Wpisz adres IP": "IP-Adresse eingeben",
  "Brak odpowiedzi z %s.": "Keine Antwort von %s.",
  "Dodaję...": "Wird hinzugefügt...",
  "Panel": "Dashboard",
  "Odśwież": "Aktualisieren",
  "GALU saldo": "GALU-Guthaben",
  "Pokrycie": "Abdeckung",
  "Sąsiedzi": "Nachbarn",
  "Promień": "Radius",
  "Node niedostępny": "Node nicht erreichbar",
  "Brak nodów": "Keine Nodes",
  "Dodaj node przez BLE": "Node über BLE hinzufügen",

  // ── Zaufanie (trust) / tryb serwisowy ────────────────────────
  "Zaufanie noda": "Node-Vertrauen",
  "Przełączam node w tryb Bluetooth…":
      "Node wird in den Bluetooth-Modus geschaltet…",
  "Node nie odpowiada: %s": "Node antwortet nicht: %s",
  "Node restartuje się — szukam przez Bluetooth…":
      "Node startet neu — Suche über Bluetooth…",
  "Nie znalazłem noda przez Bluetooth.\nNode wróci sam do WiFi w ciągu 5 minut.":
      "Node über Bluetooth nicht gefunden.\nEr kehrt innerhalb von 5 Minuten selbst ins WLAN zurück.",
  "Połączono — przeprowadzam ceremonię…": "Verbunden — Zeremonie läuft…",
  "Autoryzacja BLE nieudana (PIN?)": "BLE-Autorisierung fehlgeschlagen (PIN?)",
  "Backend niedostępny — brak seedu ceremonii":
      "Backend nicht erreichbar — kein Zeremonie-Seed",
  "Rundy challenge (%s)…": "Challenge-Runden (%s)…",
  "Weryfikacja w sieci…": "Verifizierung im Netzwerk…",
  "Weryfikacja odrzucona: %s": "Verifizierung abgelehnt: %s",
  "Node zaufany — wraca do WiFi.":
      "Node vertrauenswürdig — kehrt ins WLAN zurück.",
  "Powtórz ceremonię": "Zeremonie wiederholen",
  "Przeprowadź ceremonię": "Zeremonie durchführen",
  "Ceremonia zakończona — node zaufany.":
      "Zeremonie abgeschlossen — Node vertrauenswürdig.",
  "Node zaufany": "Node vertrauenswürdig",
  "Node niezweryfikowany": "Node nicht verifiziert",
  "Ceremonia: %s": "Zeremonie: %s",
  "Przeprowadź ceremonię, aby potwierdzić,\nże to fizyczne urządzenie.":
      "Führe die Zeremonie durch, um zu bestätigen,\ndass dies ein physisches Gerät ist.",
  "Node restartuje się w tryb Bluetooth (zostaw go włączony).":
      "Der Node startet in den Bluetooth-Modus neu (eingeschaltet lassen).",
  "Telefon łączy się i wykonuje szybkie rundy challenge — dowód, że urządzenie jest fizycznie obok.":
      "Das Handy verbindet sich und führt schnelle Challenge-Runden aus — Beweis, dass das Gerät physisch in der Nähe ist.",
  "Node podpisuje atest swoim kluczem, Ty podpisujesz portfelem.":
      "Der Node signiert die Attestierung mit seinem Schlüssel, du signierst mit dem Wallet.",
  "Sieć weryfikuje oba podpisy i oznacza node jako zaufany. Node sam wraca do WiFi.":
      "Das Netzwerk prüft beide Signaturen und markiert den Node als vertrauenswürdig. Der Node kehrt selbst ins WLAN zurück.",
  "Tryb serwisowy": "Servicemodus",
  "Node nieosiągalny po sieci — przytrzymaj przycisk na nodzie 3 s, aż wejdzie w tryb Bluetooth…":
      "Node über das Netzwerk nicht erreichbar — halte die Taste am Node 3 s, bis er in den Bluetooth-Modus wechselt…",
  "Nie znalazłem noda przez Bluetooth.\nUpewnij się, że jest w trybie serwisowym (przycisk 3 s).":
      "Node über Bluetooth nicht gefunden.\nStelle sicher, dass er im Servicemodus ist (Taste 3 s).",
  "Zapisuję WiFi…": "WLAN wird gespeichert…",
  "WiFi zapisane — node restartuje się i łączy z siecią.":
      "WLAN gespeichert — der Node startet neu und verbindet sich.",
  "Pobieram kopię z noda…": "Sicherung wird vom Node geladen…",
  "Ten node nie ma kopii portfela": "Dieser Node hat keine Wallet-Sicherung",
  "Brak kopii": "Keine Sicherung",
  "Portfel odzyskany: %s": "Wallet wiederhergestellt: %s",
  "Wejdź w tryb serwisowy": "In den Servicemodus wechseln",
  "Zmień sieć WiFi": "WLAN-Netzwerk ändern",
  "wpisz nowe SSID i hasło — node przełączy się":
      "neues SSID und Passwort eingeben — der Node wechselt",
  "Odzyskaj portfel z noda": "Wallet vom Node wiederherstellen",
  "pobierz kopię portfela na ten telefon":
      "Wallet-Sicherung auf dieses Handy laden",
  "Po co tryb serwisowy?": "Wozu der Servicemodus?",
  "Zmiana WiFi i odzyskiwanie portfela działają tylko przez Bluetooth (bliskość fizyczna). Node przejdzie w tryb BLE — jeśli jest nieosiągalny po sieci, przytrzymaj przycisk na nodzie ok. 3 s.":
      "WLAN-Wechsel und Wallet-Wiederherstellung funktionieren nur über Bluetooth (physische Nähe). Der Node wechselt in den BLE-Modus — ist er über das Netzwerk nicht erreichbar, halte die Taste am Node ca. 3 s.",
  "Nowa sieć WiFi": "Neues WLAN-Netzwerk",
  "Nazwa sieci (SSID)": "Netzwerkname (SSID)",
  "Hasło": "Passwort",

  // ── Powiadomienia / Ustawienia / Encje / Lokalizacje / Ranking ─
  "Zapisano na %s/%s nodach": "Auf %s/%s Nodes gespeichert",
  "Powiadomienia": "Benachrichtigungen",
  "TOKEN PUSH (FCM)": "PUSH-TOKEN (FCM)",
  "wklej token FCM…": "FCM-Token einfügen…",
  "Włącz na nodach": "Auf Nodes aktivieren",
  "Wyłącz": "Deaktivieren",
  "STAN NA NODACH": "STATUS AUF DEN NODES",
  "włączone · %s…": "aktiviert · %s…",
  "wyłączone": "deaktiviert",
  "Token FCM jest pobierany automatycznie i rozsyłany na nody przy starcie aplikacji. To pole pokazuje aktualny token — możesz go też ręcznie wymusić na nodach. Node przekazuje go do backendu, który wysyła powiadomienia.":
      "Der FCM-Token wird automatisch geholt und beim App-Start an die Nodes verteilt. Dieses Feld zeigt den aktuellen Token — du kannst ihn auch manuell auf die Nodes erzwingen. Der Node leitet ihn ans Backend weiter, das die Benachrichtigungen sendet.",
  "Lokalizacja nodów": "Node-Standorte",
  "współrzędne wszystkich urządzeń": "Koordinaten aller Geräte",
  "token push, włącz/wyłącz na nodach":
      "Push-Token, auf Nodes ein-/ausschalten",
  "Aplikacja": "App",
  "Wersja": "Version",
  "Brak encji": "Keine Entitäten",
  "Publiczne": "Öffentlich",
  "Własne": "Eigene",
  "Zewnętrzne": "Extern",
  "Telemetria": "Telemetrie",
  "Radio LoRa": "LoRa-Funk",
  "Wiek: %s": "Alter: %s",
  "lokalna": "lokal",
  "Brak zapisanych nodów": "Keine gespeicherten Nodes",
  "Ustaw współrzędne każdego noda osobno — pozycja na mapie sieci i regiony scoringu.":
      "Setze die Koordinaten jedes Nodes einzeln — Position auf der Netzwerkkarte und Scoring-Regionen.",
  "Ranking miast": "Städte-Ranking",
  "%s nodów · %s online": "%s Nodes · %s online",

  // ── Pasek nawigacji / powiadomienia ──────────────────────────
  "Nowe powiadomienie\nsprawdź skrzynkę noda":
      "Neue Benachrichtigung\nprüfe den Node-Posteingang",

  // ── Komunikaty z serwisów (wyjątki → snackbar) ───────────────
  "Brak usługi SENSMOS": "SENSMOS-Dienst nicht gefunden",
  "Nie połączono": "Nicht verbunden",
  "Node nie pojawił się w sieci.\nSprawdź SSID i hasło WiFi.":
      "Der Node ist nicht im Netzwerk erschienen.\nPrüfe SSID und WLAN-Passwort.",
  "Node jest skonfigurowany i zarejestrowany, ale apka nie widzi go w tej sieci WiFi.\nTelefon jest prawdopodobnie w innej sieci niż node. Połącz telefon z tą samą siecią WiFi i dodaj node ręcznie (Szukaj nodów w sieci).":
      "Der Node ist eingerichtet und registriert, aber die App sieht ihn in diesem WLAN nicht.\nDein Telefon ist vermutlich in einem anderen Netzwerk als der Node. Verbinde das Telefon mit demselben WLAN und füge den Node manuell hinzu (Nodes im Netzwerk suchen).",
  "Błędny PIN lub uszkodzona kopia": "Falsche PIN oder beschädigte Sicherung",

  // ── Lokalizacja / weryfikacja / prywatność ───────────────────
  "Lokalizacja i weryfikacja": "Standort & Verifizierung",
  "ceremonia BLE + GPS — ustawia pozycję i potwierdza urządzenie":
      "BLE-+-GPS-Zeremonie — setzt die Position und verifiziert das Gerät",
  "PRYWATNOŚĆ": "PRIVATSPHÄRE",
  "Na mapie ~200–800 m od prawdziwej pozycji (losowo).":
      "Auf der Karte ~200–800 m von der echten Position (zufällig).",
  "Na mapie dokładny adres noda.": "Exakte Node-Adresse auf der Karte.",
  "Rozmycie włączone — na mapie ~200–800 m od pozycji":
      "Unschärfe an — auf der Karte ~200–800 m von der Position",
  "Rozmycie wyłączone — na mapie dokładny adres":
      "Unschärfe aus — exakte Adresse auf der Karte",
  "Najpierw ustaw lokalizację (ceremonia powyżej).":
      "Setze zuerst den Standort (Zeremonie oben).",
  "Wymaga firmware 0.27+ — zaktualizuj node.":
      "Erfordert Firmware 0.27+ — aktualisiere den Node.",
  "Wymaga firmware 0.25+ — zaktualizuj node.":
      "Erfordert Firmware 0.25+ — aktualisiere den Node.",
  "Tryb prywatny (ghost)": "Privater Modus (Ghost)",
  "Ukryty z mapy, przydział 0 GALU. Dane działają lokalnie; za subskrypcje płacisz.":
      "Von der Karte verborgen, 0 GALU-Zuteilung. Daten funktionieren lokal; Abos kosten weiterhin.",
  "Tryb prywatny włączony — node ukryty z mapy":
      "Privater Modus an — Node von der Karte ausgeblendet",
  "Tryb prywatny wyłączony": "Privater Modus aus",
  "Pobieram pozycję GPS...": "GPS-Position wird abgerufen...",
  "Zaraz poprosimy o lokalizację (GPS) — potwierdza, że node jest fizycznie tutaj. Bez niej node działa, ale otrzymuje znacznie mniejszy przydział.":
      "Gleich fragen wir nach dem Standort (GPS) — er bestätigt, dass der Node physisch hier ist. Ohne ihn läuft der Node, erhält aber eine deutlich geringere Zuteilung.",
  "Brak lokalizacji — node niewidoczny na mapie i nie otrzymuje przydziału.":
      "Kein Standort — Node nicht auf der Karte sichtbar und erhält keine Zuteilung.",
  "Ustaw lokalizację": "Standort festlegen",
  "Połącz się z siecią noda, aby ustawić lokalizację.":
      "Verbinde dich mit dem Netzwerk des Nodes, um den Standort festzulegen.",
  "Połącz się z siecią WiFi noda, aby zobaczyć encje i zmienić ustawienia.":
      "Verbinde dich mit dem WLAN des Nodes, um Entitäten zu sehen und Einstellungen zu ändern.",

  // ── Widok noda: chmura vs sieć lokalna ───────────────────────
  "raportuje": "meldet",
  "Raportują": "Melden",
  "cisza": "still",
  "brak danych z chmury": "keine Cloud-Daten",
  "W sieci": "Im Netzwerk",
  "Zdalnie": "Remote",
  "przed chwilą": "gerade eben",

  // ── Node-Kopplung (Schlüssel im Telefon, Kanal ausschließlich über LAN) ──
  "Zdalny dostęp": "Fernzugriff",
  "Zapamiętaj hasło na tym telefonie": "Passwort auf diesem Telefon merken",
  "sparowany — terminal i panel HA działają z dowolnego miejsca":
      "gekoppelt — Terminal und HA-Panel funktionieren von überall",
  "NIESPAROWANY — sparuj teraz, będąc w sieci noda":
      "NICHT GEKOPPELT — jetzt koppeln, solange du im Netzwerk des Nodes bist",
  "Sparuj": "Koppeln",
  "Sparuj node": "Node koppeln",
  "Node sparowany.": "Node gekoppelt.",
  "Node sparowany — możesz się połączyć.":
      "Node gekoppelt — du kannst dich jetzt verbinden.",
  "Node niesparowany": "Node nicht gekoppelt",
  "Najpierw sparuj node powyżej.": "Kopple zuerst den Node oben.",
  "Nie znam tego noda na tym telefonie.":
      "Dieses Telefon kennt diesen Node nicht.",
  "Zdalny dostęp wymaga jednorazowego sparowania w tej samej sieci WiFi co node.":
      "Fernzugriff erfordert eine einmalige Kopplung im selben WLAN wie der Node.",
  "Zdalny dostęp wymaga jednorazowego sparowania: telefon zapisze w nodzie tajny klucz, którego nasz serwer nigdy nie zobaczy. Bez niego nikt — łącznie z nami — nie otworzy tunelu do Twojej sieci.\n\nMusisz być teraz w tej samej sieci WiFi co node.":
      "Fernzugriff erfordert eine einmalige Kopplung: Das Telefon speichert einen geheimen Schlüssel auf dem Node, den unser Server nie sieht. Ohne ihn kann niemand — auch wir nicht — einen Tunnel in dein Netzwerk öffnen.\n\nDu musst jetzt im selben WLAN wie der Node sein.",
  "Wyłączyć zdalny dostęp?": "Fernzugriff deaktivieren?",
  "Node skasuje wszystkie klucze — terminal i panel HA przestaną działać ze WSZYSTKICH telefonów, także innych domowników. Ponowne włączenie wymaga bycia w sieci noda.":
      "Der Node löscht alle Schlüssel — Terminal und HA-Panel funktionieren dann auf ALLEN Telefonen nicht mehr, auch bei anderen im Haushalt. Zum Wiedereinschalten musst du im Netzwerk des Nodes sein.",
  "Zdalny dostęp wyłączony.": "Fernzugriff deaktiviert.",
  "Zły PIN noda.": "Falsche Node-PIN.",
  "Nie widzę noda w tej sieci — połącz telefon z tym samym WiFi co node.":
      "Node in diesem Netzwerk nicht gefunden — verbinde das Telefon mit demselben WLAN wie den Node.",
  "Node nie ma zapisanych kluczy (przeflashowany?) — sparuj go ponownie, będąc w jego sieci WiFi.":
      "Der Node hat keine gespeicherten Schlüssel (neu geflasht?) — kopple ihn erneut in seinem WLAN.",
  "Nowa płytka przejęła ID noda — zdalny dostęp wymaga ponownego sparowania: Ustawienia noda → Zdalny dostęp, będąc w jego sieci WiFi.":
      "Eine neue Platine hat die ID dieses Nodes übernommen — Fernzugriff erfordert erneute Kopplung: Node-Einstellungen → Fernzugriff, im WLAN des Nodes.",
  "Odtwarzam parowanie...": "Kopplung wird wiederhergestellt...",
  "Uwaga: to lekka wersja proxy, nie pełny tunel — jedno połączenie naraz, bez WebSocketów i strumieni. Proste panele HTTP zadziałają, ciężkie aplikacje nie.":
      "Hinweis: das ist ein leichtes Proxy, kein voller Tunnel — eine Verbindung auf einmal, keine WebSockets oder Streams. Einfache HTTP-Panels funktionieren, schwere Apps nicht.",
  "Zdalny dostęp sparowany ponownie.": "Fernzugriff erneut gekoppelt.",
  "Node odrzucił parowanie (HTTP %s).":
      "Der Node hat die Kopplung abgelehnt (HTTP %s).",
  "Node odrzucił żądanie (HTTP %s).":
      "Der Node hat die Anfrage abgelehnt (HTTP %s).",
  "Node nie jest sparowany z tym telefonem — sparuj go, będąc w tej samej sieci WiFi.":
      "Dieser Node ist nicht mit diesem Telefon gekoppelt — kopple ihn im selben WLAN.",
  "Wymagane sparowanie": "Kopplung erforderlich",
  "Rozumiem": "Verstanden",
  "Wymaga sparowania noda — tylko w jego sieci WiFi":
      "Erfordert Node-Kopplung — nur in seinem WLAN",
  "Node niesparowany — tunel nie ruszy. Sparuj, będąc w jego sieci WiFi.":
      "Node nicht gekoppelt — der Tunnel startet nicht. Koppeln, solange du in seinem WLAN bist.",
  "Ta integracja otwiera tunel do Twojej sieci, a zgodę na to daje sam node — nie nasz serwer. Trzeba zapisać w nim klucz, będąc w tej samej sieci WiFi: Ustawienia noda → Zdalny dostęp.\n\nIntegrację dodam już teraz, ale połączy się dopiero po sparowaniu.":
      "Diese Integration öffnet einen Tunnel in dein Netzwerk, und das erlaubt nur der Node selbst — nicht unser Server. Dafür musst du einen Schlüssel auf ihm speichern, während du im selben WLAN bist: Node-Einstellungen → Fernzugriff.\n\nIch füge die Integration jetzt hinzu, aber sie verbindet sich erst nach der Kopplung.",
  // ── 1.5.39/40: MQTT + LoRa awaryjne + push przez BE ──────────
  "MQTT (lokalny broker)": "MQTT (lokaler Broker)",
  "publikacja statusu i encji do Mosquitto / Home Assistant":
      "Status und Entitäten an Mosquitto / Home Assistant veröffentlichen",
  "LoRa awaryjne": "LoRa-Notfall",
  "encje nadawane radiem przy padzie internetu":
      "Entitäten, die bei Internetausfall per Funk gesendet werden",
  // ── 1.5.51: sekcja LoRa (odbiór/wysyłka/inbox) + Wydatki usług ──
  "awaryjne, odbiór czujników, wysyłka, inbox":
      "Notfall, Sensor-Empfang, Senden, Inbox",
  "Ten node nie ma radia LoRa (albo firmware bez LoRa).":
      "Dieser Node hat kein LoRa-Funkmodul (oder Firmware ohne LoRa).",
  "Encje nadawane beaconem przy padzie internetu + komendy z Panelu Emergency.":
      "Entitäten, die bei Internetausfall gesendet werden + Befehle aus dem Notfall-Panel.",
  "Odbiór ramek (czujniki LoRa)": "Frame-Empfang (LoRa-Sensoren)",
  "dzień użycia": "Nutzungstag",
  "Fraza-klucz zostaje TYLKO na nodzie — tę samą wpisz w swoje czujniki. Serwer przekazuje ramki na ślepo.":
      "Die Schlüsselphrase bleibt NUR auf dem Node — gib dieselbe in deine Sensoren ein. Der Server leitet Frames blind weiter.",
  "klucz ustawiony — wpisz, by zmienić":
      "Schlüssel gesetzt — tippen zum Ändern",
  "fraza-klucz": "Schlüsselphrase",
  "klucz ustawiony": "Schlüssel gesetzt",
  "brak klucza": "kein Schlüssel",
  "Przyjmuj ramki jawne (bez szyfrowania)": "Unverschlüsselte Frames annehmen",
  "Uwaga: jawną ramkę może nadać każdy, kto zna adres noda.":
      "Hinweis: einen unverschlüsselten Frame kann jeder senden, der die Node-Adresse kennt.",
  "Słuchaj czujników stale (tryb Punkt)": "Sensoren ständig empfangen (Punkt-Modus)",
  "id noda to 8 znaków 0-9 a-f.": "Die Node-ID hat 8 Zeichen 0-9 a-f.",
  "Numer czujnika 1–255.": "Sensornummer 1–255.",
  "Pytanie o odpowiedź: 0–120 minut.": "Nach Antwort fragen: 0–120 Minuten.",
  "Wysłane jako #%s. Czekam na potwierdzenie z domu (do 3 minut).": "Gesendet als #%s. Warte auf Bestätigung von zu Hause (bis zu 3 Minuten).",
  "Poprzednia wiadomość jeszcze czeka na potwierdzenie.": "Die vorige Nachricht wartet noch auf Bestätigung.",
  "Najpierw ustaw dom.": "Richte zuerst Zuhause ein.",
  "czeka na potwierdzenie": "wartet auf Bestätigung",
  "ostatnia dostarczona": "letzte zugestellt",
  "ostatnia bez potwierdzenia": "letzte nicht bestätigt",
  "gotowy": "bereit",
  "Dom bez internetu": "Zuhause ohne Internet",
  "Wiadomość idzie radiem prosto do Twojego noda w domu, bez serwera i bez internetu. Home Assistant w domu dostaje ją z noda w sieci lokalnej, a nod odsyła potwierdzenie.": "Die Nachricht geht per Funk direkt an deine Node zu Hause, ohne Server und ohne Internet. Home Assistant zu Hause bekommt sie von der Node im lokalen Netz, und die Node schickt eine Bestätigung zurück.",
  "Wymaga firmware komunikatora 0.17-kom lub nowszego.": "Benötigt Messenger-Firmware 0.17-kom oder neuer.",
  "Tablica ogłoszeń osiedla": "Schwarzes Brett der Siedlung",
  "Powtarzaj ogłoszenia moich grup": "Meldungen meiner Gruppen wiederholen",
  "Komunikator z zasilacza, np. na balkonie, co pół godziny powtarza przez dobę ostatnie ogłoszenia Twoich grup, więc dotrą też do sąsiadów, którzy byli poza zasięgiem. Teraz na tablicy: %s.": "Ein Messenger am Netzteil, z. B. auf dem Balkon, wiederholt einen Tag lang jede halbe Stunde die letzten Meldungen deiner Gruppen, damit auch Nachbarn sie bekommen, die außer Reichweite waren. Jetzt am Brett: %s.",
  "Wymaga firmware komunikatora 0.19-kom lub nowszego.": "Benötigt Messenger-Firmware 0.19-kom oder neuer.",
  "Limit czasu nadawania na tę godzinę. Następny punkt za chwilę.": "Sendezeit-Limit für diese Stunde erreicht. Der nächste Punkt kommt gleich.",
  "Brak pozycji GPS. Wyjdź pod niebo.": "Keine GPS-Position. Geh unter freien Himmel.",
  "Test zasięgu do domu": "Reichweitentest nach Hause",
  "Kopiuj GeoJSON": "GeoJSON kopieren",
  "Skopiowano punkty (GeoJSON)": "Punkte kopiert (GeoJSON)",
  "Idź z komunikatorem tam, gdzie chcesz mieć łączność z domem. Co 2 minuty apka zapisze punkt: zielony, gdy dom odpowiedział, czerwony, gdy cisza. Trzymaj ekran włączony.": "Geh mit dem Messenger dorthin, wo du Verbindung nach Hause haben willst. Alle 2 Minuten speichert die App einen Punkt: grün, wenn das Zuhause geantwortet hat, rot bei Stille. Lass den Bildschirm an.",
  "Punkty: %s · dom odpowiedział: %s · cisza: %s": "Punkte: %s · Zuhause antwortete: %s · Stille: %s",
  "Ostatnio: RSSI %s dBm, SNR %s dB": "Zuletzt: RSSI %s dBm, SNR %s dB",
  "Zatrzymaj test": "Test stoppen",
  "Zacznij test": "Test starten",
  "Każdy punkt to krótkie nadanie w paśmie 868 MHz, które ma limit czasu nadawania; godzina testu to około 30 punktów. Dom musi mieć blueprint komunikator_dom w wersji z testem zasięgu.": "Jeder Punkt ist eine kurze Sendung auf 868 MHz mit Sendezeit-Limit; eine Stunde Test sind etwa 30 Punkte. Zuhause braucht die Blueprint-Version komunikator_dom mit Reichweitentest.",
  "Mapa miejsc, z których dom Cię słyszy": "Karte der Orte, an denen dich das Zuhause hört",
  "Wymaga firmware komunikatora 0.18-kom lub nowszego.": "Benötigt Messenger-Firmware 0.18-kom oder neuer.",
  "Nod": "Node",
  "Wiadomość do domu": "Nachricht nach Hause",
  "Wyślij do domu": "Nach Hause senden",
  "id noda w domu (8 znaków)": "ID der Node zu Hause (8 Zeichen)",
  "Fraza-klucz noda": "Schlüsselphrase der Node",
  "Numer czujnika (sub)": "Sensornummer (sub)",
  "Pytaj o odpowiedź co (min)": "Nach Antwort fragen alle (Min.)",
  "id i frazę znajdziesz w apce: nod w domu → LoRa → Odbiór ramek. Ten nod ustaw w trybie Punkt, żeby słyszał komunikator cały czas.": "ID und Phrase findest du in der App: Node zu Hause → LoRa → Frame-Empfang. Stelle diese Node auf den Punkt-Modus, damit sie den Messenger ständig hört.",
  "Wyłącz dom": "Zuhause ausschalten",
  "Ustaw dom": "Zuhause einrichten",
  "Wiadomość radiem prosto do noda w domu i do Home Assistant, bez internetu.": "Nachricht per Funk direkt an die Node zu Hause und an Home Assistant, ohne Internet.",
  "Zmień": "Ändern",
  "Zapisane. Dostaniesz powiadomienie, gdy woda zacznie szybko rosnąć.": "Gespeichert. Du bekommst eine Benachrichtigung, wenn das Wasser schnell steigt.",
  "Alert wyłączony.": "Alarm ausgeschaltet.",
  "Alert sąsiedzki: woda": "Nachbarschaftsalarm: Wasser",
  "Sąsiedzi z czujnikiem poziomu wody nad rzeką, potokiem albo stawem udostępniają odczyty w otwartych danych Sensmos. Gdy na którejś stacji w pobliżu Twojego noda woda szybko rośnie, dostaniesz powiadomienie na telefon.": "Nachbarn mit einem Pegelsensor an einem Fluss, Bach oder Teich teilen ihre Messwerte in den offenen Daten von Sensmos. Steigt das Wasser an einer Station in der Nähe deines Nodes schnell, bekommst du eine Benachrichtigung aufs Handy.",
  "Powiadamiaj mnie": "Benachrichtige mich",
  "Promień: %s km": "Umkreis: %s km",
  "Przyrost: %s cm w 3 godziny": "Anstieg: %s cm in 3 Stunden",
  "To pomoc sąsiedzka z czujników amatorskich, nie oficjalne ostrzeżenie. Komunikaty służb i IMGW mają pierwszeństwo. Jedno powiadomienie najwyżej co 6 godzin.": "Das ist Nachbarschaftshilfe aus Hobby-Sensoren, keine amtliche Warnung. Meldungen der Behörden und des Wetter- und Hochwasserdienstes haben Vorrang. Höchstens eine Benachrichtigung alle 6 Stunden.",
  "powiadomienie, gdy woda rośnie u sąsiadów w pobliżu": "Benachrichtigung, wenn bei Nachbarn in der Nähe das Wasser steigt",
  "Czujnik LoRa Sensmos z apki": "Sensmos-LoRa-Sensor aus der App",
  "Kanał domowy Sensmos (EU). Nie zmieniaj tych wartości.": "Sensmos-Heimkanal (EU). Diese Werte nicht ändern.",
  "Fraza musi mieć co najmniej 8 znaków": "Die Phrase braucht mindestens 8 Zeichen",
  "Fraza zapisana na nodzie": "Phrase auf der Node gespeichert",
  "Nie udało się zapisać frazy": "Phrase konnte nicht gespeichert werden",
  "Dodaj czujnik LoRa": "LoRa-Sensor hinzufügen",
  "Apka przygotuje plik ESPHome dla płytki z radiem SX1262. Czujnik nadaje do tego noda, a encje pojawią się w Home Assistant jako sensor.sensmos_lora_<sub>_*.": "Die App erstellt eine ESPHome-Datei für ein Board mit SX1262-Funk. Der Sensor sendet an diese Node, und die Entitäten erscheinen in Home Assistant als sensor.sensmos_lora_<sub>_*.",
  "Płytka": "Board",
  "Nazwa czujnika": "Sensorname",
  "Fraza-klucz": "Schlüsselphrase",
  "Ten node ma już klucz. Wpisz tę samą frazę, której używają Twoje czujniki. Ustawienie nowej odetnie dotychczasowe czujniki.": "Diese Node hat schon einen Schlüssel. Gib dieselbe Phrase ein, die deine Sensoren nutzen. Eine neue trennt die bisherigen Sensoren ab.",
  "Node nie ma jeszcze klucza. Apka wylosowała frazę: zapisz ją na nodzie, a ta sama trafi do pliku czujnika.": "Die Node hat noch keinen Schlüssel. Die App hat eine zufällige Phrase erzeugt: speichere sie auf der Node, dieselbe kommt in die Sensordatei.",
  "Ustaw nową": "Neu setzen",
  "Zapisz na nodzie": "Auf der Node speichern",
  "Najpierw zapisz frazę na nodzie, inaczej node odrzuci ramki czujnika.": "Speichere die Phrase zuerst auf der Node, sonst lehnt die Node die Frames des Sensors ab.",
  "Fraza w pliku musi być tą samą, co na nodzie.": "Die Phrase in der Datei muss dieselbe sein wie auf der Node.",
  "Wklej plik w ESPHome (dodatek HA albo esphome.io/web), wgraj na płytkę i gotowe.": "Füge die Datei in ESPHome ein (HA-Add-on oder esphome.io/web), flashe das Board und fertig.",
  "Skopiowano": "Kopiert",
  "Kopiuj YAML": "YAML kopieren",
  "Odbiór: node w zasięgu w trybie Punkt słyszy czujnik cały czas (LoRa → Odbiór ramek). Hub 0.2.0-beta5 dodaje też alarm, gdy czujnik zamilknie.": "Empfang: Eine Node in Reichweite im Punkt-Modus hört den Sensor ständig (LoRa → Frame-Empfang). Hub 0.2.0-beta5 meldet außerdem, wenn der Sensor verstummt.",
  "Temperatura (DS18B20)": "Temperatur (DS18B20)",
  "Drzwi / brama (kontaktron)": "Tür / Tor (Reedkontakt)",
  "Zalanie (sonda)": "Wasserleck (Sonde)",
  "Node stoi na kanale domowym i słyszy czujniki oraz komunikator cały czas.": "Die Node bleibt auf dem Heimkanal und hört Sensoren und den Messenger ständig.",
  "Skaner zmienia kanał co 10 min, więc czujniki słyszy tylko przez część godziny. Włącz, jeśli ten node odbiera Twoje czujniki.": "Ein Scanner wechselt alle 10 Min. den Kanal und hört Sensoren daher nur einen Teil jeder Stunde. Schalte das ein, wenn diese Node deine Sensoren empfängt.",
  "Node jest offline — spróbuj, gdy wróci do sieci": "Die Node ist offline. Versuche es erneut, wenn sie wieder online ist.",
  "Wyślij ramkę": "Frame senden",
  "adresat (id8)": "Empfänger (id8)",
  "treść (do 128 B)": "Inhalt (bis 128 B)",
  "Podaj dst (8 hex) i treść": "dst (8 Hex) und Inhalt eingeben",
  "Zakolejkowane — nadanie w ciągu kilku(nastu) sekund":
      "In Warteschlange — Senden innerhalb von Sekunden",
  "Inbox LoRa": "LoRa-Inbox",
  "Pusto — ramki i komendy odebrane przez LoRa pojawią się tutaj.":
      "Leer — über LoRa empfangene Frames und Befehle erscheinen hier.",
  "Wydatki usług": "Dienst-Ausgaben",
  "Program testów": "Testprogramm",
  // ── Pomysły: „Czego brakuje?” (1.6.5) ──
  "Nie teraz": "Nicht jetzt",
  "Czego Ci brakuje w Sensmosie?": "Was fehlt dir bei Sensmos?",
  "Co w Sensmosie najbardziej Cię irytuje?": "Was nervt dich an Sensmos am meisten?",
  "Do czego używasz swojego noda albo do czego chciałbyś go używać?": "Wofür nutzt du deinen Node, oder wofür würdest du ihn gern nutzen?",
  "Napisz choć jedno zdanie (min. 10 znaków).": "Schreib mindestens einen Satz (min. 10 Zeichen).",
  "Bez linków, proszę. Opisz pomysł słowami.": "Bitte keine Links. Beschreib die Idee in Worten.",
  "Na dziś wystarczy, dziękujemy! Spróbuj jutro.": "Für heute reicht es, danke! Versuch es morgen wieder.",
  "Nie udało się wysłać (%s).": "Senden fehlgeschlagen (%s).",
  "Brak połączenia z serwerem. Spróbuj później.": "Keine Verbindung zum Server. Versuch es später.",
  "Dziękujemy! Twój pomysł jest na sensmos.com/roadmap.": "Danke! Deine Idee steht auf sensmos.com/roadmap.",
  "Jedno zdanie wystarczy. Pomysły widać publicznie na sensmos.com/roadmap, najpopularniejsze trafiają do planu.": "Ein Satz reicht. Ideen sind öffentlich auf sensmos.com/roadmap, die beliebtesten kommen in den Plan.",
  "np. chcę widzieć temperaturę z mojej stacji pogodowej w apce": "z. B. ich möchte die Temperatur meiner Wetterstation in der App sehen",
  "Zgłoś pomysł": "Idee vorschlagen",
  "czego brakuje w Sensmosie, trafia na roadmapę": "was bei Sensmos fehlt, landet auf der Roadmap",
  "testuj nowe wersje, wysyłaj raporty, zbieraj punkty": "neue Versionen testen, Berichte senden, Punkte sammeln",
  "Testujesz nowe wersje apki, hubu i firmware według scenariuszy, a serwer zalicza je automatycznie. Przydział GALU z puli testów, co miesiąc według punktów. Bez maila: liczy się tylko portfel.": "Du testest neue Versionen von App, Hub und Firmware nach Szenarien, der Server prüft sie automatisch. GALU-Zuteilung aus dem Testpool, monatlich nach Punkten. Keine E-Mail: nur dein Wallet zählt.",
  "Jesteś w programie": "Du bist im Programm",
  "Zapis do programu": "Am Programm teilnehmen",
  "Nick (opcjonalny, widoczny w rankingu)": "Nick (optional, im Ranking sichtbar)",
  "Płytka ESP32": "ESP32-Board",
  "brak": "keins",
  "Mam Sensmos Hub (Docker)": "Ich betreibe Sensmos Hub (Docker)",
  "Mam Home Assistant": "Ich betreibe Home Assistant",
  "Tryb testera": "Tester-Modus",
  "most Modbus TCP dla HA i odczyt dowolnych rejestrów (falownik, licznik, pompa ciepła)": "Modbus-TCP-Brücke für HA und Lesen beliebiger Register (Wechselrichter, Zähler, Wärmepumpe)",
  "Ten nod ma za stary firmware — Modbus wymaga nowszej wersji": "Die Firmware dieses Nodes ist zu alt — Modbus braucht eine neuere Version",
  "Nowy rejestr": "Neues Register",
  "Rejestr": "Register",
  "Nazwa (np. moc_pv)": "Name (z. B. pv_leistung)",
  "Adres": "Adresse",
  "Slave (puste = domyślny)": "Slave (leer = Standard)",
  "Funkcja": "Funktion",
  "Typ": "Typ",
  "Mnożnik": "Faktor",
  "Jednostka": "Einheit",
  "Młodsze słowo pierwsze": "Niederwertiges Wort zuerst",
  "Podłącz moduł RS485 (np. MAX485) do urządzenia (falownik, licznik, pompa ciepła, rekuperator…) i do pinów ESP32. Wszystko działa w Twojej sieci, bez chmury.": "Schließe ein RS485-Modul (z. B. MAX485) an das Gerät (Wechselrichter, Zähler, Wärmepumpe, Lüftungsanlage…) und an die ESP32-Pins an. Alles läuft in deinem Netz, ohne Cloud.",
  "Połączenie RS485": "RS485-Verbindung",
  "Prędkość": "Baudrate",
  "Parzystość": "Parität",
  "Most Modbus TCP": "Modbus-TCP-Brücke",
  "Włącz most (port 502)": "Brücke einschalten (Port 502)",
  "Home Assistant, Node-RED i inne programy łączą się z nodem jak z bramką Modbus TCP i czytają dowolne rejestry.": "Home Assistant, Node-RED und andere Programme verbinden sich mit dem Node wie mit einem Modbus-TCP-Gateway und lesen beliebige Register.",
  "Zezwól na zapis": "Schreiben erlauben",
  "Pozwala programom w sieci zmieniać ustawienia urządzenia. Włącz tylko, jeśli wiesz, co robisz.": "Erlaubt Programmen im Netz, Einstellungen des Geräts zu ändern. Nur einschalten, wenn du weißt, was du tust.",
  "Wklej do configuration.yaml w Home Assistancie i dopisz własne czujniki (sensors:) z adresami rejestrów.": "In configuration.yaml in Home Assistant einfügen und eigene Sensoren (sensors:) mit Registeradressen ergänzen.",
  "Klient połączony · odpowiedzi %s · błędy %s": "Client verbunden · Antworten %s · Fehler %s",
  "Brak połączonego klienta": "Kein Client verbunden",
  "Odczyt przez nod": "Auslesen durch den Node",
  "Nod sam czyta rejestry co 10 s": "Der Node liest die Register selbst alle 10 s",
  "Wartości pojawiają się na karcie noda, w integracji Sensmos w HA i w danych sieci.": "Die Werte erscheinen auf der Node-Karte, in der Sensmos-Integration in HA und in den Netzdaten.",
  "Gotowa lista podmienia rejestry i od razu zapisuje.": "Eine fertige Liste ersetzt die Register und speichert sofort.",
  "Dodaj rejestr": "Register hinzufügen",
  "Czekam na pierwszą odpowiedź… (błędy: %s)": "Warte auf die erste Antwort… (Fehler: %s)",
  "Udostępnij instalatorowi": "Mit Installateur teilen",
  "instalator PV widzi produkcję, baterię i alarmy (tylko podgląd)": "dein PV-Installateur sieht Erzeugung, Akku und Alarme (nur Ansicht)",
  "Podaj adres portfela instalatora (0x…)": "Gib die Wallet-Adresse des Installateurs ein (0x…)",
  "Udostępniono instalatorowi": "Mit dem Installateur geteilt",
  "Beta: niezweryfikowane na prawdziwym falowniku. Zgłoś, czy wartości i kierunek baterii się zgadzają.": "Beta: noch nicht an einem echten Wechselrichter geprüft. Melde, ob die Werte und die Akkurichtung stimmen.",
  "Zgłoś wynik": "Ergebnis melden",
  "Podpiąć ten plugin do noda %s?": "Dieses Plugin an Node %s anhängen?",
  "Podepnij": "Anhängen",
  "Zaproszenie od: %s. Sprawdź, czy to Twój instalator i czy adres zgadza się z tym, który Ci podał.": "Einladung von: %s. Prüfe, ob das dein Installateur ist und die Adresse mit der übereinstimmt, die er dir gegeben hat.",
  "instalator bez nazwy": "Installateur ohne Namen",
  "Najpierw dodaj noda, potem otwórz zaproszenie ponownie.": "Füge zuerst einen Node hinzu und öffne die Einladung dann erneut.",
  "Który nod udostępnić instalatorowi?": "Welchen Node möchtest du mit dem Installateur teilen?",
  "Twój instalator PV zobaczy na sensmos.com/installer produkcję, baterię, sieć i alarmy tego noda. Tylko podgląd, bez sterowania. Możesz odebrać dostęp w każdej chwili.": "Dein PV-Installateur sieht auf sensmos.com/installer Erzeugung, Akku, Netz und Alarme dieses Nodes. Nur Ansicht, keine Steuerung. Du kannst den Zugriff jederzeit entziehen.",
  "Adres portfela instalatora (0x…)": "Wallet-Adresse des Installateurs (0x…)",
  "Nazwa instalacji dla instalatora (opcjonalnie)": "Anlagenname für den Installateur (optional)",
  "Udostępnij": "Teilen",
  "Ten nod nie jest nikomu udostępniony.": "Dieser Node ist mit niemandem geteilt.",
  "Odbierz dostęp": "Zugriff entziehen",
  "Falownik PV": "PV-Wechselrichter",
  "odczyt falownika przez RS485 (Modbus), lokalnie i w HA": "Wechselrichter über RS485 (Modbus) auslesen, lokal und in HA",
  "Ten nod ma za stary firmware — falownik wymaga nowszej wersji": "Die Firmware dieses Nodes ist zu alt — der Wechselrichter braucht eine neuere Version",
  "Nod odpowiedział %s": "Der Node antwortete %s",
  "Nod odrzucił ustawienia: %s": "Der Node hat die Einstellungen abgelehnt: %s",
  "Podłącz moduł RS485 (np. MAX485) do portu BMS/RS485 falownika i do pinów ESP32. Nod tylko czyta dane falownika, niczego w nim nie zmienia.": "Verbinde ein RS485-Modul (z. B. MAX485) mit dem BMS/RS485-Port des Wechselrichters und den ESP32-Pins. Der Node liest nur Daten und ändert nichts am Wechselrichter.",
  "Model falownika": "Wechselrichter-Modell",
  "DE/RE: -1, gdy moduł RS485 przełącza kierunek sam.": "DE/RE: -1, wenn das RS485-Modul die Richtung selbst umschaltet.",
  "Włącz odczyt": "Auslesen starten",
  "Czekam na pierwszą odpowiedź falownika… (błędy: %s)": "Warte auf die erste Antwort des Wechselrichters… (Fehler: %s)",
  "Ostatni odczyt %s s temu · udane %s · błędy %s": "Letzter Wert vor %s s · ok %s · Fehler %s",
  "Nie widzę urządzenia w sieci. Połącz telefon z tą samą siecią Wi-Fi co nod i spróbuj ponownie.": "Gerät im Netz nicht gefunden. Verbinde das Telefon mit demselben WLAN wie der Node und versuche es erneut.",
  "Mam Home Assistanta — nod bez płytki": "Ich habe Home Assistant — ein Node ohne Platine",
  "Sensmos Hub w Home Assistant": "Sensmos Hub in Home Assistant",
  "Dodatek zamienia komputer z Twoim Home Assistantem w noda: bez płytki, mierzy łącze i otwiera tunel do HA. Pole owner możesz zostawić puste (dodatek od 0.2.0-beta4): uruchom dodatek, wróć tu i wybierz „Znajdź Huba w sieci”, a PIN pokaże Home Assistant w powiadomieniu. Starszy dodatek: wklej adres portfela jako owner.": "Das Add-on macht den Rechner mit deinem Home Assistant zum Node: ohne Platine, es misst deine Leitung und öffnet den Tunnel zu HA. Das Feld owner kannst du leer lassen (Add-on ab 0.2.0-beta4): Add-on starten, hierher zurückkommen und „Hub im Netz finden“ wählen; Home Assistant zeigt die PIN in einer Benachrichtigung. Älteres Add-on: deine Wallet-Adresse als owner einfügen.",
  "Znajdź Huba w sieci": "Hub im Netz finden",
  "Ten Hub nie ma jeszcze właściciela. Najpierw utwórz portfel w apce, potem dodaj Huba.": "Dieser Hub hat noch keinen Besitzer. Lege zuerst in der App eine Wallet an und füge dann den Hub hinzu.",
  "Przypisuję Huba do portfela...": "Hub wird deiner Wallet zugeordnet...",
  "Ten Hub jest już przypisany do innego portfela.": "Dieser Hub ist bereits einer anderen Wallet zugeordnet.",
  "Hub nie mógł się zarejestrować: %s": "Der Hub konnte sich nicht registrieren: %s",
  "Skopiowano adres portfela": "Wallet-Adresse kopiert",
  "Kopiuj adres portfela": "Wallet-Adresse kopieren",
  "Otwórz w Home Assistant": "In Home Assistant öffnen",
  "Czujniki Huba": "Hub-Sensoren",
  "czujniki z Home Assistanta i wybór, które udostępnić": "Sensoren aus Home Assistant und welche geteilt werden",
  "Ten Hub jest za stary — zaktualizuj go do 0.2.0-beta1 lub nowszego": "Dieser Hub ist zu alt — aktualisiere ihn auf 0.2.0-beta1 oder neuer",
  "Hub odpowiedział %s": "Der Hub antwortete %s",
  "Zapisano wybór czujników": "Sensorauswahl gespeichert",
  "włączony": "an",
  "wyłączony": "aus",
  "Hub czyta czujniki, które zna Twój Home Assistant. Zaznacz te, które chcesz udostępnić sieci Sensmos; reszta zostaje tylko w domu.": "Der Hub liest die Sensoren, die dein Home Assistant kennt. Markiere die, die du mit dem Sensmos-Netz teilen willst; der Rest bleibt zu Hause.",
  "Hub nie ma dostępu do Home Assistanta. W dodatku HA działa sam; w Dockerze ustaw HUB_HA_URL i HUB_HA_TOKEN.": "Der Hub hat keinen Zugriff auf Home Assistant. Das HA-Add-on funktioniert von selbst; in Docker HUB_HA_URL und HUB_HA_TOKEN setzen.",
  "Home Assistant: %s": "Home Assistant: %s",
  "Home Assistant nie zgłasza żadnych czujników z wartością.": "Home Assistant meldet keine Sensoren mit Wert.",
  "Zapisz wybór (%s udostępnionych)": "Auswahl speichern (%s geteilt)",
  "Udostępnione odczyty Hub wysyła do sieci co 5 minut, tak jak nod ESP32 (od Huba 0.2.0-beta1). Reszta czujników nie opuszcza domu.": "Geteilte Werte sendet der Hub alle 5 Minuten ans Netz, wie ein ESP32-Node (ab Hub 0.2.0-beta1). Die übrigen Sensoren verlassen dein Zuhause nicht.",
  "Pytam Huba o podpis w sieci domowej…": "Frage den Hub im Heimnetz nach der Signatur…",
  "Włącz lokalizację telefonu — Hub dostaje pozycję z telefonu": "Schalte den Standort des Telefons ein — der Hub bekommt seine Position vom Telefon",
  "Serwer nie wydał ziarna ceremonii": "Der Server hat keinen Zeremonie-Seed ausgegeben",
  "Ten Hub jest za stary — zaktualizuj go do 0.1.2 lub nowszego": "Dieser Hub ist zu alt — aktualisiere ihn auf 0.1.2 oder neuer",
  "Hub odmówił podpisu (%s)": "Der Hub hat die Signatur verweigert (%s)",
  "Hub podpisał nie ten atest": "Der Hub hat die falsche Bestätigung signiert",
  "Telefon musi być w tej samej sieci Wi-Fi co Hub (wyłącz dane komórkowe i VPN)": "Das Telefon muss im selben WLAN wie der Hub sein (mobile Daten und VPN aus)",
  "Serwer odrzucił potwierdzenie: %s": "Der Server hat die Bestätigung abgelehnt: %s",
  "Telefon musi być w tej samej sieci Wi-Fi co Hub.": "Das Telefon muss im selben WLAN wie der Hub sein.",
  "Hub podpisuje jednorazowe wyzwanie swoim kluczem, Ty podpisujesz portfelem.": "Der Hub signiert eine einmalige Challenge mit seinem Schlüssel, du mit deinem Wallet.",
  "Sieć sprawdza oba podpisy i to, że telefon i Hub łączą się z internetem z tego samego adresu.": "Das Netz prüft beide Signaturen und dass Telefon und Hub über dieselbe Adresse ins Internet gehen.",
  "Potwierdzony Hub otrzymuje GALU z połową wagi noda ESP32.": "Ein bestätigter Hub erhält GALU mit halbem Zuteilungsgewicht eines ESP32-Nodes.",
  "Brak nodów w aplikacji": "Keine Nodes in der App",
  "Wybierz nod": "Node wählen",
  "Pytam nod o logi…": "Frage den Node nach seinen Logs…",
  "Logi noda wysłane (paczka #%s, %s linii)": "Node-Logs gesendet (Paket #%s, %s Zeilen)",
  "To nie jest nod z Twojego portfela": "Dieser Node gehört nicht zu deinem Wallet",
  "Nod nie odpowiedział: logi wymagają firmware 1.12 lub nowszego i noda online": "Der Node hat nicht geantwortet: Logs brauchen Firmware 1.12 oder neuer und einen Node online",
  "Wyślij logi noda": "Node-Logs senden",
  "więcej logów, raporty oznaczone scenariuszem, wersje beta apki w „Sprawdź aktualizację”": "mehr Logs, Berichte mit Szenario markiert, Beta-Versionen der App unter „Nach Updates suchen“",
  "Zapisz zmiany": "Änderungen speichern",
  "Zapisz się": "Anmelden",
  "Zapisano do programu testów": "Für das Testprogramm angemeldet",
  "Wyślij raport": "Bericht senden",
  "Paczka diagnostyczna: wersja, urządzenie, logi apki bez tokenów i kluczy. Serwer dodatkowo wycina sekrety.": "Diagnosepaket: Version, Gerät, App-Logs ohne Tokens oder Schlüssel. Der Server entfernt zusätzlich Geheimnisse.",
  "Scenariusz (id, opcjonalnie)": "Szenario (ID, optional)",
  "Co się stało (opcjonalnie)": "Was passiert ist (optional)",
  "Co się stało (wymagane przy „Nie działa”)": "Was passiert ist (Pflicht bei „Funktioniert nicht“)",
  "Opisz, co zrobiłeś i co się stało (min. 10 znaków). Wersje i logi dołączą się same.": "Beschreibe, was du gemacht hast und was passiert ist (mind. 10 Zeichen). Versionen und Logs werden automatisch angehängt.",
  "Logi noda dołączają się automatycznie.": "Node-Logs werden automatisch angehängt.",
  "Działa": "Funktioniert",
  "Nie działa": "Funktioniert nicht",
  "Raport #%s wysłany": "Bericht #%s gesendet",
  "Wysłane raporty: %s": "Gesendete Berichte: %s",
  "Odblokuj portfel, aby podpisać": "Entsperre das Wallet zum Signieren",
  "Brak połączenia z serwerem": "Keine Verbindung zum Server",
  "Przydziały portfela": "Wallet-Zuteilungen",
  "za nody i za usługi — per miesiąc i per epoka": "für Nodes und Dienste — pro Monat und pro Epoche",
  "nody %s · usługi %s": "Nodes %s · Dienste %s",
  "Brak przydziałów — node otrzymuje GALU od pierwszej pełnej epoki online.": "Noch keine Zuteilungen — ein Node erhält GALU ab seiner ersten vollen Epoche online.",
  "MIESIĄCE": "MONATE",
  "EPOKI": "EPOCHEN",
  "Epoka %s": "Epoche %s",
  "w toku": "läuft",
  "ryczałty dobowe — ostatnie 30 dni": "Tagespauschalen — letzte 30 Tage",
  "Brak naliczeń — płatne funkcje nie były używane.":
      "Keine Abbuchungen — bezahlte Funktionen wurden nicht genutzt.",
  "LoRa: odbiór ramek (AES)": "LoRa: Frame-Empfang (AES)",
  "LoRa: odbiór ramek jawnych": "LoRa: unverschlüsselter Frame-Empfang",
  "LoRa: wysyłka ramek": "LoRa: Frame-Versand",
  "Tunel (SSH / HA / panel)": "Tunnel (SSH / HA / Panel)",
  "Nie można połączyć z nodem: %s": "Node nicht erreichbar: %s",
  "Ten node nie obsługuje MQTT — zaktualizuj firmware do 0.90 lub nowszego.":
      "Dieser Node unterstützt kein MQTT — aktualisiere die Firmware auf 0.90 oder neuer.",
  "Podaj adres brokera": "Broker-Adresse eingeben",
  "Zapisano — node łączy się z brokerem":
      "Gespeichert — der Node verbindet sich mit dem Broker",
  "Połączony z brokerem · wysłano %s wiadomości":
      "Mit dem Broker verbunden · %s Nachrichten gesendet",
  "Łączenie... %s": "Verbinde... %s",
  "Włączone": "Aktiviert",
  "Wyłączone": "Deaktiviert",
  "Node publikuje do brokera w Twojej sieci: status (online/offline), diagnostykę, encje (z auto-wykryciem w Home Assistant) i wiadomości. Działa też bez internetu — temat net/wan mówi, czy internet w domu żyje.":
      "Der Node veröffentlicht an einen Broker in deinem Netzwerk: Status (online/offline), Diagnose, Entitäten (automatisch von Home Assistant erkannt) und Nachrichten. Funktioniert auch ohne Internet — das Topic net/wan sagt dir, ob das Internet zu Hause lebt.",
  "Adres brokera (IP w LAN)": "Broker-Adresse (LAN-IP)",
  "Użytkownik (opcjonalnie)": "Benutzer (optional)",
  "Hasło (opcjonalnie)": "Passwort (optional)",
  "Zapisywanie...": "Speichern...",
  "Ten node nie obsługuje trybu awaryjnego — wymaga firmware 0.91+ na płytce z radiem LoRa (SX1262, wariant -lora).":
      "Dieser Node unterstützt den Notfallmodus nicht — er braucht Firmware 0.91+ auf einer Platine mit LoRa-Funk (SX1262, Variante -lora).",
  "Zapisano — node nada te encje przy awarii":
      "Gespeichert — der Node sendet diese Entitäten bei einem Ausfall",
  "TRYB AWARYJNY AKTYWNY — node nadaje te encje przez LoRa":
      "NOTFALLMODUS AKTIV — der Node sendet diese Entitäten über LoRa",
  "Gdy node straci internet, dołączy wybrane encje (max %s) do ramki radiowej LoRa. Jeśli usłyszy go sąsiedni node albo brama, dostaniesz powiadomienie z ostatnimi wartościami — mimo że Twój dom jest offline.":
      "Verliert der Node das Internet, hängt er die gewählten Entitäten (max. %s) an seinen LoRa-Funkrahmen. Hört ihn ein Nachbar-Node oder ein Gateway, bekommst du eine Benachrichtigung mit den letzten Werten — obwohl dein Zuhause offline ist.",
  "Node nie ma jeszcze żadnych encji.": "Der Node hat noch keine Entitäten.",
  "Maksymalnie %s encje": "Höchstens %s Entitäten",
  "Zapisz (%s/%s)": "Speichern (%s/%s)",
  "Zarejestrowane w SENSMOS": "Bei SENSMOS registriert",
  "Brak tokenu FCM (usługi Google niedostępne?)":
      "Kein FCM-Token (Google-Dienste nicht verfügbar?)",
  "Niezarejestrowane": "Nicht registriert",
  "Zarejestruj ponownie": "Erneut registrieren",
  "Rejestrowanie...": "Registriere...",
  "Token zarejestrowany — powiadomienia aktywne na tym urządzeniu.":
      "Token registriert — Benachrichtigungen sind auf diesem Gerät aktiv.",
  "Rejestracja nie powiodła się — sprawdź internet i spróbuj ponownie.":
      "Registrierung fehlgeschlagen — prüfe deine Internetverbindung und versuche es erneut.",
  "Powiadomienia rejestrują się automatycznie przy starcie aplikacji — jedna rejestracja obejmuje wszystkie Twoje nody (akcje skryptów, wiadomości, alarm o utracie łączności przez LoRa). Wyłączysz je w systemowych ustawieniach powiadomień.":
      "Benachrichtigungen registrieren sich automatisch beim App-Start — eine Registrierung deckt alle deine Nodes ab (Skript-Aktionen, Nachrichten, der LoRa-Verbindungsverlust-Alarm). Abschalten kannst du sie in den System-Benachrichtigungseinstellungen.",
  "Brak powiadomień": "Keine Benachrichtigungen",
  // ── 1.5.42: plugin Raport łącza ──────────────────────────────
  "Raport łącza": "Verbindungsbericht",
  "Jakość łącza w przeglądarce (beta)": "Verbindungsqualität im Browser (Beta)",
  "Łącze": "Verbindung",
  "Okres": "Zeitraum",
  "ostatnie %s dni": "letzte %s Tage",
  "Przerwy w dostępie do internetu": "Internetausfälle",
  "Łączny czas bez internetu": "Gesamtzeit ohne Internet",
  "Najdłuższa przerwa": "Längster Ausfall",
  "Pomiar niezależny, 24/7, stempel czasu NTP":
      "Unabhängige Messung, 24/7, NTP-Zeitstempel",
  "%s dni": "%s Tage",
  "Twój internet (wina dostawcy)": "Dein Internet (Schuld des Anbieters)",
  "przerw": "Ausfälle",
  "bez internetu": "ohne Internet",
  "najdłuższa": "längster",
  "Pozostałe %s przerw to chwilowe prace po stronie SENSMOS — nie liczą się do raportu.":
      "Die übrigen %s Unterbrechungen waren kurze SENSMOS-Wartungen — sie zählen nicht zum Bericht.",
  "Raport skopiowany — wklej go do reklamacji":
      "Bericht kopiert — füge ihn in deine Beschwerde ein",
  "Kopiuj raport": "Bericht kopieren",
  "Brak zaników w tym okresie — łącze działało bez przerw. 🎉":
      "Keine Ausfälle in diesem Zeitraum — die Verbindung lief ohne Unterbrechung. 🎉",
  "internet nie działał (wina dostawcy)":
      "Internet war down (Schuld des Anbieters)",
  "serwis SENSMOS — nie liczy się do raportu":
      "SENSMOS-Wartung — zählt nicht zum Bericht",
  // ── 1.5.43: plugin Panel LAN ─────────────────────────────────
  "Panel LAN": "LAN-Panel",
  "HTTP w LAN": "HTTP im LAN",
  "Urządzenie %s zamknęło połączenie bez odpowiedzi. Sprawdź adres IP i port oraz czy urządzenie działa po zwykłym HTTP (HTTPS przez tunel nie działa).": "Das Gerät %s hat die Verbindung ohne Antwort geschlossen. Prüfe IP-Adresse und Port und ob das Gerät normales HTTP spricht (HTTPS funktioniert nicht über den Tunnel).",
  "Nie udało się połączyć z %s przez tunel.": "Verbindung zu %s über den Tunnel fehlgeschlagen.",
  "Dodaj panel": "Panel hinzufügen",
  "Edytuj panel": "Panel bearbeiten",
  "Nazwa": "Name",
  "Adres w LAN": "LAN-Adresse",
  "Tylko HTTP. Ciężkie panele (UniFi, HA) nie zadziałają — tunel jest wolny.":
      "Nur HTTP. Schwere Panels (UniFi, HA) funktionieren nicht — der Tunnel ist langsam.",
  "Dodaj panele WWW z sieci noda (router, drukarka, Pi-hole…) — otworzysz je stąd z dowolnego miejsca, przez tunel.":
      "Füge Web-Panels aus dem Netzwerk des Nodes hinzu (Router, Drucker, Pi-hole…) — du öffnest sie von überall, durch den Tunnel.",
  "Otwieram tunel do noda…": "Öffne den Tunnel zum Node…",
  "Podaj adres w LAN": "Gib die LAN-Adresse ein",
  "LoRa awaryjne — słyszany radiem": "LoRa-Notfall — per Funk gehört",
  "LoRa awaryjne — bez internetu, słyszany %s temu przez %s":
      "LoRa-Notfall — kein Internet, vor %s gehört von %s",
  // ── Panel Emergency (model v2) ──
  "Panel Emergency": "Emergency-Panel",
  "Panel Emergency — encje i komenda": "Emergency-Panel — Entitäten & Befehl",
  "Node bez internetu — nadaje przez LoRa": "Node offline — sendet über LoRa",
  "Node ma łączność z serwerem (WS)": "Node ist mit dem Server verbunden (WS)",
  "Ostatnia ramka %s temu · usłyszał %s":
      "Letzter Frame vor %s · gehört von %s",
  "Brak ramek emergency — czekam na pierwszy beacon":
      "Noch keine Notfall-Frames — warte auf den ersten Beacon",
  "Ostatni kontakt WS: %s temu": "Letzter WS-Kontakt: vor %s",
  "Encje awaryjne": "Notfall-Entitäten",
  "Nie wybrano encji awaryjnych (Ustawienia noda → LoRa awaryjne)":
      "Keine Notfall-Entitäten gewählt (Node-Einstellungen → Notfall-LoRa)",
  "odebrano %s temu": "empfangen vor %s",
  "Komenda do noda": "Befehl an den Node",
  "Max 8 znaków. Node przekaże ją do inboxu, MQTT/HA i webhooka (jeśli ustawiony).":
      "Max. 8 Zeichen. Der Node leitet ihn an Inbox, MQTT/HA und den Webhook (falls gesetzt) weiter.",
  "Webhook przy komendzie (opcjonalny)": "Webhook bei Befehl (optional)",
  "Gdy node odbierze komendę przez LoRa, wyśle POST na ten adres w Twojej sieci (np. UniFi Protect). Komenda trafia też do inboxu i MQTT/HA.":
      "Wenn der Node einen Befehl über LoRa empfängt, sendet er einen POST an diese Adresse in deinem Netzwerk (z. B. UniFi Protect). Der Befehl geht auch an Inbox und MQTT/HA.",
  "Wyślij przez LoRa": "Über LoRa senden",
  "Komenda w kolejce — poleci przez najbliższy przekaźnik":
      "Befehl in der Warteschlange — geht über das nächste Relais raus",
  "Historia komend": "Befehlsverlauf",
  "ODEBRANA przez node": "Vom Node EMPFANGEN",
  "wysłana": "gesendet",
  "nieudana": "fehlgeschlagen",
  "w kolejce": "in Warteschlange",
  "Wpisz komendę: 1-8 znaków ASCII, bez spacji":
      "Befehl eingeben: 1-8 ASCII-Zeichen, ohne Leerzeichen",
  "Złe hasło": "Falsches Passwort",
  "%s temu": "vor %s",
  "Tryb LoRa uzbraja się ~2 min po padzie; ramka leci co ~4 min":
      "Der LoRa-Modus aktiviert sich ~2 Min. nach dem Ausfall; ein Frame geht alle ~4 Min. raus",
  "Komenda LoRa jest dostępna, gdy node straci łączność z serwerem":
      "Der LoRa-Befehl ist verfügbar, wenn der Node die Serververbindung verliert",
  "LoRa awaryjne — ostatni epizod %s temu":
      "LoRa-Notfall — letzte Episode vor %s",
  "Limit komend wyczerpany — spróbuj za ~%s min":
      "Befehlslimit erreicht — versuch es in ~%s Min. erneut",
  "Komendy w tej godzinie: %s/%s — airtime LoRa jest wspólny":
      "Befehle in dieser Stunde: %s/%s — LoRa-Airtime wird geteilt",

  // ── 1.5.52: token ownera, lista celów SSH, widgety ──────────
  "Błędne hasło portfela.": "Falsches Wallet-Passwort.",
  "Pytamy ostatni raz: apka zapamięta osobny klucz dostępu do tuneli, więc portfel może zostać zamknięty.":
      "Wir fragen zum letzten Mal: Die App merkt sich einen separaten Tunnel-Zugriffsschlüssel, das Wallet kann also gesperrt bleiben.",
  "Nie udało się wydać tokenu dostępu.":
      "Zugriffstoken konnte nicht ausgestellt werden.",
  "Podaj adres w sieci noda.": "Gib eine Adresse im Netzwerk des Nodes ein.",
  "Nowe połączenie": "Neue Verbindung",
  "Edytuj połączenie": "Verbindung bearbeiten",
  "Maszyna w sieci noda — otworzysz ją stąd z dowolnego miejsca, przez tunel.":
      "Ein Rechner im Netzwerk des Nodes — von überall erreichbar, durch den Tunnel.",
  "Cel widgetu „Terminal\"": "Ziel des „Terminal“-Widgets",
  "Widget na pulpicie otworzy od razu to połączenie, bez pytania.":
      "Das Homescreen-Widget öffnet diese Verbindung sofort, ohne Nachfrage.",
  "Cel widgetu na pulpicie": "Ziel des Homescreen-Widgets",
  "Połączenie jednorazowe": "Einmalige Verbindung",
  "Podaj adres w LAN.": "Gib eine Adresse im LAN ein.",
  "Cel widgetu „Panel HA\"": "Ziel des „HA-Panel“-Widgets",
  "Widget na pulpicie otworzy od razu ten node, bez pytania.":
      "Das Homescreen-Widget öffnet diesen Node sofort, ohne Nachfrage.",
  "Wybierz node — plugin zostanie do niego podpięty.":
      "Wähle einen Node — das Plugin wird ihm hinzugefügt.",
  "Dodaj połączenie": "Verbindung hinzufügen",
  "Nazwa celu": "Name des Ziels",
  "Panel WWW w sieci noda — router, drukarka, Pi-hole. Otworzysz go stąd z dowolnego miejsca, przez tunel.":
      "Ein Web-Panel im Netzwerk des Nodes — Router, Drucker, Pi-hole. Von überall erreichbar, durch den Tunnel.",
  "Dodaj maszyny z sieci noda (serwer, NAS, Raspberry) — otworzysz je stąd z dowolnego miejsca, przez tunel.":
      "Füge Rechner aus dem Netzwerk des Nodes hinzu (Server, NAS, Raspberry) — von überall erreichbar, durch den Tunnel.",
  "Powiadomienia aktywne": "Benachrichtigungen sind an",
  "Nieaktywne — dotknij, aby włączyć": "Aus — zum Einschalten tippen",
  "Nie udało się włączyć powiadomień.":
      "Benachrichtigungen konnten nicht aktiviert werden.",
  "Nowy PIN musi mieć co najmniej 4 znaki.":
      "Die neue PIN muss mindestens 4 Zeichen haben.",
  "Zły obecny PIN. Jeśli zmieniałeś go z innego telefonu, wpisz tamten; po przeflashowaniu noda PIN wraca do 123456.":
      "Falsche aktuelle PIN. Wenn du sie von einem anderen Telefon geändert hast, gib diese ein; nach einem Neu-Flash des Nodes ist die PIN wieder 123456.",
  "Za dużo prób — node blokuje zmianę na 30 sekund.":
      "Zu viele Versuche — der Node sperrt die Änderung für 30 Sekunden.",
  "Node odrzucił zmianę (HTTP %s).":
      "Der Node hat die Änderung abgelehnt (HTTP %s).",
  "Nie widzę noda pod %s — połącz telefon z tą samą siecią WiFi.":
      "Keine Antwort von %s — verbinde das Telefon mit demselben WLAN.",
  "PIN chroni lokalne API noda: ustawienia, skrypty, MQTT i tryb serwisowy. Zmiana działa tylko w sieci noda.":
      "Die PIN schützt die lokale API des Nodes: Einstellungen, Skripte, MQTT und Servicemodus. Ändern geht nur im Netzwerk des Nodes.",
  "Obecny PIN": "Aktuelle PIN",
  "Nowy PIN (min. 4 znaki)": "Neue PIN (mindestens 4 Zeichen)",
  "Po zmianie inne telefony z tym nodem zachowają stary PIN — trzeba go tam poprawić w tym samym miejscu.":
      "Nach der Änderung behalten andere Telefone mit diesem Node die alte PIN — dort an derselben Stelle korrigieren.",
  "Node ma za stare oprogramowanie — zaktualizuj je.":
      "Die Firmware des Nodes ist zu alt — bitte aktualisiere sie.",
  "Node ma za stare oprogramowanie (%s) — zaktualizuj je do 1.01 lub nowszego.":
      "Die Firmware des Nodes ist zu alt (%s) — aktualisiere sie auf 1.01 oder neuer.",
  "Ramka odrzucona — zerwane szyfrowanie tunelu.":
      "Frame abgelehnt — Entschlüsselung im Tunnel fehlgeschlagen.",
  "Zapisuję PIN…": "PIN wird gespeichert…",
  "Ustaw nowy PIN": "Neue PIN setzen",
  "gdy PIN się rozjechał albo go nie pamiętasz":
      "wenn die PIN auseinandergelaufen ist oder du sie nicht mehr weißt",
  "Nowy PIN": "Neue PIN",
  "Połączenie serwisowe jest już autoryzowane — starego PIN-u nie trzeba znać.":
      "Die Serviceverbindung ist bereits autorisiert — die alte PIN musst du nicht kennen.",
  "PIN ustawiony. Inne telefony z tym nodem trzeba poprawić osobno.":
      "PIN gesetzt. Andere Telefone mit diesem Node musst du separat korrigieren.",
  "Ustawiam PIN na nodzie...": "PIN wird auf dem Node gesetzt...",
  "Bez PIN-u sprzed zmiany nie odczytam kopii portfela z noda.":
      "Ohne die PIN von vor der Änderung kann ich die Wallet-Kopie vom Node nicht lesen.",
  "PIN sprzed zmiany": "PIN von vor der Änderung",
  "Kopia portfela na nodzie jest zaszyfrowana PIN-em, który obowiązywał w chwili jej zapisu. Podaj tamten PIN — nowy jest już ustawiony i zostaje.":
      "Die Wallet-Kopie auf dem Node ist mit der PIN verschlüsselt, die beim Speichern galt. Gib diese PIN ein — die neue ist bereits gesetzt und bleibt.",
  "Poprzedni PIN": "Vorherige PIN",
  "Pomiń": "Überspringen",
  "Odczytaj": "Auslesen",
  "Wiadomość": "Nachricht",
  "Zwiń do paska": "In die Leiste einklappen",

  // ── 1.5.57: Store (Dysk) ──────────────────────────────
  "Zmniejsz o 1 GB (−%s GALU/dobę)": "Um 1 GB verkleinern (−%s GALU/Tag)",
  "Zmniejszam…": "Verkleinere…",
  "Wykupić pakiet %s GB za %s GALU na dobę?":
      "%s-GB-Paket für %s GALU pro Tag kaufen?",
  "Opłata nalicza się za każdą dobę, także przy pustym pakiecie. Pakiet zamkniesz w każdej chwili.":
      "Berechnet wird jeder Tag, auch bei leerem Paket. Du kannst es jederzeit schließen.",
  "Zamykam pakiet…": "Paket wird geschlossen…",
  "Zamknij pakiet": "Paket schließen",
  "Zamknąć pakiet?": "Paket schließen?",
  "Usunie %s plików u sprzedawców. Opłaty kończą się z tą dobą, ponowny zakup zaczyna od zera.":
      "Löscht %s Dateien bei den Anbietern. Die Gebühren enden mit heute; ein Neukauf beginnt von vorn.",
  "Pakiet zamknięty": "Paket geschlossen",
  "Dodatki": "Erweiterungen",
  "Brama LoRa": "LoRa-Gateway",
  "meldunków: %s": "Meldungen: %s",
  "od %s": "seit %s",
  "offline": "offline",
  "oferowane %s GB · zajęte %s GB": "angeboten %s GB · %s GB belegt",
  "kopii u Ciebie: %s · dowody 7 dni: %s ✓ %s ✗":
      "Kopien bei dir: %s · Beweise 7 Tage: %s ✓ %s ✗",
  "otrzymane 7 dni: %s · łącznie: %s GALU":
      "Erhalten 7 Tage: %s · gesamt: %s GALU",
  "Odłączyć %s?": "%s trennen?",
  "Token przystawki zostanie odebrany, agent natychmiast traci dostęp.":
      "Der Token der Erweiterung wird entzogen; der Agent verliert sofort den Zugriff.",
  "Odłącz": "Trennen",
  "Odłączono": "Getrennt",
  "Miejsce na pliki u innych właścicieli nodów, szyfrowane w telefonie.":
      "Platz für deine Dateien bei anderen Node-Besitzern, auf dem Telefon verschlüsselt.",
  "Kup miejsce": "Speicher kaufen",
  "plików: %s · %s GALU na dobę": "Dateien: %s · %s GALU pro Tag",
  "Zaległość: %s dni — wysyłki wstrzymane, doładuj GALU":
      "Rückstand: %s Tage — Uploads pausiert, GALU aufladen",
  "Ukryj kartę": "Karte ausblenden",
  "Karta ukryta — włączysz ją w Ustawieniach":
      "Karte ausgeblendet — in den Einstellungen wieder einschalten",
  "Storage na ekranie nodów": "Storage auf dem Node-Bildschirm",
  "karta pakietu pod listą nodów": "Paketkarte unter der Node-Liste",
  "Obiekt bez klucza (wysyłka testowa) — nie da się odszyfrować":
      "Objekt ohne Schlüssel (Test-Upload) — nicht entschlüsselbar",
  "Dysk": "Speicher",
  "Miejsce w sieci": "Platz im Netzwerk",
  "Sprzedawców online: %s": "Anbieter online: %s",
  "Wolnych pakietów: %s": "Freie Pakete: %s",
  "Tryb testowy": "Testmodus",
  "Wykup pakiet %s GB (%s GALU/dobę)": "%s-GB-Paket kaufen (%s GALU/Tag)",
  "Brak wolnego miejsca — wróć później":
      "Kein freier Platz — später wiederkommen",
  "Pakiet %s GB · zajęte %s GB": "Paket %s GB · %s GB belegt",
  "%s GALU na dobę · kopii: %s": "%s GALU pro Tag · Kopien: %s",
  "Dokup 1 GB (+%s GALU/dobę)": "1 GB dazukaufen (+%s GALU/Tag)",
  "Dodaj plik": "Datei hinzufügen",
  "Brak plików": "Noch keine Dateien",
  "kopii: %s": "Kopien: %s",
  "Wykupuję pakiet…": "Paket wird gekauft…",
  "Dokupuję…": "Platz wird dazugekauft…",
  "Szyfrowanie…": "Verschlüsselung…",
  "Test odtworzenia": "Wiederherstellung testen",
  "Cotygodniowy test odtworzenia": "Wöchentlicher Wiederherstellungstest",
  "Pobiera jeden losowy plik teraz i co 7 dni, gdy Dysk jest otwarty.": "Lädt jetzt und alle 7 Tage eine zufällige Datei herunter, wenn Store geöffnet ist.",
  "Testuję odtworzenie…": "Teste die Wiederherstellung…",
  "Test odtworzenia OK": "Wiederherstellungstest OK",
  "Pobieranie nie powiodło się. Nod nieznany.": "Download fehlgeschlagen. Knoten unbekannt.",
  "Błąd pobierania. Nody uczestniczące w próbie · %s": "Download fehlgeschlagen. Beteiligte Knoten · %s",
  "Nody pakietu · %s": "Knoten im Paket · %s",
  "Błąd integralności pliku": "Integritätsprüfung fehlgeschlagen",
  "Nie udało się wykonać testu odtworzenia.": "Der Wiederherstellungstest konnte nicht ausgeführt werden.",
  "Nie udało się zapisać ustawień testu.": "Die Testeinstellungen konnten nicht gespeichert werden.",
  "Pobieranie…": "Herunterladen…",
  "Odszyfrowywanie…": "Entschlüsselung…",
  "Pobrano: %s": "Gespeichert: %s",
  "Plik jest pusty": "Die Datei ist leer",
  "Za duży plik do pobrania na telefon (limit %s MB)":
      "Zu groß zum Herunterladen aufs Telefon (Limit %s MB)",
  "Usunąć %s?": "%s löschen?",
  "Portfel wymagany": "Wallet erforderlich",

  // ── dopisane 2026-09-09: brakowało tłumaczeń, obcojęzyczny user widział polski tekst ──
  "%s GB · %s GALU na dobę": "%s GB · %s GALU pro Tag",
  "Do wyboru teraz: %s GB": "Jetzt verfügbar: %s GB",
  "LoRa": "LoRa",
  "OK": "OK",
  "Sprzedawców gotowych: %s · wolne w sieci: %s GB":
      "Bereite Anbieter: %s · frei im Netz: %s GB",
  "Twoje pliki szyfruje telefon kluczem z portfela. Sprzedawcy trzymają szyfrogram w %s kopiach u różnych właścicieli i nie mogą go odczytać.":
      "Dein Telefon verschlüsselt die Dateien mit einem Schlüssel aus deinem Wallet. Anbieter halten den Geheimtext in %s Kopien bei verschiedenen Besitzern und können ihn nicht lesen.",
  "Wykup %s GB": "%s GB kaufen",
  "Zobacz, ile miejsca ma sieć": "Sieh, wie viel Platz das Netz hat",
  // ── archiwum pomiarów 2026-09-09 ──
  "Archiwum pomiarów": "Messarchiv",
  "Pomiary z Twoich nodów kasujemy po 48 godzinach. Włącz, a raz na dobę wylądują w tym pakiecie — zaszyfrowane Twoim kluczem, więc my ich nie odczytamy. Rok historii jednego noda to kilka MB.":
      "Messwerte deiner Nodes löschen wir nach 48 Stunden. Schalte das ein, und einmal täglich landen sie in diesem Paket — mit deinem Schlüssel verschlüsselt, wir können sie also nicht lesen. Ein Jahr Historie eines Nodes sind wenige MB.",
  "Wstrzymane: %s — przestaw przełącznik, żeby wznowić.":
      "Angehalten: %s — Schalter umlegen, um fortzufahren.",
  "Ostatnia zapisana doba: %s": "Zuletzt archivierter Tag: %s",
  "Pierwsza paczka pojawi się po najbliższej pełnej dobie.":
      "Das erste Paket erscheint nach dem nächsten vollen Tag.",
  "Włączam archiwum…": "Archiv wird eingeschaltet…",
  "Wyłączam archiwum…": "Archiv wird ausgeschaltet…",
  // ── konto bez noda 2026-09-09 ──
  "Chcę tylko miejsce na pliki": "Ich will nur Platz für Dateien",
  "Zakładamy portfel, node nie jest potrzebny.":
      "Wir legen ein Wallet an; ein Node ist nicht nötig.",
  "Portfel gotowy: %s. Zapisz klucz (Portfel → Klucz prywatny) — bez noda to jedyna kopia.":
      "Wallet bereit: %s. Sichere den Schlüssel (Wallet → Privater Schlüssel) — ohne Node ist das die einzige Kopie.",
  "albo bez własnego sprzętu": "oder ganz ohne eigene Hardware",
  "GALU dostaniesz od kogoś, kto ma nody, albo wpłacisz je w portfelu.":
      "GALU bekommst du von jemandem mit Nodes, oder du zahlst es in dein Wallet ein.",
  // ── obietnice na ekranie powitalnym 2026-09-09 ──
  "Twoja domowa sieć z dowolnego miejsca — bez VPN-u":
      "Dein Heimnetz von überall — ohne VPN",
  "Home Assistant bez abonamentu": "Home Assistant ohne Abo",
  "LoRa działa, gdy internet nie działa":
      "LoRa funktioniert, wenn das Internet ausfällt",
  "Zaszyfrowane miejsce na pliki u innych":
      "Verschlüsselter Platz für Dateien bei anderen",
  "Zatrzymaj": "Stoppen",
  "Księgowanie odbioru…": "Abholung wird gebucht…",
  "Wysłano: %s": "Gesendet: %s",
  "bezpośrednio": "direkt",
  "przez serwer": "über den Server",
  "Dostępna nowsza wersja: sensmos-store.py":
      "Neuere Version verfügbar: sensmos-store.py",
  "Nie udało się sprawdzić stanu pakietu": "Paketstatus nicht abrufbar",
  "To nie znaczy, że coś zginęło — Twoje pliki leżą u sprzedawców niezależnie od tego połączenia. Spróbuj za chwilę.":
      "Das heißt nicht, dass etwas verloren ist — deine Dateien liegen unabhängig von dieser Verbindung auf den Platten der Anbieter. Versuch es gleich noch einmal.",
  "Sprawdzam…": "Prüfe…",
  "Sparowane urządzenia": "Gekoppelte Geräte",
  "komputery i Home Assistant z dostępem do konta": "Computer und Home Assistant mit Zugang zu diesem Konto",
  "Sparuj urządzenie": "Gerät koppeln",
  "to urządzenie": "dieses Gerät",
  "Dostęp znika natychmiast. Jeśli to token tego telefonu, powiadomienia i tunele odłączą się do czasu ponownego zalogowania.":
      "Der Zugang endet sofort. Ist das der Token dieses Telefons, fallen Benachrichtigungen und Tunnel aus, bis es sich neu anmeldet.",
  "Urządzenie sparowane z kontem wchodzi tokenem, nie portfelem. Portfel zostaje w telefonie i nigdy go nie opuszcza.":
      "Ein gekoppeltes Gerät kommt mit einem Token hinein, nicht mit dem Wallet. Das Wallet bleibt auf diesem Telefon und verlässt es nie.",
  "Nic jeszcze nie sparowano.": "Noch nichts gekoppelt.",
  "bez nazwy": "ohne Namen",
  "ostatnio: %s": "zuletzt: %s",
  "Urządzenie, które parujesz (np. komputer albo Home Assistant), pokaże kod. Wpisz go tutaj — albo zeskanuj, jeśli widać kod QR.":
      "Das Gerät, das du koppelst (z. B. ein Computer oder Home Assistant), zeigt einen Code an. Tippe ihn hier ein — oder scanne ihn, falls ein QR-Code angezeigt wird.",
  "Kod z urządzenia": "Code vom Gerät",
  "Zeskanuj": "Scannen",
  "Zeskanuj kod": "Code scannen",
  "Sprawdź kod": "Code prüfen",
  "„%s\" prosi o dostęp do konta": "„%s“ bittet um Zugang zum Konto",
  "Zaznacz, co temu urządzeniu wolno. Możesz to odebrać w każdej chwili.":
      "Kreuze an, was dieses Gerät darf. Du kannst es jederzeit zurücknehmen.",
  "Może czytać pliki": "Darf Dateien lesen",
  "Bez tego urządzenie wyśle pliki i zobaczy listę, ale nie otworzy żadnego. Odłączenie odbiera dostęp do konta, ale NIE odbiera klucza, który już dostało.":
      "Ohne das kann das Gerät hochladen und die Liste sehen, aber nichts öffnen. Das Entkoppeln nimmt den Kontozugang zurück, NICHT jedoch den bereits übergebenen Schlüssel.",
  "Szukam…": "Suche…",
  "Paruję…": "Koppeln…",
  "Włącz lokalizację w telefonie": "Schalte die Standortbestimmung am Telefon ein",
  "Pozycja jest za daleko od miejsca, z którego łączy się brama (%s). Brama jest sparowana, ale bez pozycji nie otrzymuje przydziału.": "Die Position ist zu weit von dem Ort entfernt, von dem aus sich das Gateway verbindet (%s). Das Gateway ist gekoppelt, erhält aber ohne Position keine Zuteilung.",
  "Pozycja jest w innym kraju niż łącze bramy. Brama jest sparowana, ale bez pozycji nie otrzymuje przydziału.": "Die Position liegt in einem anderen Land als der Anschluss des Gateways. Das Gateway ist gekoppelt, erhält aber ohne Position keine Zuteilung.",
  "Nie udało się ustawić pozycji (%s).": "Position konnte nicht gesetzt werden (%s).",
  "EUI bramy to 16 znaków szesnastkowych": "Die Gateway-EUI besteht aus 16 Hexadezimalzeichen",
  "Podaj pozycję bramy": "Gib die Position des Gateways an",
  "Brama nie wysyła teraz danych do sensmos.com:1700. Dopisz ten adres w forwarderze bramy i spróbuj za minutę.": "Das Gateway sendet gerade nicht an sensmos.com:1700. Trage diese Adresse im Forwarder des Gateways ein und versuche es in einer Minute erneut.",
  "Ta brama jest już sparowana z innym portfelem.": "Dieses Gateway ist bereits mit einem anderen Wallet gekoppelt.",
  "Brama sparowana": "Gateway gekoppelt",
  "Brama LoRaWAN": "LoRaWAN-Gateway",
  "Dodaj bramę LoRaWAN": "LoRaWAN-Gateway hinzufügen",
  "W panelu bramy (packet forwarder → dodatkowy serwer) dopisz serwer sensmos.com:1700. Gdy brama zacznie do nas wysyłać, wpisz tu jej EUI. Brama słyszy nody Sensmos, nadaje beacon i otrzymuje przydział jak node.": "Trage im Panel des Gateways (Packet Forwarder → zusätzlicher Server) den Server sensmos.com:1700 ein. Sobald das Gateway an uns sendet, gib hier seine EUI ein. Das Gateway hört Sensmos-Nodes, sendet einen Beacon und erhält eine Zuteilung wie ein Node.",
  "EUI bramy": "Gateway-EUI",
  "Nazwa (opcjonalnie)": "Name (optional)",
  "np. brama na dachu": "z. B. Gateway auf dem Dach",
  "Szerokość": "Breitengrad",
  "Długość": "Längengrad",
  "Jestem przy bramie — użyj pozycji telefonu": "Ich bin beim Gateway — Position des Telefons verwenden",
  "Pozycja musi zgadzać się z krajem i okolicą, z której łączy się brama.": "Die Position muss zu Land und Gegend passen, aus der sich das Gateway verbindet.",
  "Sparuj z portfelem": "Mit dem Wallet koppeln",
  "Bez pozycji — brama nie otrzymuje przydziału. Ustaw pozycję.": "Keine Position — das Gateway erhält keine Zuteilung. Lege die Position fest.",
  "Nazwa i pozycja": "Name und Position",
  "Odepnij bramę": "Gateway entkoppeln",
  "Dodaj bramę LoRaWAN (np. RAK, Dragino)": "LoRaWAN-Gateway hinzufügen (z. B. RAK, Dragino)",
  "Nowa pozycja odrzucona — zostaje poprzednia, brama dalej otrzymuje przydział.": "Neue Position abgelehnt — die bisherige bleibt, das Gateway erhält weiter seine Zuteilung.",
  "Wpisana pozycja jest za daleko od miejsca, z którego łączy się brama (%s). Przyjęliśmy przybliżoną pozycję z łącza.": "Die eingegebene Position ist zu weit von dem Ort entfernt, von dem aus sich das Gateway verbindet (%s). Wir haben eine ungefähre Position aus seinem Anschluss übernommen.",
  "Wpisana pozycja jest w innym kraju niż łącze bramy. Przyjęliśmy przybliżoną pozycję z łącza.": "Die eingegebene Position liegt in einem anderen Land als der Anschluss des Gateways. Wir haben eine ungefähre Position aus seinem Anschluss übernommen.",
  "Podaj obie współrzędne albo zostaw obie puste": "Gib beide Koordinaten an oder lass beide leer",
  "Pozycja jest opcjonalna — bez niej bierzemy przybliżoną z łącza bramy. Wpisana musi zgadzać się z krajem i okolicą łącza.": "Die Position ist optional — ohne sie nehmen wir eine ungefähre aus dem Anschluss des Gateways. Eine eingegebene Position muss zu Land und Gegend dieses Anschlusses passen.",
  "Pozycja: wpisana": "Position: eingegeben",
  "Pozycja: przybliżona z łącza bramy": "Position: ungefähr, aus dem Anschluss des Gateways",
  "Bez pozycji — brama nie otrzymuje przydziału.": "Keine Position — das Gateway erhält keine Zuteilung.",
  "Słyszy nodów: %s · słyszą ją: %s (24 h)": "Hört Nodes: %s · gehört von: %s (24 h)",
  "Ramki Sensmos (24 h): %s": "Sensmos-Frames (24 h): %s",
  "Beacon: jeszcze nie nadany": "Beacon: noch nicht gesendet",
  "Beacon: przed chwilą": "Beacon: gerade eben",
  "Beacon: %s temu": "Beacon: vor %s",
  "brama odrzuciła (%s)": "vom Gateway abgelehnt (%s)",
  "Otrzymane: %s GALU": "Erhalten: %s GALU",
  "Odpiąć bramę?": "Gateway entkoppeln?",
  "Brama %s zniknie z Twojego portfela i przestanie otrzymywać przydział. Możesz ją później sparować ponownie po EUI. Otrzymane GALU zostają w portfelu.": "Gateway %s wird aus deinem Wallet entfernt und erhält keine Zuteilung mehr. Du kannst es später über seine EUI erneut koppeln. Bereits erhaltene GALU bleiben in deinem Wallet.",
  "Brama odpięta": "Gateway entkoppelt",
  "Zapisano": "Gespeichert",
  "Zegar telefonu odbiega o ponad godzinę — włącz automatyczny czas i spróbuj ponownie.": "Die Uhr deines Telefons weicht um mehr als eine Stunde ab — schalte die automatische Uhrzeit ein und versuche es erneut.",
  "Nie udało się sparować bramy (%s).": "Gateway konnte nicht gekoppelt werden (%s).",
  // ── Urządzenie LoRa (komunikator) — parowanie z portfelem (1.5.81) ──
  "Dodaj urządzenie LoRa (komunikator)": "LoRa-Gerät hinzufügen (Kommunikator)",
  "Dodaj urządzenie LoRa": "LoRa-Gerät hinzufügen",
  "Szukam urządzeń w sieci…": "Suche Geräte im Netzwerk…",
  "Połącz telefon z tą samą siecią WiFi co urządzenie.": "Verbinde dein Telefon mit demselben WLAN wie das Gerät.",
  "Nie znaleziono urządzenia w tej sieci. Sprawdź, czy urządzenie jest podłączone do Twojego WiFi (pierwsze uruchomienie: sieć SENSMOS-…, hasło 12345678).": "Kein Gerät in diesem Netzwerk gefunden. Prüfe, ob das Gerät mit deinem WLAN verbunden ist (erster Start: Netzwerk SENSMOS-…, Passwort 12345678).",
  "Szukaj ponownie": "Erneut suchen",
  "Komunikator": "Kommunikator",
  "Urządzenie w sieci nie odpowiada. Spróbuj ponownie.": "Das Gerät im Netzwerk antwortet nicht. Versuche es erneut.",
  "Urządzenie potwierdza parowanie przez radio…": "Das Gerät bestätigt die Kopplung per Funk…",
  "ID urządzenia to 8 znaków szesnastkowych": "Die Geräte-ID besteht aus 8 Hexadezimalzeichen",
  "Urządzenie sparowane": "Gerät gekoppelt",
  "Nie dotarło potwierdzenie z urządzenia. Sprawdź, czy jest w zasięgu noda lub bramy Sensmos, i spróbuj ponownie.": "Vom Gerät kam keine Bestätigung. Prüfe, ob es in Reichweite eines Sensmos-Nodes oder -Gateways ist, und versuche es erneut.",
  "Serwer jeszcze nie słyszał tego urządzenia. Włącz je w zasięgu noda lub bramy Sensmos i spróbuj za minutę.": "Der Server hat dieses Gerät noch nicht gehört. Schalte es in Reichweite eines Sensmos-Nodes oder -Gateways ein und versuche es in einer Minute erneut.",
  "To urządzenie jest sparowane z innym portfelem.": "Dieses Gerät ist mit einer anderen Wallet gekoppelt.",
  "Ktoś właśnie paruje to urządzenie. Spróbuj za 3 minuty.": "Jemand koppelt dieses Gerät gerade. Versuche es in 3 Minuten erneut.",
  "Nie udało się sparować (%s).": "Koppeln fehlgeschlagen (%s).",
  // ── Urządzenie LoRa (komunikator) — wiadomości z telefonu (1.5.82) ──
  "Urządzenia LoRa": "LoRa-Geräte",
  "Urządzenie LoRa": "LoRa-Gerät",
  "słyszą: %s": "gehört von: %s",
  "nikt w ostatnich 6 h": "niemand in den letzten 6 h",
  "Wiadomość idzie przez bramę Sensmos, która słyszy urządzenie. Wiadomości z urządzenia przychodzą jako powiadomienia (dzwonek).": "Die Nachricht geht über ein Sensmos-Gateway, das das Gerät hört. Nachrichten vom Gerät kommen als Benachrichtigungen an (Glocke).",
  "Wiadomość do urządzenia": "Nachricht an das Gerät",
  "wysłano radiem": "per Funk gesendet",
  "doręczono ✓": "zugestellt ✓",
  "nie doręczono": "nicht zugestellt",
  "Wiadomość jest pusta, dłuższa niż 100 bajtów albo zawiera niedozwolone znaki.": "Die Nachricht ist leer, länger als 100 Bytes oder enthält unzulässige Zeichen.",
  "To urządzenie nie jest sparowane z Twoim portfelem.": "Dieses Gerät ist nicht mit deinem Wallet gekoppelt.",
  "Nie udało się wysłać wiadomości (%s).": "Nachricht konnte nicht gesendet werden (%s).",
  // ── Komunikator przez BLE — zakładka „Komunikator” (1.5.83) ──
  "Komunikator łączy się z telefonem przez Bluetooth. Telefon jest ekranem i klawiaturą, a komunikator wysyła i odbiera wiadomości radiem.": "Der Kommunikator verbindet sich per Bluetooth mit deinem Telefon. Das Telefon ist Bildschirm und Tastatur, der Kommunikator sendet und empfängt Nachrichten per Funk.",
  "Dodaj swój komunikator": "Füge deinen Kommunikator hinzu",
  "Dodaj komunikator": "Kommunikator hinzufügen",
  "Moje komunikatory przez internet": "Meine Kommunikatoren über das Internet",
  "Wiadomości": "Nachrichten",
  "Urządzenie": "Gerät",
  "Połączono": "Verbunden",
  "Łączę z komunikatorem…": "Verbinde mit dem Kommunikator…",
  "Brak połączenia — łączę ponownie…": "Keine Verbindung — verbinde erneut…",
  "Łączę z %s…": "Verbinde mit %s…",
  "Telefon poprosi o PIN — znajdziesz go na ekranie komunikatora (domyślnie 123456).": "Das Telefon fragt nach einer PIN — du findest sie auf dem Display des Kommunikators (Standard 123456).",
  "Brak komunikatorów w pobliżu. Włącz komunikator i trzymaj go blisko telefonu.": "Keine Kommunikatoren in der Nähe. Schalte den Kommunikator ein und halte ihn nah ans Telefon.",
  "Nie udało się połączyć z komunikatorem. Sprawdź PIN i spróbuj ponownie.": "Verbindung zum Kommunikator fehlgeschlagen. Prüfe die PIN und versuche es erneut.",
  "Brak wiadomości. Wiadomość wysłana stąd idzie radiem na Twoje konto Sensmos (Home Assistant i powiadomienia).": "Keine Nachrichten. Eine Nachricht von hier geht per Funk an dein Sensmos-Konto (Home Assistant und Benachrichtigungen).",
  "Wiadomość do Twojego konta Sensmos": "Nachricht an dein Sensmos-Konto",
  "Brak pasma radiowego, spróbuj za chwilę": "Keine Funk-Sendezeit frei, versuche es gleich noch einmal",
  "Radio komunikatora nie działa.": "Das Funkmodul des Kommunikators funktioniert nicht.",
  "Komunikator nie odpowiada.": "Der Kommunikator antwortet nicht.",
  "Komunikator odrzucił polecenie (%s).": "Der Kommunikator hat den Befehl abgelehnt (%s).",
  "Radio działa": "Funk funktioniert",
  "Nadawanie w ostatniej godzinie: %s s z %s s": "Sendezeit in der letzten Stunde: %s s von %s s",
  "Komunikator ma domyślny PIN 123456 — zmień go, żeby nikt obcy się z nim nie połączył.": "Der Kommunikator hat die Standard-PIN 123456 — ändere sie, damit sich kein Fremder verbinden kann.",
  "Nazwa komunikatora": "Name des Kommunikators",
  "Nazwa może mieć najwyżej 10 znaków.": "Der Name darf höchstens 10 Zeichen haben.",
  "Widoczność": "Sichtbarkeit",
  "Wybierz, kto może Cię zobaczyć.": "Wähle, wer dich sehen kann.",
  "Ukryty": "Versteckt",
  "W pobliżu": "In der Nähe",
  "Na mapie": "Auf der Karte",
  "Nie ma Cię na mapie ani w „w pobliżu”. Sieć i tak przenosi Twoje wiadomości.": "Du bist weder auf der Karte noch unter „in der Nähe“. Das Netz überträgt deine Nachrichten trotzdem.",
  "Inne komunikatory słyszane przez te same bramy widzą Cię na liście „w pobliżu”.": "Andere Kommunikatoren, die von denselben Gateways gehört werden, sehen dich in der Liste „in der Nähe“.",
  "Kropka na publicznej mapie przy bramie, która Cię słyszy (przybliżona, bez GPS).": "Ein Punkt auf der öffentlichen Karte beim Gateway, das dich hört (ungefähr, ohne GPS).",
  "Bezpieczeństwo": "Sicherheit",
  "PIN, o który telefon pyta przy pierwszym połączeniu z komunikatorem.": "Die PIN, nach der ein Telefon bei der ersten Verbindung mit dem Kommunikator fragt.",
  "Nowy PIN Bluetooth (6 cyfr)": "Neue Bluetooth-PIN (6 Ziffern)",
  "PIN to dokładnie 6 cyfr.": "Die PIN besteht aus genau 6 Ziffern.",
  "PIN zmieniony. Inne telefony muszą wpisać nowy PIN.": "PIN geändert. Andere Telefone müssen die neue PIN eingeben.",
  "Przypisz do mojego portfela": "Meinem Wallet zuordnen",
  "Nieprzypisany": "Nicht zugeordnet",
  "Przypisany do Twojego portfela": "Deinem Wallet zugeordnet",
  "Przypisany do innego portfela (%s)": "Einem anderen Wallet zugeordnet (%s)",
  "Zapomnij komunikator": "Kommunikator vergessen",
  "Zapomnieć ten komunikator?": "Diesen Kommunikator vergessen?",
  "Zapomnij": "Vergessen",
  "Ten telefon nie jest już sparowany z komunikatorem. Zapomnij go i dodaj ponownie.": "Dieses Telefon ist nicht mehr mit dem Kommunikator gekoppelt. Vergiss ihn und füge ihn erneut hinzu.",
  // ── Komunikator: podłączenie bez PIN-u i okien, konto (1.5.84) ──
  "Bez PIN-u każdy telefon w zasięgu Bluetooth może się podłączyć.": "Ohne PIN kann sich jedes Telefon in Bluetooth-Reichweite verbinden.",
  "Dodaj do konta": "Zum Konto hinzufügen",
  "Dodano do konta": "Zum Konto hinzugefügt",
  "Komunikator potwierdza przez radio…": "Der Kommunikator bestätigt per Funk…",
  "Konto": "Konto",
  "Ktoś właśnie dodaje ten komunikator do konta. Spróbuj za 3 minuty.": "Jemand fügt diesen Kommunikator gerade einem Konto hinzu. Versuche es in 3 Minuten erneut.",
  "Na Twoim koncie": "Auf deinem Konto",
  "Na koncie": "Auf dem Konto",
  "Na pewno?": "Sicher?",
  "Na innym koncie (%s)": "Auf einem anderen Konto (%s)",
  "Nazwa zapisana": "Name gespeichert",
  "Nie dotarło potwierdzenie z komunikatora. Sprawdź, czy jest w zasięgu noda lub bramy Sensmos, i spróbuj ponownie.": "Vom Kommunikator kam keine Bestätigung. Prüfe, ob er in Reichweite eines Sensmos-Nodes oder -Gateways ist, und versuche es erneut.",
  "Nie jest na koncie. Działa i bez tego.": "Nicht auf einem Konto. Er funktioniert auch ohne.",
  "Nie udało się odpiąć (%s).": "Entfernen vom Konto fehlgeschlagen (%s).",
  "Nie udało się odpiąć — sprawdź internet.": "Entfernen vom Konto fehlgeschlagen — prüfe die Internetverbindung.",
  "Nie udało się dodać do konta (%s).": "Hinzufügen zum Konto fehlgeschlagen (%s).",
  "Nie udało się podłączyć komunikatora. Trzymaj go blisko telefonu i spróbuj ponownie.": "Der Kommunikator konnte nicht verbunden werden. Halte ihn nah am Telefon und versuche es erneut.",
  "Nowy PIN komunikatora": "Neue Kommunikator-PIN",
  "Odpięty od konta": "Vom Konto entfernt",
  "Odłącz komunikator": "Kommunikator trennen",
  "PIN": "PIN",
  "PIN komunikatora": "Kommunikator-PIN",
  "PIN usunięty": "PIN entfernt",
  "Podaj PIN komunikatora.": "Gib die PIN des Kommunikators ein.",
  "Podaj PIN ›": "PIN eingeben ›",
  "Podłącz": "Verbinden",
  "Podłączony": "Verbunden",
  "Stuknij jeszcze raz, żeby odłączyć": "Zum Trennen erneut tippen",
  "Stuknij jeszcze raz, żeby usunąć PIN": "Zum Entfernen der PIN erneut tippen",
  "Telefony, które nie znają PIN-u, poproszą o niego przy podłączeniu.": "Telefone, die die PIN nicht kennen, fragen beim Verbinden danach.",
  "Telefony, które nie znają PIN-u, poproszą o niego przy podłączeniu. Ten telefon zapamięta go sam.": "Telefone, die die PIN nicht kennen, fragen beim Verbinden danach. Dieses Telefon merkt sie sich selbst.",
  "Ten komunikator jest na innym koncie.": "Dieser Kommunikator ist auf einem anderen Konto.",
  "Ten komunikator ma PIN. Podaj go raz — telefon go zapamięta.": "Dieser Kommunikator hat eine PIN. Gib sie einmal ein — das Telefon merkt sie sich.",
  "Ustaw PIN": "PIN festlegen",
  "Usuń PIN": "PIN entfernen",
  "Za dużo prób. Spróbuj ponownie za minutę.": "Zu viele Versuche. Versuche es in einer Minute erneut.",
  "Zapisz PIN": "PIN speichern",
  "Zły PIN.": "Falsche PIN.",
  // ── Komunikator: W pobliżu (1.5.85) ──
  "%s min temu": "vor %s Min.",
  "%s h temu": "vor %s Std.",
  "Brama Sensmos": "Sensmos-Gateway",
  "Nod Sensmos": "Sensmos-Node",
  "Podłącz komunikator, żeby zobaczyć, kto jest w pobliżu.": "Verbinde den Kommunikator, um zu sehen, wer in der Nähe ist.",
  "Na razie nikogo. Komunikatory ogłaszają się co kilkanaście minut, bramy i nody co pół godziny.": "Noch niemand. Kommunikatoren melden sich etwa alle 15 Minuten, Gateways und Nodes jede halbe Stunde.",
  "Ogłoś się teraz": "Jetzt melden",
  // ── Komunikator: grupy (1.5.86) ──
  "Grupy": "Gruppen",
  "Grupa": "Gruppe",
  "odcisk": "Fingerabdruck",
  "w sieci": "im Netz",
  "czeka na potwierdzenie sieci": "wartet auf Bestätigung des Netzes",
  "Podłącz komunikator, żeby zobaczyć jego grupy.": "Verbinde den Kommunikator, um seine Gruppen zu sehen.",
  "Brak grup. Grupa to wspólny klucz: kto go ma, pisze i czyta. Klucz przekazujesz sam — domownikom, znajomym, na Discordzie.": "Keine Gruppen. Eine Gruppe ist ein gemeinsamer Schlüssel: Wer ihn hat, schreibt und liest. Den Schlüssel gibst du selbst weiter — an Familie, Freunde, auf Discord.",
  "Nowa grupa": "Neue Gruppe",
  "Masz już %s grup": "Du hast bereits %s Gruppen",
  "Klucz musi mieć co najmniej 8 znaków. Najlepiej wylosuj go.": "Der Schlüssel muss mindestens 8 Zeichen haben. Am besten generieren.",
  "Komunikator ma już 8 grup.": "Der Kommunikator hat bereits 8 Gruppen.",
  "Nazwa (widzisz ją tylko Ty)": "Name (nur du siehst ihn)",
  "Klucz grupy": "Gruppenschlüssel",
  "Wylosuj": "Generieren",
  "Kto ma ten sam klucz, jest w tej grupie — przekaż go sam (domownikom, znajomym, na Discordzie). Możesz też wkleić klucz, który ktoś Ci dał. Serwer Sensmos dostaje tylko odcisk klucza, nie klucz.": "Wer denselben Schlüssel hat, ist in dieser Gruppe — gib ihn selbst weiter (Familie, Freunde, Discord). Du kannst auch einen Schlüssel einfügen, den dir jemand gegeben hat. Der Sensmos-Server bekommt nur den Fingerabdruck, nicht den Schlüssel.",
  "Zapisz grupę": "Gruppe speichern",
  "Wiadomość do grupy": "Nachricht an die Gruppe",
  "Brak wiadomości. Wiadomość leci radiem do członków grupy w zasięgu i przez sieć do pozostałych.": "Keine Nachrichten. Eine Nachricht geht per Funk an Gruppenmitglieder in Reichweite und übers Netz an die übrigen.",
  // ── Komunikator: rozmowy i sposób wysyłania (1.5.87) ──
  "Rozmowy": "Unterhaltungen",
  "Twoje ID: %s": "Deine ID: %s",
  "Odblokuj portfel, żeby uruchomić rozmowy.": "Entsperre deine Wallet, um Unterhaltungen zu starten.",
  "Brak rozmów. Dodaj kontakt po jego ID albo z listy „W pobliżu”.": "Keine Unterhaltungen. Füge einen Kontakt über seine ID oder aus der Liste „In der Nähe“ hinzu.",
  "Dodaj kontakt": "Kontakt hinzufügen",
  "ID to 8 znaków: cyfry 0–9 i litery a–f.": "Eine ID hat 8 Zeichen: Ziffern 0–9 und Buchstaben a–f.",
  "Nie znaleziono. To ID musi być choć raz w sieci i mieć widoczność „W pobliżu” lub „Na mapie”.": "Nicht gefunden. Diese ID muss mindestens einmal im Netz gewesen sein und die Sichtbarkeit „In der Nähe“ oder „Auf der Karte“ haben.",
  "ID komunikatora": "Kommunikator-ID",
  "Znajdź": "Suchen",
  "Nazwa kontaktu": "Kontaktname",
  "Brak internetu i podłączonego komunikatora — wiadomość nie wyszła.": "Kein Internet und kein verbundener Kommunikator — die Nachricht wurde nicht gesendet.",
  "Brak wiadomości.": "Keine Nachrichten.",
  "Sposób wysyłania": "Sendeweg",
  "Automatycznie": "Automatisch",
  "Zawsze radiem": "Immer per Funk",
  "Wiadomości wychodzą tylko przez ten komunikator (radio).": "Nachrichten gehen nur über diesen Kommunikator (Funk) raus.",
  "Najpierw internet; bez internetu przez ten komunikator (radio).": "Zuerst Internet; ohne Internet über diesen Kommunikator (Funk).",
  "Kopiuj klucz grupy": "Gruppenschlüssel kopieren",
  // ── Komunikator: nazwy, W pobliżu, ekran startowy (1.5.88) ──
  "Chcę korzystać bez noda (tylko portfel)": "Ohne Node nutzen (nur Wallet)",
  "Moja nazwa": "Mein Name",
  "Ustaw swoją nazwę": "Lege deinen Namen fest",
  "Moja nazwa — widzą ją inni przy Twoich wiadomościach": "Mein Name — andere sehen ihn bei deinen Nachrichten",
  "Najwyżej 10 znaków. Inni widzą ją przy Twoich wiadomościach i na liście „W pobliżu”. Idzie też radiem, bez internetu.": "Höchstens 10 Zeichen. Andere sehen ihn bei deinen Nachrichten und in der Liste „In der Nähe“. Er geht auch per Funk, ohne Internet.",
  "Zmień nazwę": "Umbenennen",
  "Komunikator bez właściciela": "Kommunikator ohne Besitzer",
  // ── Komunikator: prawdziwe przyczyny niewysłania (1.5.89) ──
  "Serwer odrzucił wiadomość (%s).": "Der Server hat die Nachricht abgelehnt (%s).",
  "Ustawione „Zawsze radiem”, a komunikator nie jest podłączony — wiadomość nie wyszła.": "„Immer per Funk“ ist eingestellt, aber der Kommunikator ist nicht verbunden — die Nachricht wurde nicht gesendet.",
  "„Zawsze radiem” — komunikator nie jest podłączony.": "„Immer per Funk“ — der Kommunikator ist nicht verbunden.",
  "Nie ma już tego kontaktu.": "Diesen Kontakt gibt es nicht mehr.",
  "Nie ma już tej grupy.": "Diese Gruppe gibt es nicht mehr.",
  // ── Komunikator: wybór wyświetlacza (1.5.90) ──
  "Wyświetlacz": "Display",
  "Brak": "Keins",
  "OLED 0,96″ (Heltec V3)": "OLED 0,96″ (Heltec V3)",
  "Heltec Wireless Paper V1.0": "Heltec Wireless Paper V1.0",
  "Heltec Wireless Paper V1.1": "Heltec Wireless Paper V1.1",
  "Heltec Wireless Paper V1.1.1 / V1.2": "Heltec Wireless Paper V1.1.1 / V1.2",
  "OLED, gdy odpowiada; Heltec bez OLED → Wireless Paper V1.1.1 / V1.2.": "OLED, wenn es antwortet; Heltec ohne OLED → Wireless Paper V1.1.1 / V1.2.",
  "ekran nie odpowiada — wybierz inny typ": "der Bildschirm antwortet nicht — wähle einen anderen Typ",
  "Ekranem jest telefon.": "Der Bildschirm ist dein Telefon.",
  "bez ekranu": "kein Bildschirm",
  "Działa teraz: %s": "Aktiv jetzt: %s",
  "Zmiana restartuje komunikator.": "Eine Änderung startet den Kommunikator neu.",
  "Komunikator restartuje się z nowym ekranem…": "Der Kommunikator startet mit dem neuen Bildschirm neu…",
  // komunikator: aktualizacja przez Bluetooth (0.20-kom)
  "Aktualizacja": "Aktualisierung",
  "Aktualizacja nie mieści się w tym komunikatorze. Zaktualizuj go raz przez USB.": "Dieses Update passt nicht auf diesen Kommunikator. Aktualisiere ihn einmal per USB.",
  "Aktualizacja z telefonu przez Bluetooth działa od firmware 0.20-kom. Tę wersję zaktualizuj raz przez USB, potem już z apki.": "Updates vom Handy per Bluetooth gibt es ab Firmware 0.20-kom. Aktualisiere diese Version einmal per USB, danach aus der App.",
  "Aktualizuj": "Aktualisieren",
  "Dostępna wersja %s": "Version %s verfügbar",
  "FW %s": "FW %s",
  "Komunikator odrzucił aktualizację (podpis się nie zgadza).": "Der Kommunikator hat das Update abgelehnt (Signatur stimmt nicht).",
  "Masz aktualną wersję": "Du hast die aktuelle Version",
  "Nie udało się pobrać aktualizacji — sprawdź internet.": "Update konnte nicht geladen werden — prüfe das Internet.",
  "Ok. %s kB przez Bluetooth, kilka minut. W razie kłopotu komunikator sam wraca na poprzednią wersję.": "Ca. %s kB per Bluetooth, ein paar Minuten. Bei Problemen kehrt der Kommunikator von selbst zur vorherigen Version zurück.",
  "Plik dotarł uszkodzony. Spróbuj jeszcze raz.": "Die Datei kam beschädigt an. Versuche es noch einmal.",
  "Pobieram %s…": "Lade %s…",
  "Przerwane połączenie Bluetooth. Komunikator został na starej wersji; spróbuj jeszcze raz bliżej.": "Bluetooth-Verbindung unterbrochen. Der Kommunikator bleibt auf der alten Version; versuche es näher noch einmal.",
  "Ta wersja już jest w komunikatorze.": "Der Kommunikator hat diese Version bereits.",
  "Wersja %s jeszcze się sprawdza (zatwierdzi się sama po półtorej minuty pracy).": "Version %s wird noch geprüft (sie bestätigt sich nach anderthalb Minuten Laufzeit selbst).",
  "Wersja %s nie wystartowała poprawnie, więc komunikator wrócił na poprzednią.": "Version %s ist nicht richtig gestartet, daher ist der Kommunikator zur vorherigen zurückgekehrt.",
  "Wgrane. Komunikator uruchamia się na %s i sam zatwierdzi wersję po półtorej minuty pracy; gdyby nie wstał, wróci na poprzednią.": "Fertig. Der Kommunikator startet mit %s neu und bestätigt die Version nach anderthalb Minuten selbst; startet er nicht, kehrt er zur vorherigen zurück.",
  "Wgrywam przez Bluetooth — trzymaj telefon przy komunikatorze.": "Installiere per Bluetooth — halte das Handy neben den Kommunikator.",
  // komunikator: mosty Meshtastic/MeshCore w apce
  "Bez mostu": "Ohne Brücke",
  "Most do grupy Sensmos": "Brücke zu einer Sensmos-Gruppe",
  "Mosty": "Brücken",
  "Najpierw dołącz do grupy albo ją utwórz (zakładka Grupy).": "Tritt zuerst einer Gruppe bei oder erstelle eine (Tab Gruppen).",
  "Nie podłączone": "Nicht verbunden",
  "Nie widzę żadnego radia. Sprawdź, czy ma włączony Bluetooth i jest blisko.": "Kein Funkgerät gefunden. Prüfe, ob Bluetooth an ist und es in der Nähe ist.",
  "Podłącz %s": "%s verbinden",
  "Podłącz przez Bluetooth swoje radio Meshtastic albo MeshCore (obok komunikatora Sensmos). Kanały radia widać tutaj jak rozmowy, a most przenosi je do grupy Sensmos i z powrotem. Radio nadaje w swojej sieci; Sensmos nie nadaje w Meshtastic ani MeshCore.": "Verbinde dein Meshtastic- oder MeshCore-Funkgerät per Bluetooth (neben dem Sensmos-Kommunikator). Seine Kanäle erscheinen hier wie Chats, und die Brücke trägt sie in eine Sensmos-Gruppe und zurück. Das Funkgerät sendet in seinem eigenen Netz; Sensmos sendet nie in Meshtastic oder MeshCore.",
  "Podłącz radio": "Funkgerät verbinden",
  "Podłączone": "Verbunden",
  "Most do tej grupy działa teraz na bramie Sensmos (%s), więc telefon nie przenosi wiadomości. Kanały i rozmowy w apce działają dalej.": "Die Brücke zu dieser Gruppe läuft gerade auf einem Sensmos-Gateway (%s), daher leitet das Handy keine Nachrichten weiter. Kanäle und Chats in der App funktionieren weiter.",
  "Pominięte przez limit godzinowy: %s": "Durch das Stundenlimit übersprungen: %s",
  "Radio nie przyjęło wiadomości. Sprawdź połączenie Bluetooth.": "Das Funkgerät hat die Nachricht nicht angenommen. Prüfe die Bluetooth-Verbindung.",
  "Użyj radia MeshCore z firmware „companion radio” (BLE). Przy pierwszym połączeniu telefon może zapytać o PIN radia. Apka MeshCore nie może być w tym czasie połączona z radiem.": "Nutze ein MeshCore-Funkgerät mit der Companion-Radio-Firmware (BLE). Beim ersten Verbinden fragt das Handy eventuell nach der PIN des Funkgeräts. Die MeshCore-App darf nicht gleichzeitig mit dem Funkgerät verbunden sein.",
  "W grupie Sensmos napisz „m tekst”, żeby poszło na kanał Meshtastic, albo „c tekst” do MeshCore. Z kanałów wiadomości przychodzą jako „M nazwa: tekst” i „C nazwa: tekst”. Most działa, gdy apka jest uruchomiona; do grupy najwyżej 20 wiadomości na godzinę.": "Schreib in der Sensmos-Gruppe „m Text“, damit es in den Meshtastic-Kanal geht, oder „c Text“ für MeshCore. Kanalnachrichten kommen als „M Name: Text“ und „C Name: Text“. Die Brücke läuft, solange die App läuft; höchstens 20 Nachrichten pro Stunde in die Gruppe.",
  "Włącz Bluetooth w radiu Meshtastic. Przy pierwszym połączeniu telefon zapyta o PIN: jest na ekranie radia (bez ekranu zwykle 123456). Apka Meshtastic nie może być w tym czasie połączona z radiem.": "Schalte Bluetooth am Meshtastic-Funkgerät ein. Beim ersten Verbinden fragt das Handy nach einer PIN: Sie steht auf dem Display des Funkgeräts (ohne Display meist 123456). Die Meshtastic-App darf nicht gleichzeitig mit dem Funkgerät verbunden sein.",
  "Łącz też Meshtastic z MeshCore": "Auch Meshtastic mit MeshCore verbinden",
  "Łączę…": "Verbinde…",
  // Moduły i tryb instalatora (1.7.1)
  "Co chcesz robić w Sensmosie?": "Was möchtest du mit Sensmos machen?",
  "Moduły": "Module",
  "Wybierz moduły. Schowane znikną z nawigacji, możesz je włączyć w każdej chwili w Ustawieniach.": "Wähle deine Module. Ausgeblendete verschwinden aus der Navigation; du kannst sie jederzeit in den Einstellungen wieder einschalten.",
  "Node": "Node",
  "nody Sensmos, czujniki, LoRa, terminal i tunel": "Sensmos-Nodes, Sensoren, LoRa, Terminal und Tunnel",
  "wiadomości przez sieć Sensmos, mosty Meshtastic i MeshCore": "Nachrichten über das Sensmos-Netz, Meshtastic- und MeshCore-Brücken",
  "Sensmos Hub i integracja z Home Assistantem": "Sensmos Hub und die Home-Assistant-Integration",
  "Tryb instalatora": "Installateur-Modus",
  "nadzór Home Assistantów klientów (Sensmos Pro), za darmo do 10 obiektów": "Home-Assistant-Anlagen deiner Kunden überwachen (Sensmos Pro), kostenlos bis 10 Objekte",
  "Instalator": "Installateur",
  "Zapisz plik": "Datei speichern",
  "Zapisano plik": "Datei gespeichert",
  "Nie udało się zapisać pliku": "Datei konnte nicht gespeichert werden",
  "Brak połączenia z sensmos.com": "Keine Verbindung zu sensmos.com",
  "Node, Komunikator, Home Assistant, tryb instalatora": "Node, Kommunikator, Home Assistant, Installateur-Modus",
  "Pomiary sieci": "Netzmessungen",
  "telefon mierzy internet dla UpFromWhere, tylko na Wi-Fi i podczas ładowania": "das Telefon misst das Internet für UpFromWhere, nur im WLAN und beim Laden",
  "Telefon jako nod pomiarowy": "Telefon als Messknoten",
  "pingi, trasy i prędkość internetu z domu, tylko Wi-Fi i ładowanie": "Pings, Routen und Internet-Tempo von zu Hause, nur WLAN und Laden",
  "Czeka na Wi-Fi: pomiary idą tylko przez Wi-Fi.": "Wartet auf WLAN: Messungen laufen nur im WLAN.",
  "Czeka na ładowanie: pomiary idą tylko, gdy telefon się ładuje.": "Wartet aufs Laden: Messungen laufen nur, während das Telefon lädt.",
  "Telefon został odłączony na serwerze. Włącz pomiary ponownie.": "Dieses Telefon wurde auf dem Server getrennt. Schalte die Messungen erneut ein.",
  "Najpierw załóż konto (portfel) w apce.": "Lege zuerst ein Konto (Wallet) in der App an.",
  "Pomiary z telefonów są chwilowo wstrzymane na serwerze.": "Messungen per Telefon sind auf dem Server vorübergehend pausiert.",
  "Masz już najwięcej telefonów pomiarowych na jedno konto.": "Du hast bereits die maximale Anzahl Messtelefone pro Konto.",
  "Ostatni przebieg nie przeszedł (%s). Spróbujemy ponownie.": "Der letzte Durchlauf ist fehlgeschlagen (%s). Wir versuchen es erneut.",
  "Włączone. Pierwszy pomiar za kilka minut, gdy telefon będzie na Wi-Fi i ładowaniu.": "Eingeschaltet. Die erste Messung läuft in ein paar Minuten, sobald das Telefon im WLAN ist und lädt.",
  "Wyłączone. Telefon nic więcej nie mierzy.": "Ausgeschaltet. Das Telefon misst nichts mehr.",
  "Wysłano wyników: %s": "Gesendete Ergebnisse: %s",
  "Telefon mierzy jakość internetu z Twojego domu dla mapy i rankingów UpFromWhere: pingi do routerów dostawców, trasy (traceroute), DNS i co kilka godzin krótki test prędkości.": "Dein Telefon misst die Internetqualität bei dir zu Hause für die Karte und Rankings von UpFromWhere: Pings zu Routern der Anbieter, Routen (Traceroute), DNS und alle paar Stunden ein kurzer Geschwindigkeitstest.",
  "Działa tylko, gdy telefon jest na Wi-Fi i się ładuje (np. w nocy). Nie używa danych komórkowych ani baterii.": "Es läuft nur, wenn das Telefon im WLAN ist und lädt (z. B. nachts). Es nutzt weder mobile Daten noch den Akku.",
  "Prywatność: telefon mierzy wyłącznie publiczne adresy w internecie, nigdy Twojej sieci domowej. Adresy z Twojej sieci nie wychodzą z telefonu, a lokalizacja jest zaokrąglana do kratki ok. 5 km.": "Datenschutz: Das Telefon misst nur öffentliche Internetadressen, nie dein Heimnetz. Adressen aus deinem Netz verlassen das Telefon nicht, und der Standort wird auf ein Raster von etwa 5 km gerundet.",
  "Telefon otrzymuje mniejszy przydział GALU niż fizyczny nod Sensmos, bo jego lokalizacji nie da się potwierdzić tak samo.": "Ein Telefon erhält eine kleinere GALU-Zuteilung als ein physischer Sensmos-Node, weil sich sein Standort nicht genauso bestätigen lässt.",
  "Włącz pomiary": "Messungen einschalten",
  "możesz wyłączyć w każdej chwili": "jederzeit abschaltbar",
  "Ostatni pomiar": "Letzte Messung",
  "Wyników w ostatnim przebiegu": "Ergebnisse im letzten Durchlauf",
  "Wyników łącznie": "Ergebnisse insgesamt",
  "Przyjętych dziś przez serwer": "Heute vom Server angenommen",
  "Przydział GALU dziś": "GALU-Zuteilung heute",
  "Zmierz teraz": "Jetzt messen",
  "Node, Komunikator, Home Assistant, tryb instalatora, pomiary sieci": "Node, Kommunikator, Home Assistant, Installateur-Modus, Netzmessungen",
  "Na razie tylko na Androidzie.": "Vorerst nur für Android.",
  "Pomiary są wstrzymane. Włącz je ponownie, żeby wznowić.": "Messungen sind pausiert. Schalte sie wieder ein, um fortzufahren.",
  "Serwer nie przyjął podpisu. Sprawdź datę i godzinę w telefonie.": "Der Server hat die Signatur nicht angenommen. Prüfe Datum und Uhrzeit des Telefons.",
  "Ten telefon jest przypisany do innego konta.": "Dieses Telefon ist mit einem anderen Konto verknüpft.",
  "Za dużo prób z tej sieci. Spróbuj za godzinę.": "Zu viele Versuche aus diesem Netz. Versuche es in einer Stunde erneut.",
};
