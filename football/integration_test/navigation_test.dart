import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:futbol_takip/main.dart' as app;
import 'package:futbol_takip/players.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Real provider league, team, player and persisted dark-theme flow', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await app.main();
    Future<void> waitFor(Finder target) async {
      for (var i = 0; i < 180; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        if (target.evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 500));
          return;
        }
      }
      throw TestFailure('Device UI did not reach: $target');
    }
    await waitFor(find.text('Maç günü, her gün.'));
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    await tester.tap(find.text('Favoriler'));
    await waitFor(find.text('Senin maçların.'));
    await tester.tap(find.text('Ligler'));
    await waitFor(find.text('Zirve yarışı.'));
    final team = find.widgetWithText(ActionChip, 'Galatasaray');
    await waitFor(team);
    await tester.ensureVisible(team);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(team);
    await waitFor(find.text('Takım merkezi'));
    await waitFor(find.byType(PlayerPortrait));
    await tester.ensureVisible(find.byType(PlayerPortrait).first);
    await tester.tap(find.byType(PlayerPortrait).first);
    await waitFor(find.text('Oyuncu profili'));
    await waitFor(find.byType(app.FeedBanner));
    expect(find.text('Sezon istatistikleri'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await waitFor(find.text('Takım merkezi'));
    await tester.tap(find.byType(BackButton));
    // The league header can be outside the viewport after ensureVisible(team).
    await waitFor(find.byTooltip('Koyu moda geç'));
    await tester.tap(find.byTooltip('Koyu moda geç'));
    await waitFor(find.byTooltip('Açık moda geç'));
    expect(prefs.getBool('football.dark'), true);
    expect(Theme.of(tester.element(find.byType(app.Scoreboard))).brightness, Brightness.dark);
    // Verify native disk storage, then rebuild the application from its saved
    // preference. The Flutter integration harness may clear app data on exit.
    await prefs.reload();
    expect(prefs.getBool('football.dark'), true);
    await tester.pumpWidget(const SizedBox.shrink());
    await app.main();
    await waitFor(find.byTooltip('Açık moda geç'));
    // Dispose the polling timer and HTTP client before integration-test teardown.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
