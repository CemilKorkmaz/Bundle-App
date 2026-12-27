import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';
import 'players.dart';
import 'template/car_rental_theme.dart' as rental;
import 'template/rental_card.dart';

const red = Color(0xFFCC2424);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(FootballApp(preferences: prefs));
}

class FootballApp extends StatefulWidget {
  final SharedPreferences preferences;
  final FootballApi? api;
  const FootballApp({super.key, required this.preferences, this.api});
  @override
  State<FootballApp> createState() => _FootballAppState();
}
class _FootballAppState extends State<FootballApp> {
  late bool dark;
  late FootballApi api;
  late Favorites favorites;
  @override
  void initState() {
    super.initState();
    dark = widget.preferences.getBool('football.dark') ?? false;
    api = widget.api ?? FootballApi(widget.preferences);
    favorites = Favorites(widget.preferences);
  }
  Future<void> toggleTheme() async {
    setState(() => dark = !dark);
    await widget.preferences.setBool('football.dark', dark);
  }
  ThemeData makeTheme(bool dark) {
    final original = dark ? rental.DarkModeTheme() : rental.LightModeTheme();
    final scheme = ColorScheme.fromSeed(seedColor: red, brightness: dark ? Brightness.dark : Brightness.light,
      primary: dark ? Color(0xFFFF7777) : red, surface: original.primaryBackground);
    return ThemeData(useMaterial3: true, colorScheme: scheme,
      scaffoldBackgroundColor: dark ? Color(0xFF14181B) : Color(0xFFFAFAFC),
      appBarTheme: AppBarTheme(backgroundColor: original.primaryBackground, surfaceTintColor: Colors.transparent),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: original.primaryBackground, indicatorColor: dark ? Color(0xFF542A30) : original.home),
      textTheme: TextTheme(titleLarge: original.typography.titleLarge, bodyMedium: original.typography.bodyMedium),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: original.primaryBackground,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
    );
  }
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Futbol Takip', debugShowCheckedModeBanner: false,
    locale: Locale('tr'), supportedLocales: [Locale('tr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: makeTheme(false), darkTheme: makeTheme(true), themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Scoreboard(api: api, favorites: favorites, onToggleTheme: toggleTheme),
  );
}

class Scoreboard extends StatefulWidget {
  final FootballApi api;
  final Favorites favorites;
  final VoidCallback? onToggleTheme;
  const Scoreboard({super.key, required this.api, required this.favorites, this.onToggleTheme});
  @override
  State<Scoreboard> createState() => _ScoreboardState();
}
class _ScoreboardState extends State<Scoreboard> with WidgetsBindingObserver {
  int tab = 0, request = 0;
  League league = allLeague;
  League tableLeague = leagues.first;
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
    timer = Timer.periodic(Duration(seconds: 60), (_) {
      if (!loading && tab == 0 && dateKey(date) == dateKey(DateTime.now())) refresh(silent: true);
    });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) { startTimer(); if (!loading && tab != 1) refresh(silent: true); }
    else { timer?.cancel(); }
  }
  @override
  void dispose() { timer?.cancel(); WidgetsBinding.instance.removeObserver(this); widget.api.close(); super.dispose(); }
  Future<void> refresh({bool silent = false}) async {
    if (tab == 1) { await refreshFavorites(); return; }
    final token = ++request;
    final table = tab == 2;
    setState(() { if (!silent) loading = true; error = null; });
    try {
      final result = table ? await widget.api.standings(tableLeague.id) : await widget.api.fixtures(league.id, date);
      if (!mounted || token != request) return;
      final items = parseFixtures(result.data, league.id);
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
    setState(() { if (tab == 2) { tableLeague = next; } else { league = next; } feed = null; matches = []; }); refresh();
  }
  Future<void> toggle(Fixture match) async { await widget.favorites.toggle(match); if (mounted) setState(() {}); }
  Future<void> pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: date,
      firstDate: DateTime(today.year - 5), lastDate: DateTime(today.year + 2));
    if (picked != null) { setState(() { date = picked; feed = null; }); refresh(); }
  }
  void about() => showModalBottomSheet(context: context, showDragHandle: true, isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
    builder: (context) => SafeArea(child: SingleChildScrollView(child: Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 30),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Futbol Takip', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
        SizedBox(height: 12), Text('Car Rental şablonundan uyarlanmıştır.\nSürüm 1.1.0 · Bağımsız futbol takip uygulaması.'),
        SizedBox(height: 16), Text('İstatistikler: ESPN. Piyasa değerleri: 06.07.2026 tarihli Transfermarkt-türevli dcaribou arşivi; güncel değildir.\n\nVeri kaynağı: ESPN’in herkese açık futbol uç noktaları. ESPN veya Maçkolik ile resmi bir bağlantı yoktur. Veriler gecikebilir; tüm lig, kadro ve istatistikler sunulmayabilir.'),
        SizedBox(height: 12), Text('Maçlar açılışta genel listelenir, lig seçimi filtreler. Bugünün maçları ön planda 60 saniyede bir kontrol edilir. Favoriler manuel yenilenir; arka plan bildirimi gönderilmez. Çevrimdışı sonuçlar son kayıt zamanı ile işaretlenir.'),
        SizedBox(height: 12), SelectableText('https://site.api.espn.com'),
      ])))));
  @override
  Widget build(BuildContext context) {
    final favoritesTab = tab == 1;
    final table = tab == 2;
    final visible = (favoritesTab ? widget.favorites.matches : matches).where((m) => '${m.home} ${m.away}'.toLowerCase().contains(search.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: Row(children: [Icon(Icons.sports_soccer, color: red), SizedBox(width: 10), Text('Futbol Takip', style: TextStyle(fontWeight: FontWeight.w800))]),
        actions: [IconButton(tooltip: 'Veri kaynağı ve uygulama bilgisi', onPressed: about, icon: Icon(Icons.info_outline)),
          IconButton(tooltip: Theme.of(context).brightness == Brightness.dark ? 'Açık moda geç' : 'Koyu moda geç', onPressed: widget.onToggleTheme,
            icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.dark_mode : Icons.light_mode))]),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (value) {
        ++request; setState(() { tab = value; error = null; feed = null; loading = false; });
        if (value != 1) refresh();
      }, destinations: [
        NavigationDestination(icon: Icon(Icons.sports_soccer_outlined), selectedIcon: Icon(Icons.sports_soccer, color: red), label: 'Maçlar'),
        NavigationDestination(icon: Icon(Icons.star_border), selectedIcon: Icon(Icons.star, color: red), label: 'Favoriler'),
        NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events, color: red), label: 'Ligler'),
      ]),
      body: SafeArea(child: RefreshIndicator(onRefresh: refresh, child: CustomScrollView(physics: AlwaysScrollableScrollPhysics(), slivers: [
        SliverToBoxAdapter(child: RentalHeader(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SAHADAKİ HER AN', style: TextStyle(color: red, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800)),
            SizedBox(height: 7), Text(['Maç günü, her gün.', 'Senin maçların.', 'Zirve yarışı.'][tab], style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          ])), IconButton(tooltip: 'Yenile', onPressed: loading || favoritesRefreshing ? null : refresh, icon: Icon(Icons.refresh, color: red))]),
          SizedBox(height: 16),
          if (!table) TextField(onChanged: (v) => setState(() => search = v), decoration: InputDecoration(hintText: 'Takım veya maç ara', prefixIcon: Icon(Icons.search))),
          if (table) Text('Bir lig seç, puan durumunu ve sıralamayı keşfet.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]))),
        if (!favoritesTab) SliverToBoxAdapter(child: Builder(builder: (context) {
          final choices = table ? leagues : [allLeague, ...leagues];
          final selected = table ? tableLeague : league;
          return SizedBox(height: 66, child: ListView.separated(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12), scrollDirection: Axis.horizontal,
          itemCount: choices.length, separatorBuilder: (_, __) => SizedBox(width: 8),
          itemBuilder: (_, i) => ChoiceChip(label: Text(choices[i].name), selected: selected.id == choices[i].id,
            showCheckmark: false, selectedColor: red, labelStyle: TextStyle(color: selected.id == choices[i].id ? Colors.white : Theme.of(context).colorScheme.onSurfaceVariant),
            onSelected: (_) => selectLeague(choices[i])),
        )); })),
        if (!table && !favoritesTab) SliverToBoxAdapter(child: Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          IconButton(tooltip: 'Önceki gün', onPressed: () { setState(() { date = DateTime(date.year, date.month, date.day - 1); feed = null; }); refresh(); }, icon: Icon(Icons.chevron_left)),
          Expanded(child: TextButton.icon(onPressed: pickDate, icon: Icon(Icons.calendar_month, size: 18),
            label: Text('${dateKey(date) == dateKey(DateTime.now()) ? 'Bugün · ' : ''}${dayLabel(date)}'))),
          IconButton(tooltip: 'Sonraki gün', onPressed: () { setState(() { date = DateTime(date.year, date.month, date.day + 1); feed = null; }); refresh(); }, icon: Icon(Icons.chevron_right)),
        ]))),
        if (favoritesTab) SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: Text('Yıldızladığın maçlar burada saklanır. Skorları güncellemek için aşağı çek. Son kayıt, yenileme yapılana kadar değişmeyebilir.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))),
        if (favoritesRefreshing) SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (favoritesError != null) SliverToBoxAdapter(child: InfoBanner(text: favoritesError!, warning: true)),
        if (feed != null && !favoritesTab) SliverToBoxAdapter(child: FeedBanner(feed: feed!)),
        if (loading && !favoritesTab) SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
        else if (error != null && !favoritesTab) SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(icon: Icons.wifi_off, title: 'Bağlantı kurulamadı', message: error!, retry: refresh))
        else if (table && feed != null) SliverToBoxAdapter(child: StandingsView(data: feed!.data, onTeam: (team) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TeamPage(team: team, league: tableLeague, api: widget.api)))))
        else if (!table && visible.isEmpty) SliverFillRemaining(hasScrollBody: false, child: EmptyPanel(icon: favoritesTab ? Icons.star_border : Icons.sports_soccer,
          title: favoritesTab ? 'Henüz favori maçın yok' : 'Maç bulunamadı',
          message: search.isNotEmpty ? 'Aramayı değiştirerek tekrar dene.' : favoritesTab ? 'Maç kartındaki yıldıza dokunarak listene ekle.' : 'Bu tarihte ve filtrede listelenen maç yok. Başka bir gün veya lig seçebilirsin.'))
        else if (!table) SliverPadding(padding: EdgeInsets.fromLTRB(16, 12, 16, 20), sliver: SliverList.builder(itemCount: visible.length, itemBuilder: (context, i) {
          final match = visible[i];
          return MatchCard(match: match, favorite: widget.favorites.contains(match), onFavorite: () => toggle(match), onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchDetail(match: match, api: widget.api, favorites: widget.favorites)));
            if (mounted) setState(() {});
          });
        })),
        SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(18), child: Text('Kaynak: ESPN · Veriler gecikmeli olabilir', textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)))),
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
    final fallback = Icon(Icons.shield_outlined, size: size, color: Theme.of(context).colorScheme.onSurfaceVariant);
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
    Row(children: [Container(width: 6, height: 6, decoration: BoxDecoration(color: match.live ? red : Theme.of(context).colorScheme.onSurfaceVariant, shape: BoxShape.circle)),
      SizedBox(width: 6), Expanded(child: Text('${match.leagueName} · ${match.live ? 'CANLI · ' : ''}${match.status}', style: TextStyle(color: match.live ? red : Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11, fontWeight: FontWeight.w600))),
      IconButton(tooltip: favorite ? 'Favorilerden çıkar' : 'Favorilere ekle', constraints: BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: onFavorite, icon: Icon(favorite ? Icons.star : Icons.star_border, color: favorite ? red : Theme.of(context).colorScheme.onSurfaceVariant, size: 21))]),
    Padding(padding: EdgeInsets.only(bottom: 12), child: Row(children: [
      TeamLogo(match.homeLogo), SizedBox(width: 8), Expanded(child: Text(match.home, style: TextStyle(fontWeight: FontWeight.w600), maxLines: 2)),
      Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text(match.score, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
      Expanded(child: Text(match.away, textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600), maxLines: 2)), SizedBox(width: 8), TeamLogo(match.awayLogo),
    ])),
  ]));
}
class EmptyPanel extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final VoidCallback? retry;
  const EmptyPanel({super.key, required this.icon, required this.title, required this.message, this.retry});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 48, color: red), SizedBox(height: 16), Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.6)),
    if (retry != null) Padding(padding: EdgeInsets.only(top: 16), child: FilledButton(onPressed: retry, child: Text('Tekrar dene'))),
  ])));
}
class InfoBanner extends StatelessWidget {
  final String text;
  final bool warning;
  const InfoBanner({super.key, required this.text, this.warning = false});
  @override
  Widget build(BuildContext context) => Container(margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8), padding: EdgeInsets.all(12),
    decoration: BoxDecoration(color: warning ? Theme.of(context).colorScheme.tertiaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: TextStyle(fontSize: 12, height: 1.5)));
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
  final ValueChanged<Map<String, dynamic>>? onTeam;
  const StandingsView({super.key, required this.data, this.onTeam});
  List<Map<String, dynamic>> groups(Map<String, dynamic> node) {
    final own = obj(node['standings']);
    return [if (arr(own['entries']).isNotEmpty) {'name': str(node['name'], 'Puan durumu'), 'entries': own['entries']},
      for (final child in arr(node['children'])) ...groups(obj(child))];
  }
  @override
  Widget build(BuildContext context) {
    final sections = groups(data);
    if (sections.isEmpty) return EmptyPanel(icon: Icons.leaderboard_outlined, title: 'Puan durumu sunulmuyor', message: 'Veri kaynağı bu lig için sıralama sağlamıyor. Başka bir lig seçebilirsin.');
    return Padding(padding: EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(str(obj(data['season'])['displayName'], 'Güncel sezon'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)), SizedBox(height: 12),
      for (final section in sections) RentalCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(str(section['name']), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), SizedBox(height: 12),
        if (onTeam != null) ...[
          Text('Takımlar · kadroyu açmak için dokun', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
          SizedBox(height: 70, child: ListView.separated(scrollDirection: Axis.horizontal,
            itemCount: arr(section['entries']).length, separatorBuilder: (_, __) => SizedBox(width: 8),
            itemBuilder: (_, index) {
              final team = obj(obj(arr(section['entries'])[index])['team']);
              return Center(child: ActionChip(avatar: TeamLogo(str(obj(arr(team['logos']).firstOrNull)['href']), size: 22),
                label: Text(str(team['displayName'])), onPressed: () => onTeam!(team)));
            })),
        ],
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(showCheckboxColumn: false, horizontalMargin: 4, columnSpacing: 18,
          columns: ['#', 'Takım', 'O', 'G', 'B', 'M', 'AV', 'P'].map((s) => DataColumn(label: Text(s, style: TextStyle(fontWeight: FontWeight.w800)))).toList(),
          rows: arr(section['entries']).asMap().entries.map((entry) {
            final row = obj(entry.value); final team = obj(row['team']);
            String stat(String name) => str(obj(arr(row['stats']).where((e) => obj(e)['name'] == name).firstOrNull)['displayValue'], '–');
            return DataRow(onSelectChanged: onTeam == null ? null : (_) => onTeam!(team), cells: [DataCell(Text(stat('rank') == '–' ? '${entry.key + 1}' : stat('rank'))),
              DataCell(SizedBox(width: 145, child: Row(children: [TeamLogo(str(obj(arr(team['logos']).firstOrNull)['href']), size: 22), SizedBox(width: 8), Expanded(child: Text(str(team['displayName']), maxLines: 2, overflow: TextOverflow.ellipsis))])), onTap: onTeam == null ? null : () => onTeam!(team)),
              ...['gamesPlayed', 'wins', 'ties', 'losses', 'pointDifferential', 'points'].map((name) => DataCell(Text(stat(name), style: TextStyle(fontWeight: name == 'points' ? FontWeight.w800 : FontWeight.normal, color: name == 'points' ? red : null)))),
            ]);
          }).toList(),
        )),
      ])),
      Text('O: Oynanan · G: Galibiyet · B: Beraberlik\nM: Mağlubiyet · AV: Averaj · P: Puan\nTakıma dokunarak kadroyu aç. Tüm sütunlar için yatay kaydır.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, height: 1.7)),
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
      appBar: AppBar(title: Text('Maç merkezi'), actions: [IconButton(tooltip: 'Yenile', onPressed: loading ? null : load, icon: Icon(Icons.refresh)),
        IconButton(tooltip: 'Favori maç', onPressed: () async { await widget.favorites.toggle(match); if (mounted) setState(() {}); }, icon: Icon(widget.favorites.contains(match) ? Icons.star : Icons.star_border, color: red))]),
      body: Column(children: [
        RentalHeader(child: Column(children: [
          Text('${dayLabel(match.kickoff)} · ${clock(match.kickoff)}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)), SizedBox(height: 20),
          Row(children: [Expanded(child: Column(children: [TeamLogo(match.homeLogo, size: 48), SizedBox(height: 10), Text(match.home, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700))])),
            Column(children: [Text(match.score, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)), Text(match.status, style: TextStyle(color: red, fontSize: 12))]),
            Expanded(child: Column(children: [TeamLogo(match.awayLogo, size: 48), SizedBox(height: 10), Text(match.away, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700))]))]),
          if (match.venue.isNotEmpty) Padding(padding: EdgeInsets.only(top: 16), child: Text(match.venue, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
        ])),
        if (feed != null) FeedBanner(feed: feed!),
        TabBar(tabs: [Tab(text: 'Olaylar'), Tab(text: 'İstatistik'), Tab(text: 'Kadrolar')]),
        Expanded(child: loading ? Center(child: CircularProgressIndicator()) : error != null ? EmptyPanel(icon: Icons.wifi_off, title: 'Detay yüklenemedi', message: error!, retry: load) : TabBarView(children: [
          events.isEmpty ? EmptyPanel(icon: Icons.timeline, title: 'Henüz olay yok', message: 'Kaynak bu maç için gol, kart veya oyuncu değişikliği bilgisi sunmuyor.') : ListView.builder(padding: EdgeInsets.all(16), itemCount: events.length, itemBuilder: (_, i) {
            final e = obj(events[i]); final people = arr(e['participants']).map((p) => str(obj(obj(p)['athlete'])['displayName'])).where((s) => s.isNotEmpty).join(', ');
            return RentalCard(child: ListTile(contentPadding: EdgeInsets.zero, leading: Text(str(obj(e['clock'])['displayValue'], '•'), style: TextStyle(color: red, fontWeight: FontWeight.w800)),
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
    if (teams.length < 2) return EmptyPanel(icon: Icons.bar_chart, title: 'İstatistik bulunmuyor', message: 'Veri kaynağı bu maç için istatistik sağlamıyor.');
    final first = obj(teams[0]), second = obj(teams[1]);
    final stats = arr(first['statistics']);
    const names = {'possessionPct': 'Topa sahip olma', 'shotsSummary': 'Şutlar', 'shotsOnTarget': 'İsabetli şut', 'foulsCommitted': 'Faul', 'yellowCards': 'Sarı kart', 'redCards': 'Kırmızı kart', 'offsides': 'Ofsayt', 'wonCorners': 'Korner', 'saves': 'Kurtarış', 'totalShots': 'Toplam şut', 'assists': 'Asist'};
    if (stats.isEmpty) return EmptyPanel(icon: Icons.bar_chart, title: 'İstatistik bekleniyor', message: 'Kaynak henüz istatistik paylaşmadı.');
    return ListView(padding: EdgeInsets.all(16), children: [
      Text('${str(obj(first['team'])['displayName'])}  /  ${str(obj(second['team'])['displayName'])}', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)), SizedBox(height: 16),
      for (final item in stats) Builder(builder: (_) {
        final stat = obj(item); final other = obj(arr(second['statistics']).where((e) => obj(e)['name'] == stat['name']).firstOrNull);
        return RentalCard(child: Row(children: [SizedBox(width: 55, child: Text(str(stat['displayValue'], '–'), style: TextStyle(fontWeight: FontWeight.w800))),
          Expanded(child: Text(names[str(stat['name'])] ?? str(stat['label'], str(stat['name'])), textAlign: TextAlign.center)),
          SizedBox(width: 55, child: Text(str(other['displayValue'], '–'), textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800)))]));
      }),
    ]);
  }
}
class LineupsView extends StatelessWidget {
  final List<dynamic> players;
  const LineupsView({super.key, required this.players});
  @override
  Widget build(BuildContext context) {
    if (players.isEmpty || !players.any((p) => arr(obj(p)['statistics']).any((s) => arr(obj(s)['athletes']).isNotEmpty))) return EmptyPanel(icon: Icons.groups_outlined, title: 'Kadro açıklanmadı', message: 'Veri kaynağı bu maç için oyuncu listesi paylaşmadı.');
    return ListView(padding: EdgeInsets.all(16), children: [
      for (final team in players) ...[
        Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text(str(obj(obj(team)['team'])['displayName']), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        for (final group in arr(obj(team)['statistics'])) ...[
          if (str(obj(group)['name']).isNotEmpty) Padding(padding: EdgeInsets.all(8), child: Text(str(obj(group)['name']))),
          for (final row in arr(obj(group)['athletes'])) Builder(builder: (_) {
            final athlete = obj(obj(row)['athlete']);
            return RentalCard(child: Row(children: [CircleAvatar(radius: 18, backgroundColor: Color(0xFFFAE9E9), child: Text(str(athlete['jersey'], '–'), style: TextStyle(color: red, fontSize: 12))), SizedBox(width: 12),
              Expanded(child: Text(str(athlete['displayName']))), Text(str(obj(athlete['position'])['abbreviation']), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))]));
          }),
        ],
      ],
    ]);
  }
}
