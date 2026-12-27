import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> obj(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : {};
List<dynamic> arr(dynamic value) => value is List ? value : [];
String str(dynamic value, [String fallback = '']) => value == null ? fallback : value.toString();

class League {
  final String id, name, country;
  const League(this.id, this.name, this.country);
}
const allLeague = League('all', 'Tüm ligler', 'Dünya');
const leagues = [
  League('tur.1', 'Süper Lig', 'Türkiye'),
  League('eng.1', 'Premier League', 'İngiltere'),
  League('esp.1', 'LaLiga', 'İspanya'),
  League('ita.1', 'Serie A', 'İtalya'),
  League('ger.1', 'Bundesliga', 'Almanya'),
  League('fra.1', 'Ligue 1', 'Fransa'),
  League('uefa.champions', 'Şampiyonlar Ligi', 'Avrupa'),
  League('uefa.europa', 'Avrupa Ligi', 'Avrupa'),
];
String dateKey(DateTime date) => '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
String clock(DateTime date) => '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
String dayLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

class Fixture {
  final String id, league, home, away, homeLogo, awayLogo, homeScore, awayScore, state, detail, venue;
  final DateTime kickoff;
  final Map<String, dynamic> raw;
  Fixture(this.raw, this.league)
      : id = str(raw['id']),
        home = _team(raw, 'home', 'displayName'), away = _team(raw, 'away', 'displayName'),
        homeLogo = _team(raw, 'home', 'logo'), awayLogo = _team(raw, 'away', 'logo'),
        homeScore = _score(raw, 'home'), awayScore = _score(raw, 'away'),
        state = str(obj(_status(raw)['type'])['state']),
        detail = str(obj(_status(raw)['type'])['shortDetail']),
        venue = str(obj(_competition(raw)['venue'])['fullName']),
        kickoff = (DateTime.tryParse(str(raw['date'] ?? _competition(raw)['date'])) ?? DateTime.fromMillisecondsSinceEpoch(0)).toLocal();
  static Map<String, dynamic> _status(Map<String, dynamic> r) => obj(r['status'] ?? _competition(r)['status']);
  static Map<String, dynamic> _competition(Map<String, dynamic> r) => obj(arr(r['competitions']).firstOrNull);
  static Map<String, dynamic> _competitor(Map<String, dynamic> r, String side) => obj(arr(_competition(r)['competitors']).where((e) => obj(e)['homeAway'] == side).firstOrNull);
  static String _team(Map<String, dynamic> r, String side, String key) => str(obj(_competitor(r, side)['team'])[key], key == 'displayName' ? 'Takım bilgisi yok' : '');
  static String _score(Map<String, dynamic> r, String side) {
    final score = _competitor(r, side)['score'];
    return score is Map ? str(score['displayValue'], '–') : str(score, '–');
  }
  String get leagueName => leagues.where((l) => l.id == league).firstOrNull?.name ?? str(_competition(raw)['altGameNote'], 'Diğer ligler');
  bool get live => state == 'in';
  String get status {
    final name = str(obj(_status(raw)['type'])['name']);
    if (name.contains('POSTPONED')) return 'Ertelendi';
    if (name.contains('CANCELED')) return 'İptal';
    if (name.contains('SUSPENDED')) return 'Durduruldu';
    if (name.contains('HALFTIME')) return 'Devre arası';
    if (state == 'post') return 'Maç sonu';
    if (live) return str(_status(raw)['displayClock']).isNotEmpty ? str(_status(raw)['displayClock']) : detail.isEmpty ? 'Canlı' : detail;
    return clock(kickoff);
  }
  String get score => state == 'pre' ? '– : –' : '$homeScore : $awayScore';
}

class Feed {
  final Map<String, dynamic> data;
  final DateTime updated;
  final bool cached;
  const Feed(this.data, this.updated, this.cached);
}

class FootballApi {
  final SharedPreferences preferences;
  final http.Client client;
  FootballApi(this.preferences, {http.Client? client}) : client = client ?? http.Client();
  static const host = 'site.api.espn.com';
  Future<Feed> load(String path, [Map<String, String>? query, String domain = host]) async {
    final uri = Uri.https(domain, path, query);
    final key = 'football.cache.$uri';
    try {
      final response = await client.get(uri, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 18));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final decoded = obj(jsonDecode(response.body));
      if (decoded.isEmpty || (!decoded.containsKey('events') && !decoded.containsKey('header') && !decoded.containsKey('children') && !decoded.containsKey('standings') && !decoded.containsKey('athletes') && !decoded.containsKey('statistics') && !decoded.containsKey('players'))) {
        throw const FormatException('Beklenmeyen veri biçimi');
      }
      final updated = DateTime.now();
      await preferences.setString(key, jsonEncode({'at': updated.toIso8601String(), 'data': decoded}));
      final keys = preferences.getKeys().where((e) => e.startsWith('football.cache.')).toList();
      if (keys.length > 40) {
        keys.sort((a, b) => str(obj(jsonDecode(preferences.getString(a)!))['at']).compareTo(str(obj(jsonDecode(preferences.getString(b)!))['at'])));
        for (final old in keys.take(keys.length - 40)) { await preferences.remove(old); }
      }
      return Feed(decoded, updated, false);
    } catch (_) {
      final saved = preferences.getString(key);
      if (saved != null) {
        try {
          final decoded = obj(jsonDecode(saved));
          return Feed(obj(decoded['data']), DateTime.parse(str(decoded['at'])), true);
        } catch (_) { /* Invalid cache is not displayed as live data. */ }
      }
      throw Exception('Veri kaynağına ulaşılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.');
    }
  }
  Future<Feed> fixtures(String league, DateTime date) => load('/apis/site/v2/sports/soccer/$league/scoreboard', {'dates': dateKey(date), 'limit': '1000'});
  Future<Feed> standings(String league) => load('/apis/v2/sports/soccer/$league/standings');
  Future<Feed> summary(Fixture match) => load('/apis/site/v2/sports/soccer/${match.league}/summary', {'event': match.id});
  Future<Feed> roster(String league, String team) => load('/apis/site/v2/sports/soccer/$league/teams/$team/roster');
  Future<Feed> player(String league, String player) => load('/apis/common/v3/sports/soccer/$league/athletes/$player/overview', null, 'site.web.api.espn.com');
  void close() => client.close();
}

class Favorites {
  final SharedPreferences preferences;
  Favorites(this.preferences);
  Map<String, dynamic> get _saved {
    try { return obj(jsonDecode(preferences.getString('football.favorites') ?? '{}')); }
    catch (_) { return {}; }
  }
  bool contains(Fixture match) => _saved.containsKey('${match.league}:${match.id}');
  List<Fixture> get matches => _saved.values.map((e) => Fixture(obj(obj(e)['event']), str(obj(e)['league']))).toList()..sort((a, b) => b.kickoff.compareTo(a.kickoff));
  Future<void> toggle(Fixture match) async {
    final saved = _saved;
    final key = '${match.league}:${match.id}';
    if (saved.containsKey(key)) { saved.remove(key); }
    else { saved[key] = {'event': match.raw, 'league': match.league}; }
    await preferences.setString('football.favorites', jsonEncode(saved));
  }
  Future<void> update(List<Fixture> matches) async {
    final saved = _saved;
    for (final match in matches) {
      final key = '${match.league}:${match.id}';
      if (saved.containsKey(key)) saved[key] = {'event': match.raw, 'league': match.league};
    }
    await preferences.setString('football.favorites', jsonEncode(saved));
  }
}

/// The aggregate feed embeds the ESPN numeric league id in the event UID.
/// Unknown leagues keep their provider label and use ESPN's aggregate summary.
List<Fixture> parseFixtures(Map<String, dynamic> data, String selectedLeague) {
  const ids = {'3946':'tur.1', '700':'eng.1', '740':'esp.1', '730':'ger.1', '720':'ita.1', '710':'fra.1', '775':'uefa.champions', '776':'uefa.europa'};
  final unique = <String, Fixture>{};
  for (final item in arr(data['events'])) {
    final event = obj(item);
    final numeric = RegExp(r'~l:(\d+)').firstMatch(str(event['uid']))?.group(1);
    final league = selectedLeague == 'all' ? (ids[numeric] ?? 'all') : selectedLeague;
    final fixture = Fixture(event, league);
    if (fixture.id.isNotEmpty) unique[fixture.id] = fixture;
  }
  return unique.values.toList()..sort((a, b) {
    if (a.live != b.live) return a.live ? -1 : 1;
    return a.kickoff.compareTo(b.kickoff);
  });
}
