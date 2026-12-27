import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'main.dart' show TeamLogo, EmptyPanel, FeedBanner, InfoBanner;
import 'template/rental_card.dart';

String normalizedName(String value) {
  const from = 'çğıöşüáàâäãåéèêëíìîïñóòôõúùûýÿćčřžšđł';
  const to =   'cgiosuaaaaaaeeeeiiiinoooouuuyyccrzsdl';
  var text = value.toLowerCase().replaceAll('İ', 'i').replaceAll('ı', 'i');
  for (var i = 0; i < from.length; i++) { text = text.replaceAll(from[i], to[i]); }
  return text.replaceAll(RegExp('[^a-z0-9]'), '');
}

class PlayerValues {
  final Map<String, dynamic> data;
  late final Map<String, List<Map<String, dynamic>>> index = _index();
  PlayerValues(this.data);
  static Future<PlayerValues>? _loading;
  static PlayerValues? _loaded;
  static Future<PlayerValues> load() {
    if (_loaded != null) return Future.value(_loaded!);
    return _loading ??= rootBundle.loadString('assets/player_values.json').then((text) {
      _loaded = PlayerValues(obj(jsonDecode(text)));
      return _loaded!;
    });
  }
  Map<String, List<Map<String, dynamic>>> _index() {
    final result = <String, List<Map<String, dynamic>>>{};
    for (final entry in arr(data['players'])) {
      final row = obj(entry);
      final key = normalizedName(str(row['name']));
      result.putIfAbsent(key, () => []).add(row);
    }
    return result;
  }
  Map<String, dynamic>? find(Map<String, dynamic> athlete) {
    final birth = str(athlete['dateOfBirth']).split('T').first;
    if (birth.isEmpty) return null;
    final names = {str(athlete['displayName']), str(athlete['fullName']), '${str(athlete['firstName'])} ${str(athlete['lastName'])}'};
    final candidates = <String, Map<String, dynamic>>{};
    for (final name in names) {
      for (final row in index[normalizedName(name)] ?? <Map<String, dynamic>>[]) {
        if (str(row['birth']) == birth) candidates[str(row['id'])] = row;
      }
    }
    // Never assign another player's financial estimate on a fuzzy name match.
    return candidates.length == 1 ? candidates.values.single : null;
  }
}
String valueLabel(Map<String, dynamic>? quote) {
  if (quote == null) return 'Değer bulunamadı';
  final value = num.tryParse(str(quote['eur'])) ?? 0;
  if (value >= 1000000) return '€${(value / 1000000).toStringAsFixed(1)} mn';
  return '€${(value / 1000).toStringAsFixed(0)} bin';
}
String positionName(Map<String, dynamic> player) {
  final name = str(obj(player['position'])['displayName']);
  return const {'Goalkeeper': 'Kaleci', 'Defender': 'Defans', 'Midfielder': 'Orta saha', 'Forward': 'Forvet', 'Attacker': 'Forvet'}[name] ?? name;
}
List<Map<String, dynamic>> rosterPlayers(Map<String, dynamic> data) => [
  for (final row in arr(data['athletes']))
    if (obj(row)['items'] is List) ...arr(obj(row)['items']).map(obj) else obj(row),
];

class TeamPage extends StatefulWidget {
  final Map<String, dynamic> team;
  final League league;
  final FootballApi api;
  final PlayerValues? playerValues;
  const TeamPage({super.key, required this.team, required this.league, required this.api, this.playerValues});
  @override
  State<TeamPage> createState() => _TeamPageState();
}
class _TeamPageState extends State<TeamPage> {
  Feed? feed;
  PlayerValues? values;
  String? error;
  bool loading = true;
  String search = '';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final response = await widget.api.roster(widget.league.id, str(widget.team['id']));
      PlayerValues? quotes = widget.playerValues;
      try { quotes ??= await PlayerValues.load(); } catch (_) { /* unavailable estimates remain unassigned */ }
      if (mounted) setState(() { feed = response; values = quotes; loading = false; });
    } catch (e) { if (mounted) setState(() { error = e.toString().replaceFirst('Exception: ', ''); loading = false; }); }
  }
  @override
  Widget build(BuildContext context) {
    final players = rosterPlayers(feed?.data ?? {}).where((p) => normalizedName(str(p['displayName'])).contains(normalizedName(search))).toList();
    return DefaultTabController(length: 2, child: Scaffold(
      appBar: AppBar(title: Text(str(widget.team['displayName'])), actions: [IconButton(tooltip: 'Kadroyu yenile', onPressed: loading ? null : load, icon: const Icon(Icons.refresh))]),
      body: Column(children: [
        RentalHeader(child: Row(children: [TeamLogo(str(obj(arr(widget.team['logos']).firstOrNull)['href']), size: 48), const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.league.name), const SizedBox(height: 4), const Text('Takım merkezi', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800))]))])),
        const TabBar(tabs: [Tab(text: 'Oyuncular'), Tab(text: 'Piyasa değerleri')]),
        if (feed != null) FeedBanner(feed: feed!),
        Padding(padding: const EdgeInsets.all(12), child: TextField(onChanged: (v) => setState(() => search = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Oyuncu ara'))),
        Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null ? EmptyPanel(icon: Icons.wifi_off, title: 'Kadro yüklenemedi', message: error!, retry: load) : TabBarView(children: [
          playerList(players, false), playerList(players, true),
        ])),
      ]),
    ));
  }
  Widget playerList(List<Map<String, dynamic>> players, bool market) {
    if (players.isEmpty) return const EmptyPanel(icon: Icons.groups_outlined, title: 'Oyuncu bulunamadı', message: 'Kaynak kadroyu henüz paylaşmamış olabilir veya aramayla eşleşen oyuncu yok.');
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (market) const InfoBanner(warning: true, text: 'ARŞİV · 06.07.2026\nKaynak: Transfermarkt-türevli açık veri (dcaribou). Tahmini piyasa değeridir, transfer bedeli veya güncel teklif değildir. Yalnızca ad ve doğum tarihi kesin eşleşen oyuncular gösterilir. Eşleşmeyen oyuncuya değer atanmaz.'),
      for (final player in players) Builder(builder: (_) {
        final quote = values?.find(player);
        return RentalCard(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerPage(player: player, league: widget.league, api: widget.api, quote: quote))),
          child: Row(children: [PlayerPortrait(player: player), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(str(player['displayName']), style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 5),
              Text(market ? valueLabel(quote) : '${positionName(player)} · ${str(player['age'], '–')} yaş', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              if (market && quote != null) const Text('06.07.2026 arşivi', style: TextStyle(fontSize: 11)),
            ])), const Icon(Icons.chevron_right),
          ]));
      }),
    ]);
  }
}
class PlayerPortrait extends StatelessWidget {
  final Map<String, dynamic> player;
  final double size;
  const PlayerPortrait({super.key, required this.player, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final url = str(obj(player['headshot'])['href']);
    final fallback = CircleAvatar(radius: size / 2, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Text(str(player['jersey'], '–'), style: TextStyle(color: Theme.of(context).colorScheme.primary)));
    return SizedBox(width: size, height: size, child: url.isEmpty ? fallback : ClipOval(child: Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback)));
  }
}

class PlayerPage extends StatefulWidget {
  final Map<String, dynamic> player;
  final League league;
  final FootballApi api;
  final Map<String, dynamic>? quote;
  const PlayerPage({super.key, required this.player, required this.league, required this.api, this.quote});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}
class _PlayerPageState extends State<PlayerPage> {
  Feed? feed;
  String? error;
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await widget.api.player(widget.league.id, str(widget.player['id']));
      if (mounted) setState(() { feed = result; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; error = e.toString().replaceFirst('Exception: ', ''); }); }
  }
  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    final statistics = obj(feed?.data['statistics']);
    final names = arr(statistics['names']);
    final displayNames = arr(statistics['displayNames']);
    final splits = arr(statistics['splits']);
    const labels = {'starts':'İlk 11', 'foulsCommitted':'Yapılan faul', 'foulsSuffered':'Kazanılan faul', 'yellowCards':'Sarı kart', 'redCards':'Kırmızı kart', 'totalGoals':'Gol', 'goalAssists':'Asist', 'totalShots':'Şut', 'shotsOnTarget':'İsabetli şut', 'offsides':'Ofsayt', 'cleanSheet':'Gol yemeden', 'saves':'Kurtarış', 'goalsConceded':'Yenilen gol', 'appearances':'Maç', 'minutesPlayed':'Dakika'};
    return Scaffold(appBar: AppBar(title: const Text('Oyuncu profili'), actions: [IconButton(tooltip: 'İstatistikleri yenile', onPressed: loading ? null : load, icon: const Icon(Icons.refresh))]),
      body: RefreshIndicator(onRefresh: load, child: ListView(children: [
        RentalHeader(child: Column(children: [PlayerPortrait(player: p, size: 80), const SizedBox(height: 12), Text(str(p['displayName']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8), Text('${positionName(p)} · ${str(p['citizenship'], 'Ülke bilgisi yok')}'),
          const SizedBox(height: 16), Wrap(spacing: 16, runSpacing: 8, alignment: WrapAlignment.center, children: [
            Text('${str(p['age'], '–')} yaş'), Text('Forma: ${str(p['jersey'], '–')}'),
            if (str(p['dateOfBirth']).isNotEmpty) Text('Doğum: ${dayLabel(DateTime.parse(str(p['dateOfBirth'])))}'),
          ]),
        ])),
        Padding(padding: const EdgeInsets.all(16), child: RentalCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Tahmini piyasa değeri', style: TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 8), Text(valueLabel(widget.quote), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6), Text(widget.quote == null ? 'Ad ve doğum tarihiyle doğrulanmış değer bulunamadı.' : '06.07.2026 arşivi · Transfermarkt-türevli açık veri\nCanlı değer veya transfer ücreti değildir.', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('Sezon istatistikleri', style: Theme.of(context).textTheme.titleLarge)),
        if (feed != null) FeedBanner(feed: feed!),
        if (loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
        else if (error != null) EmptyPanel(icon: Icons.wifi_off, title: 'İstatistik alınamadı', message: error!, retry: load)
        else if (splits.isEmpty) const EmptyPanel(icon: Icons.bar_chart, title: 'İstatistik sunulmuyor', message: 'Kaynak bu oyuncu için sezon istatistiği paylaşmıyor.')
        else Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          for (final split in splits) RentalCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(obj(split)['displayName']), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), const SizedBox(height: 12),
            for (var i = 0; i < names.length; i++) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
              Expanded(child: Text(labels[str(names[i])] ?? (i < displayNames.length ? str(displayNames[i]) : str(names[i])))),
              Text(i < arr(obj(split)['stats']).length ? str(arr(obj(split)['stats'])[i]) : '–', style: const TextStyle(fontWeight: FontWeight.w800)),
            ])),
          ])),
        ])),
        const Padding(padding: EdgeInsets.all(20), child: Text('İstatistikler: ESPN · Sezon ve organizasyon başlıkları veri kaynağına aittir. Eksik veri sıfırla doldurulmaz.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11))),
      ])),
    );
  }
}
