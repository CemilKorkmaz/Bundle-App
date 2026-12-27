import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:futbol_takip/data.dart';
import 'package:futbol_takip/main.dart';

Map<String, dynamic> event({String state = 'in', String id = '123'}) => {
  'id': id, 'date': '2026-11-10T17:00:00Z',
  'status': {'type': {'state': state, 'name': state == 'pre' ? 'STATUS_SCHEDULED' : 'STATUS_IN_PROGRESS', 'shortDetail': "62'"}},
  'competitions': [{'competitors': [
    {'homeAway': 'away', 'score': '1', 'team': {'displayName': 'Fenerbahçe'}},
    {'homeAway': 'home', 'score': '2', 'team': {'displayName': 'Galatasaray'}},
  ]}],
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  setUp(() async { SharedPreferences.setMockInitialValues({}); prefs = await SharedPreferences.getInstance(); });
  test('Home/away do not depend on provider list order', () {
    final fixture = Fixture(event(), 'tur.1');
    expect(fixture.home, 'Galatasaray'); expect(fixture.away, 'Fenerbahçe');
    expect(fixture.score, '2 : 1'); expect(fixture.live, true);
    expect(Fixture(event(state: 'pre'), 'tur.1').score, '– : –');
  });
  test('Summary headers inherit competition status and kickoff', () {
    final summary = event();
    final competition = obj(arr(summary['competitions']).first);
    competition['status'] = summary.remove('status');
    competition['date'] = summary.remove('date');
    summary['competitions'] = [competition];
    final fixture = Fixture(summary, 'tur.1');
    expect(fixture.live, true); expect(fixture.kickoff.year, 2026);
  });
  test('Favorites persist, update and remove without erasing other preferences', () async {
    await prefs.setString('other', 'preserved');
    final favorites = Favorites(prefs), fixture = Fixture(event(), 'tur.1');
    await favorites.toggle(fixture); expect(Favorites(prefs).matches.length, 1);
    await favorites.update([Fixture(event(state: 'post'), 'tur.1')]);
    expect(favorites.matches.single.state, 'post');
    await favorites.toggle(fixture); expect(favorites.matches, isEmpty);
    expect(prefs.getString('other'), 'preserved');
  });
  test('API uses requested league/date and marks offline cache explicitly', () async {
    bool offline = false;
    final api = FootballApi(prefs, client: MockClient((request) async {
      expect(request.url.host, 'site.api.espn.com');
      expect(request.url.path, contains('tur.1/scoreboard'));
      expect(request.url.queryParameters['dates'], '20261110');
      if (offline) throw const SocketException('offline');
      return http.Response(jsonEncode({'events': [event()]}), 200);
    }));
    final fresh = await api.fixtures('tur.1', DateTime(2026, 11, 10));
    expect(fresh.cached, false); offline = true;
    final cached = await api.fixtures('tur.1', DateTime(2026, 11, 10));
    expect(cached.cached, true); expect(cached.updated, fresh.updated);
    api.close();
  });
  test('Uncached provider failure never becomes invented scores', () async {
    final api = FootballApi(prefs, client: MockClient((_) async => http.Response('{}', 503)));
    await expectLater(api.fixtures('tur.1', DateTime(2026)), throwsException); api.close();
  });
  test('Malformed response cannot replace valid data with fake empty results', () async {
    final api = FootballApi(prefs, client: MockClient((_) async => http.Response('{"error":"unavailable"}', 200)));
    await expectLater(api.fixtures('tur.1', DateTime(2026)), throwsException); api.close();
  });
  testWidgets('Car Rental adapted home opens fixtures, favorites and match detail', (tester) async {
    final api = FootballApi(prefs, client: MockClient((request) async => http.Response(jsonEncode(
      request.url.path.endsWith('summary') ? {'header': event(), 'boxscore': {}} : {'events': [event()]}), 200)));
    await tester.pumpWidget(FootballApp(preferences: prefs, api: api));
    await tester.pumpAndSettle();
    expect(find.text('Futbol Takip'), findsOneWidget);
    expect(find.text('Galatasaray'), findsOneWidget);
    await tester.tap(find.byTooltip('Favorilere ekle')); await tester.pumpAndSettle();
    expect(Favorites(prefs).matches.length, 1);
    await tester.tap(find.text('Galatasaray')); await tester.pumpAndSettle();
    expect(find.text('Maç merkezi'), findsOneWidget);
    expect(find.text('Henüz olay yok'), findsOneWidget);
    await tester.tap(find.byType(BackButton)); await tester.pumpAndSettle();
    await tester.tap(find.text('Favoriler')); await tester.pumpAndSettle();
    expect(find.text('Galatasaray'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('No-network state offers retry without showing fictitious fixtures', (tester) async {
    final api = FootballApi(prefs, client: MockClient((_) async => http.Response('{}', 503)));
    await tester.pumpWidget(FootballApp(preferences: prefs, api: api)); await tester.pumpAndSettle();
    expect(find.text('Bağlantı kurulamadı'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  test('Hosted real scoreboard contract is parseable when present', () {
    final file = File('validation/scoreboard.json');
    if (!file.existsSync()) return;
    final data = obj(jsonDecode(file.readAsStringSync()));
    for (final row in arr(data['events'])) {
      final fixture = Fixture(obj(row), 'tur.1');
      expect(fixture.id, isNotEmpty); expect(fixture.home, isNot('Takım bilgisi yok'));
      expect(fixture.away, isNot('Takım bilgisi yok')); expect(fixture.kickoff.year, greaterThan(2020));
    }
  });
  testWidgets('Standings render real provider structure without overflow', (tester) async {
    final file = File('validation/standings.json');
    if (!file.existsSync()) return;
    final data = obj(jsonDecode(file.readAsStringSync()));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StandingsView(data: data)))));
    await tester.pumpAndSettle(); expect(find.byType(DataTable), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
