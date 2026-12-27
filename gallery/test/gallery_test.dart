import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bundle_gallery/main.dart';
import 'package:bundle_gallery/generated_catalog.dart';
import 'package:bundle_runtime/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('all 37 real entrypoints are registered once', () {
    expect(templates.length, 37);
    expect(templates.map((t) => t.id).toSet().length, 37);
    expect(templates.map((t) => t.title).toSet().length, 37);
  });
  test('template preferences cannot overwrite or clear another template', () async {
    final first = await BundlePreferences.forTemplate('first');
    final second = await BundlePreferences.forTemplate('second');
    await first.setString('name', 'first value');
    await second.setString('name', 'second value');
    expect(first.getString('name'), 'first value');
    expect(second.getString('name'), 'second value');
    await first.clear();
    expect(first.getString('name'), isNull);
    expect(second.getString('name'), 'second value');
  });
  testWidgets('gallery displays its catalog and filters real templates', (tester) async {
    await tester.pumpWidget(const BundleGallery());
    await tester.pumpAndSettle();
    expect(find.text('37 DEMO'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Car Rental');
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((widget) => widget is Text && widget.data == 'Car Rental'), findsOneWidget);
    expect(find.text('1 şablon keşfet'), findsOneWidget);
  });
}
