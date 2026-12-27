import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'walk.dart';

/// The samples show what their texts and their titles tell.
void main() {
  setUpAll(loadWalkFonts);

  for (final width in [390.0, 320.0]) {
    testWidgets('App shell: the frames of a phone show their two sides in a window of ${width.round()} px', (
      tester,
    ) async {
      await _open(tester, 'App shell', width: width);
      final shells = find.byWidgetPredicate((widget) => widget is MonoAppShell);
      final phones = [
        for (final shell in shells.evaluate())
          if (MediaQuery.sizeOf(shell).width < 768) shell,
      ];
      expect(phones, hasLength(2));
      for (final phone in phones) {
        final rect = _rectOf(phone);
        // The line around the frame has 1 px at each side.
        expect(rect.left - 1, greaterThanOrEqualTo(16));
        expect(rect.right + 1, lessThanOrEqualTo(width - 16));
        expect(MediaQuery.sizeOf(phone).width, rect.width, reason: 'The frame is the window of the shell');
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final density in MonoDensity.values) {
    testWidgets('the fields of one section have the gap of a form (${density.name})', (tester) async {
      final defects = <String>[];
      for (final page in pages.where((page) => !page.hasOwnBar)) {
        await _open(tester, page.title, density: density);
        for (final section in find.byType(GallerySection, skipOffstage: false).evaluate()) {
          final fields = <Element>[];
          void visit(Element element) =>
              _isField(element.widget) ? fields.add(element) : element.visitChildElements(visit);
          section.visitChildElements(visit);
          final gap = section.mono.space.fieldGap;
          for (var i = 1; i < fields.length; i++) {
            final before = _rectOf(fields[i - 1]), after = _rectOf(fields[i]);
            // The fields can also be next to each other.
            if (after.top < before.bottom - 1) continue;
            final space = after.top - before.bottom;
            if (space < gap - 0.5) defects.add('${page.title}, ${fields[i].widget.runtimeType}: $space, and not $gap');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      }
      expect(defects, isEmpty, reason: defects.join('\n'));
    });
  }

  testWidgets('Card: a group of cards that loads has one status text', (tester) async {
    await _open(tester, 'Card');
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    final group = find.ancestor(of: find.text('Loading: a group of cards'), matching: find.byType(GallerySection));
    expect(find.descendant(of: group, matching: find.byType(MonoCard)), findsNWidgets(4));
    expect(find.descendant(of: group, matching: find.text('Loading')), findsOneWidget);
    final one = find.ancestor(of: find.text('Loading: one card'), matching: find.byType(GallerySection));
    expect(find.descendant(of: one, matching: find.text('Loading')), findsOneWidget);
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets('App bar: the header shows its full breadcrumb in a window of ${width.round()} px', (tester) async {
      await _open(tester, 'App bar', width: width);
      final path = find.byType(MonoBreadcrumb);
      expect(path, findsOneWidget);
      for (final name in ['Sales', 'Overview']) {
        final text = tester.renderObject<RenderParagraph>(find.descendant(of: path, matching: find.text(name)));
        expect(text.didExceedMaxLines, isFalse, reason: name);
        expect(text.size.width, greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - 0.5), reason: name);
      }
    });
  }

  testWidgets('Composer: the number in the text is the number of the counter', (tester) async {
    await _open(tester, 'Composer');
    final text = tester
        .widgetList<EditableText>(find.byType(EditableText, skipOffstage: false))
        .map((field) => field.controller.text)
        .singleWhere((text) => text.startsWith('The counter shows'));
    expect(RegExp(r'\d+').firstMatch(text)![0], '${text.length}');
    expect(find.text('${text.length} / 60', skipOffstage: false), findsOneWidget);
  });

  testWidgets('App shell: the order of the detail screen is not a row with a different number of items', (
    tester,
  ) async {
    await _open(tester, 'App shell');
    final bar = find.byWidgetPredicate((widget) => widget is MonoAppBar && widget.backTo == 'Orders');
    final title = tester
        .widgetList<Text>(find.descendant(of: bar, matching: find.byType(Text)))
        .map((text) => text.data ?? '')
        .firstWhere((text) => text.startsWith('Order '));
    expect(find.descendant(of: bar, matching: find.text(title)), findsOneWidget);
    expect(find.text(title, skipOffstage: false), findsOneWidget);
  });

  testWidgets('File upload: the error tells the number of photos that are missing', (tester) async {
    await _open(tester, 'File upload');
    Finder error(String text) => find.textContaining(text, findRichText: true, skipOffstage: false);
    await tester.tap(find.text('Send'));
    await tester.pump(const Duration(seconds: 1));
    expect(error('Add one more photo'), findsWidgets);
    final field = find.byWidgetPredicate((widget) => widget is MonoFileUpload && widget.label == 'Photos of the item');
    tester.widget<MonoFileUpload>(field).onChanged!([tester.widget<MonoFileUpload>(field).value!.first]);
    await tester.pump(const Duration(seconds: 1));
    expect(error('Add two more photos'), findsWidgets);
    expect(error('Add one more photo'), findsNothing);
  });

  testWidgets('Phone field: the sample with the digits of the locale shows them, and the field accepts them', (
    tester,
  ) async {
    await _open(tester, 'Phone field');
    final field = find.byWidgetPredicate(
      (widget) => widget is MonoPhoneField && widget.locale == const Locale('ar', 'EG'),
    );
    final digits = RegExp(r'^[\u0660-\u0669]+$');
    final sample = find.descendant(
      of: field,
      matching: find.byWidgetPredicate((widget) => widget is Text && digits.hasMatch(widget.data ?? '')),
    );
    expect(sample, findsOneWidget);
    final entry = find.descendant(of: field, matching: find.byType(EditableText));
    await tester.enterText(entry, tester.widget<Text>(sample).data!);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<EditableText>(entry).controller.text, '10 01234567');
  });

  testWidgets('a destination has the same icon on each page', (tester) async {
    final icons = <String, Set<String>>{};
    for (final page in pages) {
      await _open(tester, page.title, width: 1280);
      for (final element in find.byWidgetPredicate((_) => true, skipOffstage: false).evaluate()) {
        final destinations = switch (element.widget) {
          MonoSidebar(:final groups) => groups.expand((group) => group.destinations),
          MonoNavigationRail(:final destinations) => destinations,
          MonoTabBar(:final destinations) => destinations,
          _ => const <MonoDestination>[],
        };
        for (final MonoDestination(:label, :icon) in destinations) {
          icons.putIfAbsent(label, () => {}).add((icon as MonoIcon).icon.name);
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    }
    expect(icons, contains('Orders'));
    icons.removeWhere((label, names) => names.length == 1);
    expect(icons, isEmpty);
  });
}

const _fields = [
  'MonoAddressField',
  'MonoCheckbox',
  'MonoCodeEntry',
  'MonoCombobox',
  'MonoComposer',
  'MonoDatePicker',
  'MonoDateRangePicker',
  'MonoFileUpload',
  'MonoLocalePicker',
  'MonoMoneyField',
  'MonoMultiCombobox',
  'MonoOptionGroup',
  'MonoPhoneField',
  'MonoRadioGroup',
  'MonoRichTextEditor',
  'MonoSelect',
  'MonoSlider',
  'MonoSliderRange',
  'MonoStepper',
  'MonoSwitch',
  'MonoTextField',
];

/// The nested options of a checkbox are a part of its group.
bool _isField(Widget widget) =>
    _fields.contains('${widget.runtimeType}'.split('<').first) && !(widget is MonoCheckbox && widget.nested);

Rect _rectOf(Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Opens the page [title] in a high window, thus all its samples have a layout.
Future<void> _open(WidgetTester tester, String title, {double width = 390, MonoDensity? density}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 4000);
  addTearDown(tester.view.reset);
  final settings = GallerySettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MonoApp(
      key: UniqueKey(),
      haptics: false,
      reducedMotion: true,
      density: density,
      builder: (context, navigator) => GallerySettingsScope(settings: settings, child: navigator!),
      home: PageScreen(pages.singleWhere((page) => page.title == title)),
    ),
  );
  // Some pages have a motion with no end, thus the time has a limit.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
