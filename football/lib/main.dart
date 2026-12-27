import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'template/car_rental_theme.dart' as rental;
import 'template/rental_card.dart';

const red = Color(0xFFCC2424);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(FootballApp(preferences: prefs));
}

class FootballApp extends StatelessWidget {
  final SharedPreferences preferences;
  final FootballApi? api;
  const FootballApp({super.key, required this.preferences, this.api});
  @override
  Widget build(BuildContext context) {
    final original = rental.LightModeTheme();
    return MaterialApp(
      title: 'Futbol Takip', debugShowCheckedModeBanner: false,
      locale: const Locale('tr'), supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(useMaterial3: true, brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: original.primary, primary: original.primary, surface: original.primaryBackground),
        scaffoldBackgroundColor: const Color(0xFFFAFAFC),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
        navigationBarTheme: NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: original.home),
        textTheme: TextTheme(titleLarge: original.typography.titleLarge, bodyMedium: original.typography.bodyMedium),
        inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
      ),
      home: Scoreboard(api: api ?? FootballApi(preferences), favorites: Favorites(preferences)),
    );
  }
}

class Scoreboard extends StatefulWidget {
  final FootballApi api;
  final Favorites favorites;
  const Scoreboard({super.key, required this.api, required this.favorites});
  @override
  State<Scoreboard> createState() => _ScoreboardState();
}
class _ScoreboardState extends State<Scoreboard> with WidgetsBindingObserver {
  int tab = 0, request = 0;
  League league = leagues.first;
  DateTime date = DateTime.now();
  Feed? feed;
  List<Fixture> matches = [];
  bool loading = true, favoritesRefreshing = false;
  String? error, favoritesError;
  String search = '';
  Timer? timer;
  @override
  void initState() {
    super.initState(); WidgetsBinding.instance.addObserver(this); refresh(); startTimer();
  }
  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!loading && (tab == 0 || tab == 1) && dateKey(date) == dateKey(DateTime.now())) refresh(silent: true);
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { startTimer(); if (!loading && tab != 2) refresh(silent: true); }
    else { timer?.cancel(); }
  }
  @override
  void dispose() { timer?.cancel(); WidgetsBinding.instance.removeObserver(this); widget.api.close(); super.dispose(); }
  Future<void> refresh({bool silent = false}) async {
    if (tab == 2) { await refreshFavorites(); return; }
    final token = ++request;
    final table = tab == 3;
    setState(() { if (!silent) loading = true; error = null; });
    try {
      final result = table ? await widget.api.standings(league.id) : await widget.api.fixtures(league.id, date);
      if (!mounted || token != request) return;
      final items = arr(result.data['events']).map((e) => Fixture(obj(e), league.id)).toList();
      await widget.favorites.update(items);
      if (!mounted || token != request) return;
      setState(() { feed = result; matches = items; loading = false; });
    } catch (e) {
      if (mounted && token == request) setState(() { error = e.toString().replaceFirst('Exception: ', ''); loading = false; });
    }
  }
  Future<void> refreshFavorites() async {
    if (favoritesRefreshing) return;
    setState(() { favoritesRefreshing = true; favoritesError = null; });
    bool failed = false;
    final saved = widget.favorites.matches;
    // Query scoreboards by league and match date, not one request per match.
    final groups = <String, Fixture>{for (final m in saved) '${m.league}:${dateKey(m.kickoff)}': m};
    for (final match in groups.values) {
      try {
        final result = await widget.api.fixtures(match.league, match.kickoff);
        await widget.favorites.update(arr(result.data['events']).map((e) => Fixture(obj(e), match.league)).toList());
        if (result.cached) failed = true;
      } catch (_) { failed = true; }
    }
    if (mounted) setState(() { favoritesRefreshing = false; favoritesError = failed ? 'Bazı sonuçlar yenilenemedi. Kayıtlı skorlar gösteriliyor.' : null; });
  }
  void selectLeague(League next) {
    setState(() { league = next; feed = null; matches = []; }); refresh();
  }
  Future<void> toggle(Fixture match) async { await widget.favorites.toggle(match); if (mounted) setState(() {}); }
  Future<void> pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: date,
      firstDate: DateTime(today.year - 5), lastDate: DateTime(today.year + 2));
    if (picked != null) { setState(() { date = picked; feed = null; }); refresh(); }
  }
  void about() => showModalBottomSheet(context: context, showDragHandle: true,
    builder: (context) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 30),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Futbol Takip', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        SizedBox(height: 12), Text('Car Rental şablonundan uyarlanmıştır.\nSürüm 1.0.0 · Bağımsız futbol takip uygulaması.'),
        SizedBox(height: 16), Text('Veri kaynağı: ESPN’in herkese açık futbol uç noktaları. ESPN veya Maçkolik ile resmi bir bağlantı yoktur. Veriler gecikebilir; tüm lig, kadro ve istatistikler sunulmayabilir.'),
        SizedBox(height: 12), Text('Bugünün maçları uygulama ön plandayken 60 saniyede bir kontrol edilir. Favoriler manuel yenilenir; arka plan bildirimi gönderilmez. Çevrimdışı sonuçlar son kayıt zamanı ile işaretlenir.'),
        SizedBox(height: 12), SelectableText('https://site.api.espn.com'),
      ]))));
  @override
  Widget build(BuildContext context) {
    final favoritesTab = tab == 2;
    final table = tab == 3;
    final visible = (favoritesTab ? widget.favorites.matches : matches).where((m) => (tab != 1 || m.live) &&
      '${m.home} ${m.away}'.toLowerCase().contains(search.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Row(children: [Icon(Icons.sports_soccer, color: red), SizedBox(width: 10), Text('Futbol Takip', style: TextStyle(fontWeight: FontWeight.w800))]),
        actions: [IconButton(tooltip: 'Veri kaynağı ve uygulama bilgisi', onPressed: about, icon: const Icon(Icons.info_outline))]),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (value) {
        ++request; setState(() { tab = value; error = null; feed = null; loading = false; });
        if (value != 2) refresh();
      }, destinations: const [
        NavigationDestination(icon: Icon(Icons.sports_soccer_outlined), selectedIcon: Icon(Icons.sports_soccer, color: red), label: 'Maçlar'),
        NavigationDestination(icon: Icon(Icons.sensors), selectedIcon: Icon(Icons.sensors, color: red), label: 'Canlı'),
        NavigationDestination(icon: Icon(Icons.star_border), selectedIcon: Icon(Icons.star, color: red), label: 'Favoriler'),
        NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events, color: red), label: 'Ligler'),
      ]),
      body: SafeArea(child: RefreshIndicator(onRefresh: refresh, child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: RentalHeader(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('SAHADAKİ HER AN', style: TextStyle(color: red, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7), Text(['Maç günü, her gün.', 'Oyun devam ediyor.', 'Senin maçların.', 'Zirve yarışı.'][tab], style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          ])), IconButton(tooltip: 'Yenile', onPressed: loading || favoritesRefreshing ? null : refresh, icon: const Icon(Icons.refresh, color: red))]),
          const SizedBox(height: 16),
          if (!table) TextField(onChanged: (v) => setState(() => search = v), decoration: const InputDecoration(hintText: 'Takım veya maç ara', prefixIcon: Icon(Icons.search))),
          if (table) const Text('Bir lig seç, puan durumunu ve sıralamayı keşfet.', style: TextStyle(color: Color(0xFF696969))),
        ]))),
        if (!favoritesTab) SliverToBoxAdapter(child: SizedBox(height: 66, child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), scrollDirection: Axis.horizontal,
          itemCount: leagues.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => ChoiceChip(label: Text(leagues[i].name), selected: league.id == leagues[i].id,
            showCheckmark: false, selectedColor: red, labelStyle: TextStyle(color: league.id == leagues[i].id ? Colors.white : Colors.black87),
            onSelected: (_) => selectLeague(leagues[i])),
        ))),
        if (!table && !favoritesTab) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          IconButton(tooltip: 'Önceki gün', onPressed: () { setState(() { date = DateTime(date.year, date.month, date.day - 1); feed = null; }); refresh(); }, icon: const Icon(Icons.chevron_left)),
          Expanded(child: TextButton.icon(onPressed: pickDate, icon: const Icon(Icons.calendar_month, size: 18),
            label: Text('${dateKey(date) == dateKey(DateTime.now()) ? 'Bugün · ' : ''}${dayLabel(date)}'))),
          IconButton(tooltip: 'Sonraki gün', onPressed: () { setState(() { date = DateTime(date.year, date.month, date.day + 1); feed = null; }); refresh(); }, icon: const Icon(Icons.chevron_right)),
        ]))),
        if (favoritesTab) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: Text('Yıldızladığın maçlar burada saklanır. Skorları güncellemek için aşağı çek. Son kayıt, yenileme yapılana kadar değişmeyebilir.', style: TextStyle(color: Colors.black54)))),
        if (favoritesRefreshing) const SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (favoritesError != null) SliverToBoxAdapter(child: InfoBanner(text: favoritesError!, warning: true)),
        if (feed != null && !favoritesTab) SliverToBoxAdapter(child: FeedBanner(feed: feed!)),
        if (loading && !favoritesTab) const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
        else if (error != null && !favoritesTab) SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(icon: Icons.wifi_off, title: 'Bağlantı kurulamadı', message: error!, retry: refresh))
        else if (table && feed != null) SliverToBoxAdapter(child: StandingsView(data: feed!.data))
        else if (!table && visible.isEmpty) SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(icon: favoritesTab ? Icons.star_border : Icons.sports_soccer,
          title: favoritesTab ? 'Henüz favori maçın yok' : tab == 1 ? 'Canlı maç bulunmuyor' : 'Maç bulunamadı',
          message: search.isNotEmpty ? 'Aramayı değiştirerek tekrar dene.' : favoritesTab ? 'Maç kartındaki yıldıza dokunarak listene ekle.' : 'Seçili lig ve tarihte listelenen maç yok. Başka bir gün veya lig seçebilirsin.'))
        else if (!table) SliverPadding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 20), sliver: SliverList.builder(itemCount: visible.length, itemBuilder: (context, i) {
          final match = visible[i];
          return MatchCard(match: match, favorite: widget.favorites.contains(match), onFavorite: () => toggle(match), onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchDetail(match: match, api: widget.api, favorites: widget.favorites)));
            if (mounted) setState(() {});
          });
        })),
        const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(18), child: Text('Kaynak: ESPN · Veriler gecikmeli olabilir', textAlign: TextAlign.center, style: TextStyle(color: Colors.black45, fontSize: 11)))),
      ]))),
    );
  }
}

class TeamLogo extends StatelessWidget {
  final String url;
  final double size;
  const TeamLogo(this.url, {super.key, this.size = 30});
  @override
  Widget build(BuildContext context) {
    final fallback = Icon(Icons.shield_outlined, size: size, color: Colors.black38);
    return SizedBox(width: size, height: size, child: url.isEmpty ? fallback : Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback));
  }
}
class MatchCard extends StatelessWidget {
  final Fixture match;
  final bool favorite;
  final VoidCallback onFavorite, onTap;
  const MatchCard({super.key, required this.match, required this.favorite, required this.onFavorite, required this.onTap});
  @override
  Widget build(BuildContext context) => RentalCard(onTap: onTap, child: Column(children: [
    Row(children: [Container(width: 6, height: 6, decoration: BoxDecoration(color: match.live ? red : Colors.black26, shape: BoxShape.circle)),
      const SizedBox(width: 6), Expanded(child: Text('${leagues.where((l) => l.id == match.league).firstOrNull?.name ?? match.league} · ${match.status}', style: TextStyle(color: match.live ? red : Colors.black54, fontSize: 11, fontWeight: FontWeight.w600))),
      IconButton(tooltip: favorite ? 'Favorilerden çıkar' : 'Favorilere ekle', constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: onFavorite, icon: Icon(favorite ? Icons.star : Icons.star_border, color: favorite ? red : Colors.black38, size: 21))]),
    Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [
      TeamLogo(match.homeLogo), const SizedBox(width: 8), Expanded(child: Text(match.home, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2)),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(match.score, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
      Expanded(child: Text(match.away, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2)), const SizedBox(width: 8), TeamLogo(match.awayLogo),
    ])),
  ]));
}
class EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final VoidCallback? retry;
  const EmptyPanel({super.key, required this.icon, required this.title, required this.message, this.retry});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 48, color: red), const SizedBox(height: 16), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, height: 1.6)),
    if (retry != null) Padding(padding: const EdgeInsets.only(top: 16), child: FilledButton(onPressed: retry, child: const Text('Tekrar dene'))),
  ])));
}
class InfoBanner extends StatelessWidget {
  final String text;
  final bool warning;
  const InfoBanner({super.key, required this.text, this.warning = false});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: warning ? const Color(0xFFFFF3DD) : const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: const TextStyle(fontSize: 12, height: 1.5)));
}
class FeedBanner extends StatelessWidget {
  final Feed feed;
  const FeedBanner({super.key, required this.feed});
  @override
  Widget build(BuildContext context) => InfoBanner(warning: feed.cached,
    text: '${feed.cached ? 'ÇEVRİMDIŞI · Kayıtlı veri' : 'ESPN · Son güncelleme'}: ${dayLabel(feed.updated)} ${clock(feed.updated)}${feed.cached ? '\nBu skorlar güncel olmayabilir. Yeniden denemek için aşağı çek.' : ''}');
}

class StandingsView extends StatelessWidget {
  final Map<String, dynamic> data;
  const StandingsView({super.key, required this.data});
  List<Map<String, dynamic>> groups(Map<String, dynamic> node) {
    final own = obj(node['standings']);
    return [if (arr(own['entries']).isNotEmpty) {'name': str(node['name'], 'Puan durumu'), 'entries': own['entries']},
      for (final child in arr(node['children'])) ...groups(obj(child))];
  }
  @override
  Widget build(BuildContext context) {
    final sections = groups(data);
    if (sections.isEmpty) return const EmptyPanel(icon: Icons.leaderboard_outlined, title: 'Puan durumu sunulmuyor', message: 'Veri kaynağı bu lig için sıralama sağlamıyor. Başka bir lig seçebilirsin.');
    return Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(str(obj(data['season'])['displayName'], 'Güncel sezon'), style: const TextStyle(color: Colors.black54)), const SizedBox(height: 12),
      for (final section in sections) RentalCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(str(section['name']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), const SizedBox(height: 12),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(horizontalMargin: 4, columnSpacing: 18,
          columns: const ['#', 'Takım', 'O', 'G', 'B', 'M', 'AV', 'P'].map((s) => DataColumn(label: Text(s, style: const TextStyle(fontWeight: FontWeight.w800)))).toList(),
          rows: arr(section['entries']).asMap().entries.map((entry) {
            final row = obj(entry.value); final team = obj(row['team']);
            String stat(String name) => str(obj(arr(row['stats']).where((e) => obj(e)['name'] == name).firstOrNull)['displayValue'], '–');
            return DataRow(cells: [DataCell(Text(stat('rank') == '–' ? '${entry.key + 1}' : stat('rank'))),
              DataCell(SizedBox(width: 145, child: Row(children: [TeamLogo(str(obj(arr(team['logos']).firstOrNull)['href']), size: 22), const SizedBox(width: 8), Expanded(child: Text(str(team['displayName']), maxLines: 2, overflow: TextOverflow.ellipsis))]))),
              ...['gamesPlayed', 'wins', 'ties', 'losses', 'pointDifferential', 'points'].map((name) => DataCell(Text(stat(name), style: TextStyle(fontWeight: name == 'points' ? FontWeight.w800 : FontWeight.normal, color: name == 'points' ? red : null)))),
            ]);
          }).toList(),
        )),
      ])),
      const Text('O: Oynanan · G: Galibiyet · B: Beraberlik\nM: Mağlubiyet · AV: Averaj · P: Puan\nTüm sütunlar için tabloyu yatay kaydır.', style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.7)),
    ]));
  }
}

class MatchDetail extends StatefulWidget {
  final Fixture match;
  final FootballApi api;
  final Favorites favorites;
  const MatchDetail({super.key, required this.match, required this.api, required this.favorites});
  @override
  State<MatchDetail> createState() => _MatchDetailState();
}
class _MatchDetailState extends State<MatchDetail> {
  Feed? feed;
  String? error;
  bool loading = true;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await widget.api.summary(widget.match);
      final event = obj(result.data['header']);
      if (event.containsKey('competitions') && event.containsKey('id')) await widget.favorites.update([Fixture(event, widget.match.league)]);
      if (mounted) setState(() { feed = result; loading = false; });
    } catch (e) { if (mounted) setState(() { error = e.toString().replaceFirst('Exception: ', ''); loading = false; }); }
  }
  @override
  Widget build(BuildContext context) {
    final data = feed?.data ?? <String, dynamic>{};
    final header = obj(data['header']);
    final match = header.containsKey('competitions') ? Fixture(header, widget.match.league) : widget.match;
    final box = obj(data['boxscore']);
    final teams = arr(box['players']).isNotEmpty ? arr(box['players']) : arr(box['teams']);
    final events = arr(data['keyEvents']).isNotEmpty ? arr(data['keyEvents']) : arr(data['scoringPlays']);
    return DefaultTabController(length: 3, child: Scaffold(
      appBar: AppBar(title: const Text('Maç merkezi'), actions: [IconButton(tooltip: 'Yenile', onPressed: loading ? null : load, icon: const Icon(Icons.refresh)),
        IconButton(tooltip: 'Favori maç', onPressed: () async { await widget.favorites.toggle(match); if (mounted) setState(() {}); }, icon: Icon(widget.favorites.contains(match) ? Icons.star : Icons.star_border, color: red))]),
      body: Column(children: [
        RentalHeader(child: Column(children: [
          Text('${dayLabel(match.kickoff)} · ${clock(match.kickoff)}', style: const TextStyle(color: Colors.black54)), const SizedBox(height: 20),
          Row(children: [Expanded(child: Column(children: [TeamLogo(match.homeLogo, size: 48), const SizedBox(height: 10), Text(match.home, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))])),
            Column(children: [Text(match.score, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)), Text(match.status, style: const TextStyle(color: red, fontSize: 12))]),
            Expanded(child: Column(children: [TeamLogo(match.awayLogo, size: 48), const SizedBox(height: 10), Text(match.away, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))]))]),
          if (match.venue.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Text(match.venue, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54))),
        ])),
        if (feed != null) FeedBanner(feed: feed!),
        const TabBar(tabs: [Tab(text: 'Olaylar'), Tab(text: 'İstatistik'), Tab(text: 'Kadrolar')]),
        Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null ? EmptyPanel(icon: Icons.wifi_off, title: 'Detay yüklenemedi', message: error!, retry: load) : TabBarView(children: [
          events.isEmpty ? const EmptyPanel(icon: Icons.timeline, title: 'Henüz olay yok', message: 'Kaynak bu maç için gol, kart veya oyuncu değişikliği bilgisi sunmuyor.') : ListView.builder(padding: const EdgeInsets.all(16), itemCount: events.length, itemBuilder: (_, i) {
            final e = obj(events[i]); final people = arr(e['participants']).map((p) => str(obj(obj(p)['athlete'])['displayName'])).where((s) => s.isNotEmpty).join(', ');
            return RentalCard(child: ListTile(contentPadding: EdgeInsets.zero, leading: Text(str(obj(e['clock'])['displayValue'], '•'), style: const TextStyle(color: red, fontWeight: FontWeight.w800)),
              title: Text(str(obj(e['type'])['text'], str(e['text'], 'Maç olayı'))), subtitle: people.isEmpty ? null : Text(people)));
          }),
          StatisticsView(teams: teams), LineupsView(players: arr(box['players'])),
        ])),
      ]),
    ));
  }
}
class StatisticsView extends StatelessWidget {
  final List<dynamic> teams;
  const StatisticsView({super.key, required this.teams});
  @override
  Widget build(BuildContext context) {
    if (teams.length < 2) return const EmptyPanel(icon: Icons.bar_chart, title: 'İstatistik bulunmuyor', message: 'Veri kaynağı bu maç için istatistik sağlamıyor.');
    final first = obj(teams[0]), second = obj(teams[1]);
    final stats = arr(first['statistics']);
    const names = {'possessionPct': 'Topa sahip olma', 'shotsSummary': 'Şutlar', 'shotsOnTarget': 'İsabetli şut', 'foulsCommitted': 'Faul', 'yellowCards': 'Sarı kart', 'redCards': 'Kırmızı kart', 'offsides': 'Ofsayt', 'wonCorners': 'Korner', 'saves': 'Kurtarış', 'totalShots': 'Toplam şut', 'assists': 'Asist'};
    if (stats.isEmpty) return const EmptyPanel(icon: Icons.bar_chart, title: 'İstatistik bekleniyor', message: 'Kaynak henüz istatistik paylaşmadı.');
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('${str(obj(first['team'])['displayName'])}  /  ${str(obj(second['team'])['displayName'])}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)), const SizedBox(height: 16),
      for (final item in stats) Builder(builder: (_) {
        final stat = obj(item); final other = obj(arr(second['statistics']).where((e) => obj(e)['name'] == stat['name']).firstOrNull);
        return RentalCard(child: Row(children: [SizedBox(width: 55, child: Text(str(stat['displayValue'], '–'), style: const TextStyle(fontWeight: FontWeight.w800))),
          Expanded(child: Text(names[str(stat['name'])] ?? str(stat['label'], str(stat['name'])), textAlign: TextAlign.center)),
          SizedBox(width: 55, child: Text(str(other['displayValue'], '–'), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800)))]));
      }),
    ]);
  }
}
class LineupsView extends StatelessWidget {
  final List<dynamic> players;
  const LineupsView({super.key, required this.players});
  @override
  Widget build(BuildContext context) {
    if (players.isEmpty || !players.any((p) => arr(obj(p)['statistics']).any((s) => arr(obj(s)['athletes']).isNotEmpty))) return const EmptyPanel(icon: Icons.groups_outlined, title: 'Kadro açıklanmadı', message: 'Veri kaynağı bu maç için oyuncu listesi paylaşmadı.');
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final team in players) ...[
        Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(str(obj(obj(team)['team'])['displayName']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        for (final group in arr(obj(team)['statistics'])) ...[
          if (str(obj(group)['name']).isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(str(obj(group)['name']))),
          for (final row in arr(obj(group)['athletes'])) Builder(builder: (_) {
            final athlete = obj(obj(row)['athlete']);
            return RentalCard(child: Row(children: [CircleAvatar(radius: 18, backgroundColor: const Color(0xFFFAE9E9), child: Text(str(athlete['jersey'], '–'), style: const TextStyle(color: red, fontSize: 12))), const SizedBox(width: 12),
              Expanded(child: Text(str(athlete['displayName']))), Text(str(obj(athlete['position'])['abbreviation']), style: const TextStyle(color: Colors.black54))]));
          }),
        ],
      ],
    ]);
  }
}
