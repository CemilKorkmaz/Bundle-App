import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:futbol_takip/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Offline fictional team/player flow and stored theme', (tester) async {
    final prefs = await SharedPreferences.getInstance(); await prefs.clear();
    await app.main(); await tester.pumpAndSettle();
    await tester.tap(find.text('Ligler')); await tester.pumpAndSettle();
    await tester.tap(find.text('Örnek Lig A')); await tester.pumpAndSettle();
    await tester.tap(find.text('Kuzey Işığı')); await tester.pumpAndSettle();
    await tester.tap(find.text('Örnek Oyuncu 01')); await tester.pumpAndSettle();
    expect(find.text('Kurgusal sezon istatistikleri'), findsOneWidget);
    for (var i = 0; i < 3; i++) { await tester.tap(find.byType(BackButton)); await tester.pumpAndSettle(); }
    await tester.tap(find.byTooltip('Koyu moda geç')); await tester.pumpAndSettle();
    await prefs.reload(); expect(prefs.getBool('football.dark'), true);
    await tester.pumpWidget(const SizedBox.shrink()); await app.main(); await tester.pumpAndSettle();
    expect(find.byTooltip('Açık moda geç'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 3)));
}
