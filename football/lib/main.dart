import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await cleanLegacyData(prefs);
  runApp(FootballApp(preferences: prefs));
}

/// Original first-party interface, independent of the unverified Car Rental
/// template. No logos, portraits, remote fonts, provider code or network calls.
class FootballApp extends StatefulWidget {
  final SharedPreferences preferences;
  const FootballApp({super.key, required this.preferences});
  @override
  State<FootballApp> createState() => _FootballAppState();
}
class _FootballAppState extends State<FootballApp> {
  late bool dark;
  @override
  void initState() { super.initState(); dark = widget.preferences.getBool('football.dark') ?? false; }
  Future<void> toggle() async {
    setState(() => dark = !dark);
    await widget.preferences.setBool('football.dark', dark);
  }
  ThemeData theme(Brightness brightness) => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF136F63), brightness: brightness),
    cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(vertical: 7)),
  );
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Futbol Takip', debugShowCheckedModeBanner: false,
    locale: const Locale('tr'), supportedLocales: const [Locale('tr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: theme(Brightness.light), darkTheme: theme(Brightness.dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Home(prefs: widget.preferences, onTheme: toggle),
  );
}
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(width: double.infinity,
    color: Theme.of(context).colorScheme.secondaryContainer,
    padding: const EdgeInsets.all(14), child: const Text(notice, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600)));
}
class DemoPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const DemoPage({super.key, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(title)),
    body: Column(children: [const DemoBanner(), Expanded(child: ListView(padding: const EdgeInsets.all(16), children: children))]));
}
class Home extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback onTheme;
  const Home({super.key, required this.prefs, required this.onTheme});
  @override
  State<Home> createState() => _HomeState();
}
class _HomeState extends State<Home> {
  int tab = 0;
  String selected = 'Tümü', search = '';
  DateTime day = DateTime.now();
  late DemoFavorites favorites;
  @override
  void initState() { super.initState(); favorites = DemoFavorites(widget.prefs); }
  void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  void about() => showModalBottomSheet(context: context, showDragHandle: true, builder: (_) => const SafeArea(child: SingleChildScrollView(
    padding: EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Futbol Takip · Çevrimdışı demo', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)), SizedBox(height: 14),
      Text('v1.2.0\nBu sürüm internete bağlanmaz. Takımlar, oyuncular, ligler, skorlar ve istatistikler yalnızca arayüzü denemek için oluşturulmuş kurgusal örneklerdir. Gerçek organizasyonlarla ilişki iddia edilmez.'),
      SizedBox(height: 14), Text('Gerçek maç takibi ve oyuncu piyasa değeri bu sürümde sunulmaz. Canlı veri ancak kullanım ve dağıtım hakları doğrulanmış bir kaynakla ayrıca etkinleştirilebilir.'),
      SizedBox(height: 14), Text('Yerelde yalnızca tema tercihi ve örnek favoriler tutulur. Reklam, analitik, hesap veya bildirim servisi yoktur. Eski sürümden kalan sağlayıcı önbelleği ve gerçek maç favorileri temizlenir.'),
    ]))));
  @override
  Widget build(BuildContext context) {
    final visible = matches.where((m) => (selected == 'Tümü' || m.league == selected) && (tab != 1 || favorites.ids.contains(m.id)) && '${m.home} ${m.away}'.toLowerCase().contains(search.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Futbol Takip'), actions: [
        IconButton(tooltip: 'Uygulama bilgisi', onPressed: about, icon: const Icon(Icons.info_outline)),
        IconButton(tooltip: Theme.of(context).brightness == Brightness.dark ? 'Açık moda geç' : 'Koyu moda geç', onPressed: widget.onTheme,
          icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.dark_mode : Icons.light_mode)),
      ]),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v), destinations: const [
        NavigationDestination(icon: Icon(Icons.sports_soccer), label: 'Maçlar'), NavigationDestination(icon: Icon(Icons.star_border), label: 'Favoriler'), NavigationDestination(icon: Icon(Icons.emoji_events_outlined), label: 'Ligler'),
      ]),
      body: Column(children: [const DemoBanner(), Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(['Maç örnekleri', 'Örnek favorilerin', 'Lig örnekleri'][tab], style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        if (tab != 2) ...[
          TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Örnek takım ara'), onChanged: (v) => setState(() => search = v)),
          Wrap(spacing: 8, children: competitions.map((l) => ChoiceChip(label: Text(l), selected: selected == l, onSelected: (_) => setState(() => selected = l))).toList()),
          Row(children: [
            IconButton(tooltip: 'Önceki örnek gün', onPressed: () => setState(() => day = DateTime(day.year, day.month, day.day - 1)), icon: const Icon(Icons.chevron_left)),
            Expanded(child: Text('Örnek takvim · ${dayLabel(day)}', textAlign: TextAlign.center)),
            IconButton(tooltip: 'Sonraki örnek gün', onPressed: () => setState(() => day = DateTime(day.year, day.month, day.day + 1)), icon: const Icon(Icons.chevron_right)),
          ]),
          const Text('Tarih değişimi yalnızca takvim arayüzünü gösterir; aşağıdaki örnekler gerçek bir tarihe bağlı değildir.'),
          for (final match in visible) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            Row(children: [Expanded(child: Text('${match.league} · ${match.status}')), IconButton(tooltip: favorites.ids.contains(match.id) ? 'Örnek favoriden çıkar' : 'Örnek favoriye ekle',
              onPressed: () async { await favorites.toggle(match.id); if (mounted) setState(() {}); }, icon: Icon(favorites.ids.contains(match.id) ? Icons.star : Icons.star_border))]),
            ListTile(contentPadding: EdgeInsets.zero, title: Text('${match.home} — ${match.away}'), subtitle: const Text('Kurgusal maç detayını aç'), trailing: Text(match.score, style: const TextStyle(fontWeight: FontWeight.bold)), onTap: () => open(matchDetail(match))),
          ])))),
          if (visible.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Text('Eşleşen örnek maç yok. Filtreyi değiştir veya bir örneği favoriye ekle.')),
        ] else ...[
          const Text('Lig seç → örnek takım → örnek oyuncu'),
          for (final league in competitions.skip(1)) Card(child: ListTile(leading: const Icon(Icons.sports_soccer), title: Text(league), trailing: const Icon(Icons.chevron_right), onTap: () => open(leaguePage(league)))),
        ],
        const SizedBox(height: 20), const Text('Ücretsiz çevrimdışı arayüz demosu · Canlı sonuç hizmeti değildir.', textAlign: TextAlign.center),
      ]))]),
    );
  }
  Widget matchDetail(DemoMatch m) => DemoPage(title: 'Örnek maç detayı', children: [
    Text('${m.home} — ${m.away}', style: const TextStyle(fontSize: 23)), const SizedBox(height: 12), Text(m.score, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
    const Text('Simülasyon: 62. dakika, örnek gol olayı.'), const Divider(), const Text('Örnek istatistik: Topa sahip olma %55 / %45 · Şut 8 / 6'),
  ]);
  Widget leaguePage(String league) => DemoPage(title: league, children: [
    const Text('Kurgusal puan durumu', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    for (var i = 0; i < clubNames.length; i++) Card(child: ListTile(leading: Text('${i + 1}'), title: Text(clubNames[i]), subtitle: Text('Örnek puan: ${12 - i * 2}'), trailing: const Icon(Icons.chevron_right), onTap: () => open(teamPage(clubNames[i])))),
  ]);
  Widget teamPage(String team) => DefaultTabController(length: 2, child: Scaffold(appBar: AppBar(title: Text(team), bottom: const TabBar(tabs: [Tab(text: 'Oyuncular'), Tab(text: 'Değerler')])), body: Column(children: [const DemoBanner(), Expanded(child: TabBarView(children: [
    ListView(padding: const EdgeInsets.all(16), children: [for (var i = 0; i < playerNames.length; i++) Card(child: ListTile(leading: const Icon(Icons.person_outline), title: Text(playerNames[i]), subtitle: Text(['Kaleci', 'Defans', 'Orta saha', 'Forvet'][i]), trailing: const Icon(Icons.chevron_right), onTap: () => open(playerPage(playerNames[i]))))]),
    const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Oyuncu piyasa değeri sunulmuyor. Kullanım izni doğrulanmamış finansal tahmin veya arşiv verisi bu sürümde yer almıyor.', textAlign: TextAlign.center))),
  ]))])));
  Widget playerPage(String player) => DemoPage(title: 'Örnek oyuncu profili', children: [
    const Icon(Icons.person_outline, size: 64), Text(player, style: const TextStyle(fontSize: 24)), const SizedBox(height: 20),
    const Text('Kurgusal sezon istatistikleri', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    for (final entry in const {'Örnek maç': '10', 'Örnek gol': '3', 'Örnek asist': '2'}.entries) ListTile(title: Text(entry.key), trailing: Text(entry.value)),
    const Text('Bu sayılar gerçek bir futbolcuya ait değildir. Oyuncu fotoğrafı, piyasa değeri veya internetten alınmış biyografi bulunmaz.'),
  ]);
}
