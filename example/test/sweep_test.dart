import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/screens/order.dart';
import 'package:monorithm_gallery/screens/shop.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'page_check.dart';

/// The conditions of the sweep. Two conditions that do not hide each other are together, because each run takes time.
enum _Condition {
  largestText('300 % text in a window of 320 px', Size(320, 640), text: 3),
  textOptions('200 % text with the text spacing of the user', Size(320, 640), text: 2, hasSpacing: true),
  rightToLeft('right to left with long words', Size(390, 844), isRtl: true, safe: EdgeInsets.only(top: 47, bottom: 34)),
  turnedPhone('a turned phone', Size(844, 390), safe: EdgeInsets.fromLTRB(47, 0, 47, 21)),
  computer('a computer', Size(1280, 800));

  const _Condition(
    this.label,
    this.size, {
    this.text = 1,
    this.hasSpacing = false,
    this.isRtl = false,
    this.safe = EdgeInsets.zero,
  });

  final String label;
  final Size size;
  final double text;
  final bool hasSpacing;
  final bool isRtl;
  final EdgeInsets safe;
}

/// The lines that are correct. Each one has its reason.
final Map<RegExp, String> _allowed = {
  RegExp('^A text with an ellipsis: .* in MonoAppBar'): 'app-bar/long-title: the title stays on one line',
  RegExp('^A (text with an ellipsis|cut text): .* in MonoBreadcrumb'):
      'breadcrumb/long: a long label ends with an ellipsis',
  RegExp('^A text with an ellipsis: .* in MonoDocumentRow'): 'document-row/size: the details stay on one line',
  RegExp('^A text with an ellipsis: .* in Mono(TextField|PhoneField|DatePicker|DataTable)'):
      'A placeholder is only an example',
  RegExp(r'^A text with an ellipsis: "(One line|Two lines|This text has a limit)'): 'The samples of a limit',
  RegExp('^A control on a control: .* in MonoFileUpload'):
      'The action to remove a file is on the corner of its picture',
  RegExp('^A control out of the safe area: .*in MonoFeedVideo.* Rect.fromLTRB[(]0.0, 0.0,'):
      'The full picture is a control',
  RegExp('^A covered control: "([Pp]ause|[Pp]lay)'): 'A long information scrolls on the picture',
  RegExp('^A covered control: .* in MonoGallery'): 'It shows for a mouse or for the focus. A finger moves the photo',
  RegExp('^A text with an ellipsis: .* in MonoSteps'): 'steps/narrow: a word that is too long ends with an ellipsis',
};

void main() {
  setUpAll(() async {
    Future<void> load(String family, List<String> files) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(File('../lib/fonts/$file').readAsBytes().then(ByteData.sublistView));
      }
      return loader.load();
    }

    await load('Inter', ['Inter.ttf', 'Inter-Italic.ttf']);
    await load('JetBrains Mono', ['JetBrainsMono.ttf', 'JetBrainsMono-Italic.ttf']);
  });

  final screens = <String, Widget>{
    'the first screen': const HomeScreen(),
    for (final page in pages) page.title: PageScreen(page),
    'the screen of an order': OrderScreen(demoShop, demoShop.orders.first, backTo: 'Overview'),
  };
  for (final condition in _Condition.values) {
    group('${condition.label}:', () {
      for (final MapEntry(key: title, value: screen) in screens.entries) {
        testWidgets(title, (tester) async {
          await _start(tester, condition, screen);
          final check = PageCheck(tester, window: condition.size, safe: condition.safe, minTarget: 44);
          check.examine();
          // A page has a layout for all its parts, thus each overflow shows also with no scroll.
          if (condition != _Condition.largestText) await _scrollThrough(tester, check.examine);
          final defects = check.defects.where((line) => !_allowed.keys.any((allowed) => allowed.hasMatch(line)));
          expect(defects, isEmpty, reason: defects.join('\n'));
        });
      }
    });
  }

  testWidgets('the sweep finds each kind of defect', (tester) async {
    Widget button(String label, {double width = 60}) => SizedBox(
      width: width,
      child: MonoButton(onPressed: () {}, child: Text(label)),
    );
    await _start(
      tester,
      _Condition.turnedPhone,
      Stack(
        children: [
          const Positioned(
            left: 60,
            top: 10,
            width: 60,
            child: Text('Ellipsis at the end', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const Positioned(left: 60, top: 60, width: 60, height: 10, child: Text('Out of the box')),
          const Positioned(left: 200, top: 10, child: Text('One text')),
          const Positioned(left: 210, top: 12, child: Text('Second text')),
          const Positioned(
            left: 400,
            top: 10,
            child: ClipRect(child: Align(widthFactor: 0.5, child: Text('Cut text'))),
          ),
          Positioned(left: 10, top: 100, child: button('Side')),
          Positioned(left: 200, top: 100, child: button('First')),
          Positioned(left: 230, top: 110, child: button('Second')),
          Positioned(left: 400, top: 100, height: 30, child: button('Low')),
          Positioned(left: 600, top: 100, child: button('Covered')),
          const Positioned(left: 590, top: 90, width: 90, height: 90, child: ColoredBox(color: Color(0xff000000))),
          Positioned(
            left: 700,
            top: 100,
            child: Semantics(onTap: () {}, child: const SizedBox.square(dimension: 48)),
          ),
        ],
      ),
    );
    final check = PageCheck(
      tester,
      window: const Size(844, 390),
      safe: const EdgeInsets.symmetric(horizontal: 47),
      minTarget: 44,
    )..examine();
    for (final (kind, part) in [
      ('A text with an ellipsis', '"Ellipsis'),
      ('A text out of its box', '"Out of the box"'),
      ('A text on a text', '"One text"'),
      ('A cut text', '"Cut text"'),
      ('A control out of the safe area', '"Side"'),
      ('A control on a control', '"First"'),
      ('A small target', '"Low"'),
      ('A covered control', '"Covered"'),
      ('A control with no name', 'node'),
    ]) {
      expect(check.defects, contains(startsWith('$kind: $part')), reason: check.defects.join('\n'));
    }
  });
}

Future<void> _start(WidgetTester tester, _Condition condition, Widget screen) async {
  final safe = condition.safe;
  final padding = FakeViewPadding(left: safe.left, top: safe.top, right: safe.right, bottom: safe.bottom);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = condition.size
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
  final platform = tester.platformDispatcher..textScaleFactorTestValue = condition.text;
  if (condition.hasSpacing) {
    platform
      ..lineHeightScaleFactorOverrideTestValue = 1.5
      ..letterSpacingOverrideTestValue = 2
      ..wordSpacingOverrideTestValue = 2.6;
  }
  addTearDown(platform.clearAllTestValues);
  final settings = GallerySettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MonoApp(
      debugShowCheckedModeBanner: false,
      density: MonoDensity.touch,
      haptics: false,
      locale: Locale(condition.isRtl ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      builder: (context, navigator) {
        final app = GallerySettingsScope(settings: settings, child: navigator!);
        return condition.isRtl ? MonoWords(words: _LongWords(), child: app) : app;
      },
      home: screen,
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

/// Moves each vertical scroll view from its start to its end, and calls [examine] at each position.
Future<void> _scrollThrough(WidgetTester tester, VoidCallback examine) async {
  final done = <ScrollPosition>{};
  ScrollPosition? next() => tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .map((state) => state.position)
      .where((position) => position.axis == Axis.vertical && position.hasContentDimensions && !done.contains(position))
      .where((position) => position.maxScrollExtent > 0 && position.viewportDimension > 120)
      .firstOrNull;
  for (var position = next(); position != null; position = next()) {
    done.add(position);
    // A list of 2,000 orders has the same row again and again, thus only its start and its end get an examination.
    final isLongList = position.maxScrollExtent > position.viewportDimension * 100;
    for (var step = 1; position.hasPixels && position.pixels < position.maxScrollExtent - 0.5; step++) {
      final next = position.pixels + position.viewportDimension * 0.7;
      final goesToEnd = isLongList && step > 20 || next > position.maxScrollExtent;
      position.jumpTo(goesToEnd ? position.maxScrollExtent : next);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      examine();
    }
  }
}

/// The words of a language with long texts. The name of a member, without the name of its component, is approximately as long
/// as its English text. Each one gets 40 % more letters.
class _LongWords implements MonoLocalizations {
  static const _english = MonoLocalizations();

  static final RegExp _component = RegExp(
    '^(common|${[for (final page in pages) page.title.toLowerCase().replaceAll(RegExp('[^a-z]'), '')].join('|')})(?=[A-Z])',
    caseSensitive: false,
  );

  // The letters are the pattern of a date, and not a word.
  @override
  String get datePickerDayLetters => _english.datePickerDayLetters;

  @override
  String get datePickerMonthLetters => _english.datePickerMonthLetters;

  @override
  String get datePickerYearLetters => _english.datePickerYearLetters;

  @override
  String? localePickerLanguageName(String tag) => null;

  @override
  List<String> phoneFieldCountryOtherNames(String region) => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = RegExp('"(.*)"').firstMatch('${invocation.memberName}')![1]!;
    final own = name.replaceFirst(_component, '');
    final words = own.replaceAllMapped(RegExp('[A-Z]'), (letter) => ' ${letter[0]!.toLowerCase()}').trim();
    final more = 'en lungen stand werk zeit'.substring(0, math.min(25, (words.length * 0.4).ceil()));
    return ['$words$more', ...invocation.positionalArguments.whereType<String>()].join(' ');
  }
}
