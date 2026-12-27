import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bundle_runtime/runtime.dart' as runtime;
import 'generated_catalog.dart';
import 'template_entry.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final previousErrorHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exception is! runtime.TemplateExit) previousErrorHandler?.call(details);
  };
  runApp(const BundleGallery());
}

const navy = Color(0xFF11263B);
const teal = Color(0xFF047A72);
const paper = Color(0xFFF5F6F8);

class BundleGallery extends StatefulWidget {
  const BundleGallery({super.key});
  @override
  State<BundleGallery> createState() => _BundleGalleryState();
}

class _BundleGalleryState extends State<BundleGallery> {
  TemplateEntry? selected;
  Widget? content;
  String? error;
  String query = '';
  String category = 'Tümü';
  bool onlyFavorites = false;
  final favorites = <String>{};
  int generation = 0;

  @override
  void initState() {
    super.initState();
    runtime.onReturnToGallery = home;
    runtime.onTemplateMounted = (id, widget, launchGeneration) {
      if (mounted && selected?.id == id && launchGeneration == generation) setState(() { content = widget; error = null; });
    };
    SharedPreferences.getInstance().then((preferences) {
      if (mounted) setState(() => favorites.addAll(preferences.getStringList('gallery.favorites') ?? []));
    });
  }

  Future<void> favorite(String id) async {
    setState(() { if (!favorites.remove(id)) favorites.add(id); });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList('gallery.favorites', favorites.toList());
  }

  Future<void> open(TemplateEntry template) async {
    final token = ++generation;
    setState(() { selected = template; content = null; error = null; });
    // Dispose the old Navigator/controllers before starting another GetMaterialApp.
    await WidgetsBinding.instance.endOfFrame;
    Get.reset();
    if (!mounted || generation != token) return;
    runZonedGuarded(() {
      template.launch();
    }, (exception, stack) {
      if (exception is runtime.TemplateExit) return;
      debugPrint('Template ${template.id}: $exception\n$stack');
      if (mounted && generation == token) setState(() => error = exception.toString());
    }, zoneValues: {'bundleGalleryGeneration': token});
    Future<void>.delayed(const Duration(seconds: 25), () {
      if (mounted && generation == token && content == null && error == null) {
        setState(() => error = 'Şablon başlatılamadı. Galeriye dönüp tekrar deneyebilirsin.');
      }
    });
  }

  Future<void> home() async {
    generation++;
    setState(() { selected = null; content = null; error = null; });
    await WidgetsBinding.instance.endOfFrame;
    Get.reset();
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  }

  @override
  void dispose() {
    runtime.onTemplateMounted = null;
    runtime.onReturnToGallery = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (selected != null) {
      final template = selected!;
      return Directionality(textDirection: TextDirection.ltr, child: Stack(fit: StackFit.expand, children: [
        if (content != null && error == null) KeyedSubtree(key: ValueKey(template.id), child: content!)
        else MaterialApp(debugShowCheckedModeBanner: false, theme: galleryTheme(), home: Scaffold(
          backgroundColor: paper,
          body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(template.icon, size: 56, color: teal),
            const SizedBox(height: 20),
            Text(template.title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            if (error == null) ...[const CircularProgressIndicator(color: teal), const SizedBox(height: 18), const Text('Gerçek şablon hazırlanıyor…')]
            else ...[Text(error!, textAlign: TextAlign.center, maxLines: 8, overflow: TextOverflow.ellipsis), const SizedBox(height: 20), FilledButton(onPressed: () => open(template), child: const Text('Tekrar dene'))],
          ]))),
        )),
        Positioned(right: 12, bottom: MediaQuery.paddingOf(context).bottom + 12, child: Material(
          color: navy, borderRadius: BorderRadius.circular(30), elevation: 8,
          child: InkWell(onTap: home, borderRadius: BorderRadius.circular(30), child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
            child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.apps_rounded, color: Colors.white, size: 20), const SizedBox(width: 9), Text('Galeriye dön', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))]),
          )),
        )),
      ]));
    }
    return MaterialApp(debugShowCheckedModeBanner: false, title: 'Bundle Galeri', theme: galleryTheme(), home: Builder(builder: (context) {
      final needle = normalize(query);
      final visible = templates.where((t) => (category == 'Tümü' || t.category == category) && (!onlyFavorites || favorites.contains(t.id)) && normalize('${t.title} ${t.description} ${t.category}').contains(needle)).toList();
      return Scaffold(backgroundColor: paper, body: SafeArea(child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Container(color: navy, padding: const EdgeInsets.fromLTRB(24, 24, 24, 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.grid_view_rounded, color: Color(0xFF7DE5CE), size: 23)), const SizedBox(width: 12), const Text('BUNDLE / GALERİ', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)), const Spacer(), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: const Color(0xFF244356), borderRadius: BorderRadius.circular(20)), child: Text('${templates.length} DEMO', style: const TextStyle(color: Color(0xFF9FE5D7), fontSize: 11, fontWeight: FontWeight.w800)))]),
          const SizedBox(height: 28),
          const Text('Bir galeri.\n37 farklı deneyim.', style: TextStyle(fontSize: 34, height: 1.13, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1.3)),
          const SizedBox(height: 12),
          const Text('Şablonunu seç, ekranlarını gez, favorilerine ekle.\nHepsi bu uygulamanın içinde.', style: TextStyle(color: Color(0xFFBDCBD5), fontSize: 14, height: 1.6)),
          const SizedBox(height: 24),
          TextField(onChanged: (value) => setState(() => query = value), style: const TextStyle(color: navy), decoration: InputDecoration(hintText: 'Bir şablon ara…', prefixIcon: const Icon(Icons.search_rounded, color: teal), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none), contentPadding: const EdgeInsets.all(16))),
        ]))),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 19, bottom: 6), child: SizedBox(height: 39, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
          for (final label in ['Tümü', 'Mağaza', 'Hizmet', 'Yaşam', 'Finans', 'Medya', 'Eğitim']) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(label), selected: category == label, onSelected: (_) => setState(() => category = label), showCheckmark: false, selectedColor: teal, backgroundColor: Colors.white, labelStyle: TextStyle(color: category == label ? Colors.white : navy, fontWeight: FontWeight.w600), side: BorderSide.none, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)))),
        ])))),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(24, 12, 18, 13), child: Row(children: [Text('${visible.length} şablon keşfet', style: const TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 17)), const Spacer(), TextButton.icon(onPressed: () => setState(() => onlyFavorites = !onlyFavorites), icon: Icon(onlyFavorites ? Icons.bookmark : Icons.bookmark_border, size: 19), label: const Text('Favoriler'), style: TextButton.styleFrom(foregroundColor: onlyFavorites ? teal : Colors.blueGrey))]))),
        if (visible.isEmpty) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Bu seçimle eşleşen bir şablon yok.')))),
        SliverPadding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), sliver: SliverLayoutBuilder(builder: (context, constraints) => SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: constraints.crossAxisExtent > 720 ? 3 : 2, mainAxisSpacing: 13, crossAxisSpacing: 13, mainAxisExtent: 219),
          delegate: SliverChildBuilderDelegate((context, index) {
            final t = visible[index];
            final colors = [const Color(0xFFE2F3EB), const Color(0xFFEEE8F8), const Color(0xFFFFEFDC), const Color(0xFFE2EEF8)];
            return Material(color: Colors.white, borderRadius: BorderRadius.circular(20), child: InkWell(onTap: () => open(t), borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Container(width: 43, height: 43, decoration: BoxDecoration(color: colors[templates.indexOf(t) % colors.length], borderRadius: BorderRadius.circular(13)), child: Icon(t.icon, color: navy, size: 24)), const Spacer(), GestureDetector(onTap: () => favorite(t.id), child: Padding(padding: const EdgeInsets.all(4), child: Icon(favorites.contains(t.id) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 21, color: favorites.contains(t.id) ? teal : const Color(0xFFAEBAC4))))]),
              const SizedBox(height: 13),
              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, color: navy, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(t.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Color(0xFF72818D), height: 1.45)),
              const Spacer(),
              Row(children: [Text(t.category.toUpperCase(), style: const TextStyle(fontSize: 9, letterSpacing: .9, fontWeight: FontWeight.w700, color: teal)), const Spacer(), const Icon(Icons.arrow_forward_rounded, color: teal, size: 18)]),
            ]))));
          }, childCount: visible.length),
        ))),
        const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 24), child: Text('Demo galerisi · Gerçek ödeme ve hesap işlemleri için servis yapılandırması gerekebilir.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, height: 1.6, color: Color(0xFF8896A0))))),
      ])));
    }));
  }
}

String normalize(String value) => value.toLowerCase().replaceAll('ı', 'i');
ThemeData galleryTheme() => ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: teal), scaffoldBackgroundColor: paper, fontFamily: 'Roboto');
