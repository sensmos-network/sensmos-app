import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensmos_app/screens/kom/kom_bridge.dart';

/// Zakładka „Mosty” rysuje się bez radia i bez grup (bez wyjątków układu).
void main() {
  testWidgets('Mosty bez radia', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: KomBridgeTab())));
    expect(find.text('Meshtastic'), findsOneWidget);
    expect(find.text('MeshCore'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
