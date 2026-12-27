import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:futbol_takip/main.dart';
import 'package:futbol_takip/data.dart';

void main() {
  late SharedPreferences prefs;
  setUp(() async { SharedPreferences.setMockInitialValues({}); prefs = await SharedPreferences.getInstance(); });
  test('Legacy provider data is deleted while theme and new demo favorites survive', () async {
    await prefs.setString('football.cache.example', 'legacy raw event');
    await prefs.setString('football.favorites', 'legacy raw favorite');
    await prefs.setBool('football.dark', true);
    await prefs.setString('football.demo_favorites', '["demo-1"]');
    await cleanLegacyData(prefs); await cleanLegacyData(prefs);
    expect(prefs.containsKey('football.favorites'), false);
    expect(prefs.getKeys().where((k) => k.startsWith('football.cache.')), isEmpty);
    expect(prefs.getBool('football.dark'), true);
    expect(DemoFavorites(prefs).ids, {'demo-1'});
  });
  test('Only first-party demo ids are persisted', () async {
    final f = DemoFavorites(prefs);
    await f.toggle('demo-1'); expect(f.ids, {'demo-1'});
    await f.toggle('demo-1'); expect(f.ids, isEmpty);
  });
  testWidgets('Demo is clearly labeled, general by default, and theme persists', (tester) async {
    await tester.pumpWidget(FootballApp(preferences: prefs)); await tester.pumpAndSettle();
    expect(find.text(notice), findsOneWidget); expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Kuzey Işığı — Mavi Ufuk'), findsOneWidget);
    await tester.tap(find.byTooltip('Koyu moda geç')); await tester.pumpAndSettle();
    expect(prefs.getBool('football.dark'), true);
    expect(find.byTooltip('Açık moda geç'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Original league, team and player screens work offline', (tester) async {
    await tester.pumpWidget(FootballApp(preferences: prefs)); await tester.pumpAndSettle();
    await tester.tap(find.text('Ligler')); await tester.pumpAndSettle();
    await tester.tap(find.text('Örnek Lig A')); await tester.pumpAndSettle();
    await tester.tap(find.text('Kuzey Işığı')); await tester.pumpAndSettle();
    await tester.tap(find.text('Örnek Oyuncu 01')); await tester.pumpAndSettle();
    expect(find.text('Kurgusal sezon istatistikleri'), findsOneWidget);
    expect(find.text(notice), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
