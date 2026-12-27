import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:futbol_takip/data.dart';
import 'package:futbol_takip/main.dart';
import 'package:futbol_takip/players.dart';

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
      final fixture = Fixture(obj(row), 'all');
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
  test('Aggregate league routing, deduplication and live-first ordering', () {
    final premier = event(state: 'pre', id: '1')..['uid'] = 's:600~l:700~e:1';
    final turkey = event(id: '2')..['uid'] = 's:600~l:3946~e:2';
    final fixtures = parseFixtures({'events': [premier, turkey, premier]}, 'all');
    expect(fixtures.length, 2); expect(fixtures.first.league, 'tur.1');
    expect(fixtures.last.league, 'eng.1');
    expect(fixtures.first.status, "62'");
  });
  test('Archived values require unique normalized name AND birth-date identity', () {
    final values = PlayerValues({'players': [
      {'id': '1', 'name': 'Çağrı Şahin', 'birth': '2000-01-01', 'eur': 1000000},
      {'id': '2', 'name': 'Çağrı Şahin', 'birth': '2001-01-01', 'eur': 2000000},
    ]});
    expect(values.find({'displayName':'Cagri Sahin', 'dateOfBirth':'2000-01-01T07:00Z'})?['eur'], 1000000);
    expect(values.find({'displayName':'Çağrı Şahin'}), isNull);
    expect(values.find({'displayName':'Çağrı Şahin', 'dateOfBirth':'1990-01-01'}), isNull);
  });
  testWidgets('Default is general matches, no Live destination, league filters and theme persist', (tester) async {
    final requested = <String>[];
    final api = FootballApi(prefs, client: MockClient((request) async {
      requested.add(request.url.path);
      return http.Response(jsonEncode({'events': [event()]}), 200);
    }));
    await tester.pumpWidget(FootballApp(preferences: prefs, api: api)); await tester.pumpAndSettle();
    expect(requested.first, contains('/all/scoreboard'));
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Canlı'), findsNothing);
    await tester.tap(find.text('Süper Lig').first); await tester.pumpAndSettle();
    expect(requested.last, contains('/tur.1/scoreboard'));
    await tester.tap(find.byTooltip('Koyu moda geç')); await tester.pumpAndSettle();
    expect(prefs.getBool('football.dark'), true);
    expect(find.byTooltip('Açık moda geç'), findsOneWidget);
    expect(Theme.of(tester.element(find.byType(Scoreboard))).brightness, Brightness.dark);
    await tester.tap(find.text('Galatasaray')); await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(MatchDetail))).brightness, Brightness.dark);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Team players open an internet-loaded season statistics profile', (tester) async {
    final api = FootballApi(prefs, client: MockClient((request) async => http.Response(jsonEncode(
      request.url.path.endsWith('/roster') ? {'athletes': [{'id':'1', 'displayName':'Test Player', 'position':{'displayName':'Forward'}}]} :
      {'statistics': {'names':['totalGoals'], 'displayNames':['Goals'], 'splits':[{'displayName':'2026 Super Lig', 'stats':['7']}]}}), 200)));
    await tester.pumpWidget(MaterialApp(home: TeamPage(team: {'id':'432','displayName':'Galatasaray'}, league: leagues.first, api: api, playerValues: PlayerValues({'players': []}))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test Player').first); await tester.pumpAndSettle();
    expect(find.text('Oyuncu profili'), findsOneWidget); expect(find.text('Gol'), findsOneWidget); expect(find.text('7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); api.close();
  });

  testWidgets('League teams provide an explicit selectable squad entry', (tester) async {
    Map<String, dynamic>? selected;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: StandingsView(
      data: {'standings': {'entries': [{'team': {'id':'432', 'displayName':'Galatasaray'}, 'stats': []}]}},
      onTeam: (team) => selected = team,
    )))));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Galatasaray'));
    expect(selected?['id'], '432');
  });

}
