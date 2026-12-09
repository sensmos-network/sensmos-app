import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../../theme.dart';
import '../../l10n.dart';

/// Tryb instalatora (dawny osobny Sensmos Pro): panel https://sensmos.com/pro/ w WebView w apce.
/// Panel trzyma klucz P-256 w IndexedDB i podpisuje komendy WebCryptem, więc potrzebuje JS,
/// trwałego storage (domyślny profil WebView, nie czyścimy go) i secure context (tylko https).
/// Pełny interfejs HA (https://sensmos.com:8443) otwiera się w tym samym WebView.
/// Pobieranie (backupy): WebView na Androidzie nie zapisuje plików sam, więc wstrzyknięty skrypt
/// łapie kliknięcia w linki <a download> / blob: / data:, pobiera treść i oddaje ją kanałem
/// SensmosSave; apka zapisuje plik przez systemowe okno zapisu (Pobrane).
class ProScreen extends StatefulWidget {
  const ProScreen({super.key});
  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> with AutomaticKeepAliveClientMixin {
  static const _home = 'https://sensmos.com/pro/';
  static bool _allowed(Uri u) =>
      u.scheme == 'https' && u.host == 'sensmos.com' && (u.port == 443 || u.port == 8443);

  late final WebViewController _web;
  int _progress = 0;
  bool _error = false;

  static const _saveJs = r'''
(function(){
  if (window.__sensmosSave) return; window.__sensmosSave = true;
  function send(name, buf){
    var b = new Uint8Array(buf), s = '', step = 0x8000;
    for (var i = 0; i < b.length; i += step) s += String.fromCharCode.apply(null, b.subarray(i, i + step));
    SensmosSave.postMessage(JSON.stringify({name: name || 'sensmos-backup', b64: btoa(s)}));
  }
  document.addEventListener('click', function(e){
    var a = e.target && e.target.closest ? e.target.closest('a') : null;
    if (!a || !a.href) return;
    var dl = a.hasAttribute('download'), h = a.href;
    if (!dl && h.indexOf('blob:') !== 0 && h.indexOf('data:') !== 0) return;
    e.preventDefault(); e.stopPropagation();
    var name = a.getAttribute('download') || (h.split('/').pop() || '').split('?')[0];
    fetch(h, {credentials: 'include'}).then(function(r){ return r.arrayBuffer(); })
      .then(function(buf){ send(name, buf); })
      .catch(function(err){ SensmosSave.postMessage(JSON.stringify({error: String(err)})); });
  }, true);
})();
''';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppTheme.bg)
      ..addJavaScriptChannel('SensmosSave', onMessageReceived: (m) => _save(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) { if (mounted) setState(() => _progress = p); },
        onPageStarted: (_) { if (mounted) setState(() => _error = false); },
        onPageFinished: (_) => _web.runJavaScript(_saveJs),
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _error = true);
        },
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u != null && (_allowed(u) || u.scheme == 'blob' || u.scheme == 'data' || u.scheme == 'about')) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;   // obce strony nie otwierają się w panelu
        },
      ))
      ..loadRequest(Uri.parse(_home));
    // Okienka alert/confirm/prompt panelu (restart HA, usuń obiekt, zmień nazwę, wyloguj…)
    // rysujemy sami, żeby nie zależeć od domyślnego zachowania WebView.
    _web.setOnJavaScriptAlertDialog((r) => _jsDialog(r.message));
    _web.setOnJavaScriptConfirmDialog((r) async => await _jsDialog(r.message, cancel: true) != null);
    _web.setOnJavaScriptTextInputDialog((r) async =>
        await _jsDialog(r.message, cancel: true, input: r.defaultText ?? '') ?? '');
    // <input type=file> (np. „Mam konto” → plik klucza sensmos-pro-key.json na nowym telefonie):
    // webview_flutter na Androidzie bez tego handlera nic nie otwiera.
    final p = _web.platform;
    if (p is AndroidWebViewController) p.setOnShowFileSelector(_pickFiles);
  }

  /// Okno dialogowe JS. Zwraca null przy „Anuluj”, inaczej tekst pola (albo '' bez pola).
  Future<String?> _jsDialog(String msg, {bool cancel = false, String? input}) async {
    if (!mounted) return cancel ? null : '';
    final ctl = input == null ? null : TextEditingController(text: input);
    final r = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(msg),
          if (ctl != null) ...[const SizedBox(height: 12), TextField(controller: ctl, autofocus: true)],
        ]),
        actions: [
          if (cancel) TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Anuluj'))),
          TextButton(onPressed: () => Navigator.pop(ctx, ctl?.text ?? ''), child: Text(tr('OK'))),
        ],
      ),
    );
    ctl?.dispose();
    return r;
  }

  /// Wybór pliku dla <input type=file>: lista URI (file://) plików z cache file_pickera.
  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final r = await FilePicker.platform.pickFiles(
          allowMultiple: params.mode == FileSelectorMode.openMultiple, type: FileType.any);
      if (r == null) return [];
      return [for (final f in r.files) if (f.path != null) Uri.file(f.path!).toString()];
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(String msg) async {
    try {
      final j = jsonDecode(msg) as Map;
      if (j['error'] != null) throw Exception(j['error']);
      final bytes = Uint8List.fromList(base64Decode(j['b64'] as String));
      final path = await FilePicker.platform.saveFile(
          dialogTitle: tr('Zapisz plik'), fileName: (j['name'] as String?) ?? 'sensmos-backup', bytes: bytes);
      if (!mounted || path == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Zapisano plik'))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr('Nie udało się zapisać pliku')}: $e')));
    }
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) { await _web.goBack(); } else { await SystemNavigator.pop(); }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // IndexedStack trzyma schowane zakładki zamontowane (z wyłączonym TickerMode), więc cofanie
    // przechwytujemy tylko wtedy, gdy Instalator jest widoczny; inaczej blokowałby inne zakładki.
    final visible = TickerMode.of(context);
    return PopScope(
      canPop: !visible,
      onPopInvokedWithResult: (didPop, _) async { if (!didPop) await _back(); },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Instalator')),
          actions: [
            IconButton(icon: const Icon(Icons.home_outlined), tooltip: 'sensmos.com/pro',
                onPressed: () => _web.loadRequest(Uri.parse(_home))),
            IconButton(icon: const Icon(Icons.refresh), onPressed: () => _web.reload()),
          ],
          bottom: _progress < 100
              ? PreferredSize(preferredSize: const Size.fromHeight(2),
                  child: LinearProgressIndicator(value: _progress / 100, minHeight: 2, color: AppTheme.teal))
              : null,
        ),
        body: _error
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(tr('Brak połączenia z sensmos.com'), style: const TextStyle(color: AppTheme.muted)),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => _web.reload(),
                    style: FilledButton.styleFrom(backgroundColor: AppTheme.teal, foregroundColor: AppTheme.bg),
                    child: Text(tr('Spróbuj ponownie'))),
              ]))
            : WebViewWidget(controller: _web),
      ),
    );
  }
}
