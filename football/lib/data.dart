/// First-party fictional demo content. No real clubs, players or competitions.
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

const notice = 'KURGUSAL DEMO · Gerçek maç, oyuncu veya canlı veri değildir.';
const competitions = ['Tümü', 'Örnek Lig A', 'Örnek Lig B'];
const clubNames = ['Kuzey Işığı', 'Mavi Ufuk', 'Günışığı', 'Rüzgâr Yolu'];
const playerNames = ['Örnek Oyuncu 01', 'Örnek Oyuncu 02', 'Örnek Oyuncu 03', 'Örnek Oyuncu 04'];
String dayLabel(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
class DemoMatch {
  final String id, league, home, away, score, status;
  const DemoMatch(this.id, this.league, this.home, this.away, this.score, this.status);
}
const matches = [
  DemoMatch('demo-1', 'Örnek Lig A', 'Kuzey Işığı', 'Mavi Ufuk', '2 : 1', "Örnek 62′"),
  DemoMatch('demo-2', 'Örnek Lig B', 'Günışığı', 'Rüzgâr Yolu', '– : –', 'Örnek 20:00'),
];

/// Removes old provider data, including raw events stored inside favorites.
/// Theme preference is deliberately retained. No network cache is migrated.
Future<void> cleanLegacyData(SharedPreferences prefs) async {
  for (final key in prefs.getKeys().toList()) {
    if (key.startsWith('football.cache.') || key == 'football.favorites') {
      await prefs.remove(key);
    }
  }
  await prefs.setInt('football.content_revision', 3);
}
class DemoFavorites {
  final SharedPreferences prefs;
  DemoFavorites(this.prefs);
  Set<String> get ids {
    try {
      final raw = jsonDecode(prefs.getString('football.demo_favorites') ?? '[]');
      return raw is List ? raw.whereType<String>().where((id) => matches.any((m) => m.id == id)).toSet() : {};
    } catch (_) { return {}; }
  }
  Future<void> toggle(String id) async {
    final saved = ids;
    if (!saved.add(id)) saved.remove(id);
    await prefs.setString('football.demo_favorites', jsonEncode(saved.toList()));
  }
}
