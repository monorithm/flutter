import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/written_text.dart';
import 'package:monorithm_ui/src/components/document_viewer/document_area.dart';
import 'package:monorithm_ui/src/components/document_viewer/document_layout.dart';
import 'package:monorithm_ui/src/components/document_viewer/document_page.dart';
import 'package:monorithm_ui/src/components/document_viewer/document_view.dart';

import '../../common/common_tests.dart';
import '../../common/late_image.dart';
import '../../common/sample_image.dart';

const _name = 'yearly-statement-2026.pdf';
const _wide = Around(size: Windows.tablet);
const _phone = Around();

typedef _Load = FutureOr<List<MonoDocumentPage>> Function();

/// A page of the app with one line of text.
MonoDocumentPage _text(int i, {double? height, String? label, Widget? child}) => MonoDocumentPage.rendered(
  SizedBox(height: height, child: child ?? Text('Text of page $i')),
  label: label,
);
List<MonoDocumentPage> _pages(int count, {double? height}) => [
  for (var i = 1; i <= count; i++) _text(i, height: height),
];

Widget _button(
  _Load load, {
  String name = _name,
  VoidCallback? onDownload,
  void Function(Rect)? onShare,
  MonoDocumentViewerMessages messages = const MonoDocumentViewerMessages(),
  Locale? locale,
}) => Builder(
  builder: (context) => MonoButton(
    onPressed: () => showMonoDocumentViewer(
      context: context,
      name: name,
      loadPages: load,
      onDownload: onDownload,
      onShare: onShare,
      messages: messages,
      locale: locale,
    ),
    child: const Text('View'),
  ),
);

/// The content of the viewer with no route, for the tests of the sizes.
Widget _view(_Load load, {VoidCallback? onDownload, void Function(Rect)? onShare}) => SizedBox(
  height: 640,
  child: _Plain(load: load, onDownload: onDownload, onShare: onShare),
);

class _Plain extends StatefulWidget {
  const _Plain({required this.load, this.onDownload, this.onShare});

  final _Load load;
  final VoidCallback? onDownload;
  final void Function(Rect)? onShare;

  @override
  State<_Plain> createState() => _PlainState();
}

class _PlainState extends State<_Plain> {
  final FocusNode _node = FocusNode();
  late final DocumentAnswer _answer = askForPages(widget.load);

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DocumentView(
    name: 'photos-of-the-summer-workshop-in-the-garden-2026.pdf',
    answer: _answer,
    loadPages: widget.load,
    onDownload: widget.onDownload,
    onShare: widget.onShare,
    locale: null,
    messages: const MonoDocumentViewerMessages(),
    areaNode: _node,
    animation: kAlwaysCompleteAnimation,
  );
}

/// A page of the app that shows its own activity while it gets the pages.
class _Loader extends StatefulWidget {
  const _Loader(this.load);

  final _Load load;

  @override
  State<_Loader> createState() => _LoaderState();
}

class _LoaderState extends State<_Loader> {
  int _calls = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('Calls: $_calls'),
      _button(() {
        setState(() => _calls++);
        return widget.load();
      }),
    ],
  );
}

/// A part of a page that tells while it is there. With [asks], it asks to stay when its page is far away.
class _Alive extends StatefulWidget {
  const _Alive(this.name, this.log, {this.height, this.asks = false});

  final Object name;
  final Set<Object> log;
  final double? height;
  final bool asks;

  @override
  State<_Alive> createState() => _AliveState();
}

class _AliveState extends State<_Alive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.asks;

  @override
  void initState() {
    super.initState();
    widget.log.add(widget.name);
  }

  @override
  void didUpdateWidget(_Alive oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateKeepAlive();
  }

  @override
  void dispose() {
    widget.log.remove(widget.name);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SizedBox(height: widget.height);
  }
}

Finder get _viewer => find.byType(DocumentView);
Finder get _area => find.byType(DocumentArea);
Finder _action(String name) => find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == name);
RenderDocumentLayout _layout(WidgetTester tester) => tester.renderObject(find.byType(DocumentLayout));
Rect _page(WidgetTester tester, int i) => tester.getRect(find.byType(DocumentPage).at(i));
double _zoom(WidgetTester tester) => _layout(tester).zoom;

/// The distance from the top of the area to the start of a page. It is 16 after Page Down.
double _start(WidgetTester tester, int i) => _page(tester, i).top - tester.getRect(_area).top;

/// The name of the header action with the focus.
String? get _focused => primaryFocus?.context?.findAncestorWidgetOfExactType<MonoIconButton>()?.label;

extension on WidgetTester {
  Future<List<MonoMomentEvent>> open(
    _Load load, {
    Around around = _wide,
    String name = _name,
    VoidCallback? onDownload,
    void Function(Rect)? onShare,
    MonoDocumentViewerMessages messages = const MonoDocumentViewerMessages(),
    Locale? locale,
    bool settle = true,
  }) async {
    final moments = await pumpMono(
      _button(load, name: name, onDownload: onDownload, onShare: onShare, messages: messages, locale: locale),
      around: around,
    );
    await tap(find.text('View'));
    if (settle) {
      await pumpAndSettle();
    } else {
      await pump();
      await pump(const Duration(seconds: 1));
      await pump(const Duration(seconds: 1));
    }
    return moments;
  }

  Future<void> key(LogicalKeyboardKey key) async {
    await sendKeyEvent(key);
    await pumpAndSettle();
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      await pump(const Duration(milliseconds: 50));
    }
  }

  /// Scrolls with the wheel of a mouse, thus the focus stays where it is.
  Future<void> wheel(Offset distance) async {
    final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(getCenter(_area));
    await sendEventToBinding(mouse.scroll(distance));
    await pumpAndSettle();
  }

  /// Two fingers at the same distance from [center].
  Future<(TestGesture, TestGesture)> twoFingers(Offset center, double half) async =>
      (await startGesture(center - Offset(half, 0)), await startGesture(center + Offset(half, 0)));
}

void main() {
  // n/a document-viewer/forced-colors: Flutter has no forced colors. The tests of more contrast are in the size tests.

  group('the dialog', () {
    testWidgets('document-viewer/role a modal dialog with the file name as its title', (tester) async {
      await tester.open(() => _pages(2));
      final route = tester.semanticsOf(find.descendant(of: _viewer, matching: find.byType(Semantics)).first);
      expect(route.label, _name);
      expect(route.flagsCollection.scopesRoute, isTrue);
      expect(route.role, ui.SemanticsRole.dialog);
      expect(find.text(_name), findsOneWidget);
    });

    testWidgets('document-viewer/role a long name is cut in the middle, and it wraps with a large text', (
      tester,
    ) async {
      const name = 'photos-of-the-summer-workshop-in-the-garden-2026.pdf';
      for (final (size, wraps) in [(1.0, false), (1.3, false), (2.0, true)]) {
        await tester.open(
          () => _pages(1),
          name: name,
          around: _phone.copyWith(textSize: size),
        );
        final texts = tester
            .renderObjectList<RenderParagraph>(find.descendant(of: _viewer, matching: find.byType(RichText)))
            .map((text) => text.text.toPlainText());
        final cut = texts.where((text) => text.contains('\u2026') && text.endsWith('2026.pdf'));
        expect(cut, wraps ? isEmpty : hasLength(1), reason: 'Text size $size');
        if (wraps) expect(texts, contains(name));
        expect(find.bySemanticsLabel(name), findsWidgets);
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('document-viewer/role a very long name scrolls, and the pages keep their space', (tester) async {
      final name = '${'summary-of-the-costs-and-the-dates-' * 7}2026.pdf';
      for (final size in [Windows.narrow, const Size(667, 375)]) {
        await tester.open(
          () => _pages(2),
          name: name,
          around: Around(size: size, textSize: 2),
          onShare: (_) {},
        );
        expect(tester.getSize(_area).height, greaterThan(size.height / 2), reason: '$size');
        final top = tester.getRect(_area).top;
        Rect text() => tester.getRect(find.text(name));
        expect(text().bottom, greaterThan(top), reason: 'The name is higher than its part of the header');
        while (primaryFocus?.debugLabel != 'name of the document') {
          await tester.tab(back: true);
        }
        await tester.key(LogicalKeyboardKey.end);
        expect(text().bottom, lessThanOrEqualTo(top), reason: 'The keys show the end of the name');
        await tester.key(LogicalKeyboardKey.home);
        expect(text().top, greaterThanOrEqualTo(0));
        await tester.key(LogicalKeyboardKey.arrowDown);
        expect(text().top, lessThan(0));
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('document-viewer/role a name with enough space is not in the sequence of the Tab key', (tester) async {
      await tester.open(() => _pages(1), around: _phone.copyWith(textSize: 2), onShare: (_) {});
      final names = <String?>[];
      for (var i = 0; i < 4; i++) {
        await tester.tab(back: true);
        names.add(_focused);
      }
      expect(names, ['Share', 'Zoom in', 'Zoom out', 'Close']);
    });

    testWidgets('document-viewer/form a dialog of at most 960 px, or the full screen', (tester) async {
      await tester.open(() => _pages(1), around: const Around(size: Size(1280, 800)));
      Rect surface() => tester.getRect(find.ancestor(of: _area, matching: find.byType(ClipRRect)).last);
      expect(surface(), const Rect.fromLTRB(160, 24, 1120, 776));
      await tester.key(LogicalKeyboardKey.escape);
      await tester.open(() => _pages(1));
      expect(surface(), const Rect.fromLTRB(24, 24, 810, 1170));
      await tester.key(LogicalKeyboardKey.escape);
      await tester.open(() => _pages(1), around: _phone);
      expect(surface(), Offset.zero & Windows.phone);
      expect(tester.getCenter(_action('Close')).dx, lessThan(tester.getCenter(find.text(_name)).dx));
    });

    testWidgets('document-viewer/form the size does not change with the content', (tester) async {
      final answer = Completer<List<MonoDocumentPage>>();
      await tester.open(() => answer.future, settle: false);
      final before = tester.getRect(find.byType(DecoratedBox).first);
      final header = tester.getRect(_action('Close'));
      answer.complete(_pages(5));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(DecoratedBox).first), before);
      expect(tester.getRect(_action('Close')), header);
    });

    testWidgets('document-viewer/form a turn of the phone keeps the same part of the page at the top', (tester) async {
      final view = _button(() => _pages(4));
      await tester.pumpMono(view, around: _phone);
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      await tester.drag(_area, const Offset(0, -700));
      await tester.pumpAndSettle();
      final before = _layout(tester).placeAt(Offset(_layout(tester).size.width / 2, 14));
      await tester.pumpMono(view, around: const Around(size: Windows.landscape));
      final after = _layout(tester).placeAt(Offset(_layout(tester).size.width / 2, 16));
      expect(after.page, before.page);
      expect(after.y, closeTo(before.y, 0.001));
      expect(find.byType(DocumentView), findsOneWidget);
    });

    testWidgets('document-viewer/form the header and the counter stay out of the bars of the system', (tester) async {
      const around = Around(padding: EdgeInsets.fromLTRB(0, 47, 0, 34));
      await tester.open(() => _pages(3), around: around);
      expect(tester.getRect(_action('Close')).top, greaterThanOrEqualTo(47));
      expect(tester.getRect(find.text('1 / 3')).bottom, lessThan(844 - 34));
      await tester.key(LogicalKeyboardKey.end);
      expect(_page(tester, 2).bottom, lessThan(tester.getRect(find.text('3 / 3')).top));
    });

    testWidgets('document-viewer/close the action, Escape, Back, and the scrim close it, and the focus goes back', (
      tester,
    ) async {
      for (final close in <Future<void> Function()>[
        () => tester.tap(_action('Close')),
        () => tester.key(LogicalKeyboardKey.escape),
        tester.systemBack,
        () => tester.tapAt(const Offset(10, 600)),
      ]) {
        await tester.pumpMono(_button(() => _pages(1)), around: _wide);
        await tester.tab();
        await tester.key(LogicalKeyboardKey.enter);
        expect(_viewer, findsOneWidget);
        await close();
        await tester.pumpAndSettle();
        expect(_viewer, findsNothing);
        expect(primaryFocus?.context?.findAncestorWidgetOfExactType<MonoButton>(), isNotNull);
      }
    });

    testWidgets('document-viewer/moment open, press, and close', (tester) async {
      final moments = await tester.open(() => _pages(2), onDownload: () {});
      moments.clear();
      await tester.tap(_action('Download'));
      await tester.tap(_action('Zoom in'));
      await tester.pumpAndSettle();
      await tester.tap(_action('Close'));
      await tester.pumpAndSettle();
      expect(moments.map((event) => event.moment), [
        MonoMoment.press,
        MonoMoment.press,
        MonoMoment.press,
        MonoMoment.close,
      ]);
      expect(moments.last.source, 'document-viewer');
    });

    testWidgets('document-viewer/moment document-viewer/no-direct-feedback no haptic comes from the viewer', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final moments = await tester.open(() => _pages(2));
      expect(moments.where((event) => event.moment == MonoMoment.open).map((e) => e.source), ['document-viewer']);
      calls.clear();
      await tester.key(LogicalKeyboardKey.equal);
      await tester.key(LogicalKeyboardKey.pageDown);
      await tester.key(LogicalKeyboardKey.escape);
      expect(calls.where((call) => call.contains('Haptic') || call.contains('Sound')), isEmpty);
    });

    testWidgets('document-viewer/motion a scale and a fade in the dialog, and only a fade in the full screen', (
      tester,
    ) async {
      for (final (around, scale) in [(_wide, 0.96), (_phone, 1.0), (_wide.copyWith(reducedMotion: true), 1.0)]) {
        await tester.pumpMono(_button(() => _pages(1)), around: around);
        await tester.tap(find.text('View'));
        await tester.pump();
        final motion = find.descendant(of: _viewer, matching: find.byType(ScaleTransition)).first;
        expect(tester.widget<ScaleTransition>(motion).scale.value, closeTo(scale, 0.001));
        expect(
          tester
              .widget<FadeTransition>(find.descendant(of: _viewer, matching: find.byType(FadeTransition)).first)
              .opacity
              .value,
          0,
        );
        await tester.pumpAndSettle();
        await tester.key(LogicalKeyboardKey.escape);
      }
    });
  });

  group('the pages', () {
    testWidgets('document-viewer/pages the items of a list, below each other, with their names', (tester) async {
      await tester.open(
        () => [
          _text(1),
          _text(2, label: 'Table of the costs'),
          const MonoDocumentPage.image(SampleImage(1), alt: 'Photo'),
        ],
      );
      expect(_page(tester, 1).top, _page(tester, 0).bottom + 12);
      expect(tester.semanticsOf(find.byType(DocumentPage).at(0)).label, 'Page 1 of 3');
      expect(tester.semanticsOf(find.byType(DocumentPage).at(1)).label, 'Page 2 of 3, Table of the costs');
      final photo = tester.semanticsOf(find.byType(DocumentPage).at(2));
      expect(photo.label, 'Page 3 of 3, Photo');
      expect(photo.flagsCollection.isImage, isTrue);
      final item = tester.nodeOf(find.byType(DocumentPage).at(0)).parent!;
      expect(item.role, ui.SemanticsRole.listItem);
      expect(item.parent!.role, ui.SemanticsRole.list);
    });

    testWidgets('document-viewer/pages a rendered page has the ratio 4 : 5, and it is higher with more content', (
      tester,
    ) async {
      await tester.open(() => [_text(1), _text(2, height: 2400), _text(3)]);
      expect(_page(tester, 0).size, const Size(720, 900));
      await tester.key(LogicalKeyboardKey.pageDown);
      expect(_page(tester, 1).size, const Size(720, 2400));
    });

    testWidgets('document-viewer/pages only the near pages are in the memory, and a far one keeps its height', (
      tester,
    ) async {
      final alive = <Object>{};
      await tester.open(() => [for (var i = 0; i < 60; i++) _text(i, child: _Alive(i, alive, height: 1400))]);
      expect(alive, contains(0));
      expect(alive, isNot(contains(5)));
      for (var i = 0; i < 59; i++) {
        await tester.key(LogicalKeyboardKey.pageDown);
        expect(alive.length, lessThan(6));
      }
      expect(alive, isNot(contains(50)));
      for (var i = 0; i < 59; i++) {
        expect(_page(tester, i).height, closeTo(1400, 0.001), reason: 'Page ${i + 1} went away');
      }
      expect(alive, contains(59));
      expect(tester.semanticsOf(find.byType(DocumentPage).first).label, 'Page 1 of 60');
      await tester.key(LogicalKeyboardKey.home);
      expect(alive, contains(0));
      expect(alive, isNot(contains(59)));
    });

    testWidgets('document-viewer/pages a page stays while it has the focus', (tester) async {
      await tester.open(
        () => [
          _text(
            1,
            child: const Center(child: MonoTextField(label: 'Note')),
          ),
          for (var i = 2; i < 20; i++) _text(i),
        ],
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      await tester.wheel(const Offset(0, 9000));
      expect(_page(tester, 0).bottom, lessThan(-7000));
      expect(find.byType(EditableText, skipOffstage: false), findsOneWidget);
      await tester.wheel(const Offset(0, -9000));
      expect(find.byType(EditableText).hitTestable(), findsOneWidget);
      await tester.wheel(const Offset(0, 9000));
      await tester.tapAt(tester.getCenter(_area));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText, skipOffstage: false), findsNothing, reason: 'The focus went to the area');
      expect(tester.takeException(), isNull);
    });

    testWidgets('document-viewer/pages a page stays while a field in it has a text of the user', (tester) async {
      await tester.open(
        () => [
          _text(
            1,
            child: const Center(child: MonoTextField(label: 'Note')),
          ),
          for (var i = 2; i < 20; i++) _text(i),
        ],
      );
      await tester.enterText(find.byType(EditableText), 'Sample');
      await tester.pumpAndSettle();
      await tester.wheel(const Offset(0, 9000));
      await tester.tapAt(tester.getCenter(_area));
      await tester.pumpAndSettle();
      expect(_page(tester, 0).bottom, lessThan(-7000));
      await tester.wheel(const Offset(0, -9000));
      expect(find.text('Sample').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('document-viewer/pages a page stays while a part of it asks for it', (tester) async {
      final alive = <Object>{};
      final asks = ValueNotifier(true);
      addTearDown(asks.dispose);
      await tester.open(
        () => [
          _text(
            1,
            child: ValueListenableBuilder(
              valueListenable: asks,
              builder: (context, asks, _) => _Alive('asks', alive, asks: asks),
            ),
          ),
          _text(2, child: _Alive('usual', alive)),
          for (var i = 3; i < 20; i++) _text(i),
        ],
      );
      expect(alive, {'asks', 'usual'});
      await tester.key(LogicalKeyboardKey.end);
      expect(alive, {'asks'});
      asks.value = false;
      await tester.pumpAndSettle();
      expect(alive, isEmpty);
      await tester.key(LogicalKeyboardKey.home);
      expect(alive, {'asks', 'usual'});
    });

    testWidgets('document-viewer/pages an image that is far away is not in the memory of the viewer', (tester) async {
      final images = [for (var i = 0; i < 12; i++) LateImage('$i', width: 400, height: 500)];
      await tester.open(
        () => [for (final image in images) MonoDocumentPage.image(image, size: const Size(400, 500))],
        settle: false,
      );
      expect(images.first.requests, 1);
      expect(images[8].requests, 0);
      for (final image in images) {
        image.load();
      }
      await tester.pumpAndSettle();
    });

    testWidgets('document-viewer/pages a new height of a page above does not move the page that shows', (tester) async {
      final photo = LateImage('late', width: 400, height: 1200);
      await tester.open(() => [MonoDocumentPage.image(photo), _text(2), _text(3), _text(4)], settle: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      final before = _page(tester, 1);
      photo.load();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(_page(tester, 0).height, closeTo(720 * 3, 1), reason: 'The image has its own ratio');
      expect(_page(tester, 1), before);
    });

    testWidgets('document-viewer/pages a finger scrolls on when a page that comes near gets its height', (
      tester,
    ) async {
      await tester.open(() => _pages(6, height: 1600), around: _phone);
      final before = _page(tester, 0).top;
      final finger = await tester.startGesture(tester.getCenter(_area));
      for (var i = 0; i < 41; i++) {
        await finger.moveBy(const Offset(0, -40));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_page(tester, 0).top, closeTo(before - 1600, 1));
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('document-viewer/pages at 100 %, a finger does not move the pages to the side', (tester) async {
      await tester.open(() => _pages(6), around: _phone);
      Future<void> fling() async {
        final finger = await tester.startGesture(tester.getCenter(_area));
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(20, -20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
      }

      final (left, top) = (_page(tester, 0).left, _page(tester, 0).top);
      await fling();
      expect(_page(tester, 0).left, left);
      await tester.pump(const Duration(milliseconds: 50));
      expect(_page(tester, 0).left, left, reason: 'After the release');
      await tester.pumpAndSettle();
      expect(_page(tester, 0).top, lessThan(top - 80));
      await tester.key(LogicalKeyboardKey.equal);
      final before = _page(tester, 0).left;
      await fling();
      expect(_page(tester, 0).left, greaterThan(before + 20), reason: 'A page with a zoom moves');
      await tester.pumpAndSettle();
      await tester.key(LogicalKeyboardKey.digit0);
      await fling();
      expect(_page(tester, 0).left, left);
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('document-viewer/pages the safe area of the phone gives no space in a list of a page', (tester) async {
      await tester.open(
        () => [
          _text(1, child: ListView(shrinkWrap: true, children: const [Text('First line')])),
        ],
        around: const Around(padding: EdgeInsets.fromLTRB(0, 47, 0, 34)),
      );
      expect(tester.getTopLeft(find.text('First line')).dy, _page(tester, 0).top);
    });

    testWidgets('document-viewer/pages a computer has the scrollbar of a list, and one to the side for a zoom', (
      tester,
    ) async {
      await tester.open(
        () => _pages(30),
        around: const Around(size: Windows.desktop, density: MonoDensity.pointer),
      );
      expect(find.descendant(of: _viewer, matching: find.byType(RawScrollbar)), findsNWidgets(2));
      final area = tester.getRect(_area);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: area.center);
      Future<void> drag(Offset from, Offset by) async {
        // A bar shows when the mouse comes.
        await mouse.moveTo(from);
        await tester.pumpAndSettle();
        await mouse.down(from);
        await mouse.moveBy(by);
        await mouse.up();
        await tester.pumpAndSettle();
      }

      await drag(area.topRight + const Offset(-5, 10), const Offset(0, 300));
      expect(_layout(tester).placeAt(Offset.zero).page, greaterThan(8));
      var page = _page(tester, 0);
      await drag(area.bottomLeft + const Offset(20, -5), const Offset(90, 0));
      expect(_page(tester, 0), page, reason: 'At 100 %, there is nothing at the side');
      for (var i = 0; i < 3; i++) {
        await tester.key(LogicalKeyboardKey.equal);
      }
      page = _page(tester, 0);
      await drag(area.bottomCenter - const Offset(0, 5), const Offset(-80, 0));
      expect(_page(tester, 0).left, greaterThan(page.left + 80), reason: 'The page moves more than the bar');
      expect(_page(tester, 0).top, page.top);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('document-viewer/pages a phone has no scrollbar', (tester) async {
      await tester.open(() => _pages(30), around: _phone);
      expect(find.descendant(of: _viewer, matching: find.byType(RawScrollbar)), findsNothing);
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('document-viewer/pages the scroll of a list in a page is not the scroll of the area', (tester) async {
      final depths = <int>{};
      await tester.pumpMono(
        NotificationListener<ScrollUpdateNotification>(
          onNotification: (message) {
            depths.add(message.depth);
            return false;
          },
          child: _view(
            () => [
              _text(1, height: 400, child: ListView(children: [for (var i = 0; i < 40; i++) Text('Line $i')])),
              _text(2),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Line 3'), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(depths, {1});
      await tester.dragFrom(_page(tester, 1).topLeft + const Offset(20, 40), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(depths, {0, 1});
    });

    testWidgets('document-viewer/pages a list in a rendered page is not a page', (tester) async {
      await tester.open(
        () => [
          _text(1, child: ListView(shrinkWrap: true, children: const [Text('One'), Text('Two')])),
          _text(2),
        ],
      );
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.key(LogicalKeyboardKey.pageDown);
      expect(find.text('2 / 2'), findsOneWidget);
    });

    testWidgets('document-viewer/counter the page at the middle, and the first and the last page at the ends', (
      tester,
    ) async {
      await tester.open(() => _pages(5, height: 300), around: const Around(size: Size(1280, 800)));
      expect(find.text('1 / 5'), findsOneWidget);
      await tester.drag(_area, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('2 / 5'), findsOneWidget);
      await tester.key(LogicalKeyboardKey.end);
      expect(find.text('5 / 5'), findsOneWidget);
      await tester.key(LogicalKeyboardKey.home);
      expect(find.text('1 / 5'), findsOneWidget);
    });

    testWidgets('document-viewer/counter in the header, or at the bottom center of the full screen', (tester) async {
      await tester.open(() => _pages(3));
      expect(tester.getCenter(find.text('1 / 3')).dy, tester.getCenter(_action('Close')).dy);
      await tester.key(LogicalKeyboardKey.escape);
      await tester.open(() => _pages(3), around: _phone);
      expect(tester.getCenter(find.text('1 / 3')).dx, Windows.phone.width / 2);
      expect(tester.getRect(find.text('1 / 3')).bottom, inInclusiveRange(800, 830));
    });

    testWidgets('document-viewer/counter in the full screen, higher lines of the user do not cut it', (tester) async {
      tester.useTextOptions();
      for (final size in [1.0, 2.0]) {
        await tester.open(() => _pages(3), around: _phone.copyWith(textSize: size));
        final counter = tester.renderObject<RenderParagraph>(find.text('1 / 3'));
        expect(counter.size.height, counter.getMaxIntrinsicHeight(double.infinity), reason: 'Text size $size');
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('document-viewer/direction the header has a mirror, and the pages and the name do not', (tester) async {
      await tester.open(
        () => [_text(1), _text(2, child: const Text('\u05e9\u05dc\u05d5\u05dd'))],
        around: _wide.copyWith(direction: TextDirection.rtl),
      );
      expect(tester.getCenter(_action('Close')).dx, lessThan(200));
      expect(tester.getCenter(find.text(_name)).dx, greaterThan(500));
      expect(tester.widget<Text>(find.text(_name)).textDirection, TextDirection.ltr);
      expect(tester.widget<Text>(find.text('1 / 2')).textDirection, TextDirection.ltr);
      Offset start(String text) => tester.getTopLeft(find.text(text));
      expect(Directionality.of(tester.element(find.text('Text of page 1'))), TextDirection.ltr);
      expect(start('Text of page 1').dx, _page(tester, 0).left);
      await tester.key(LogicalKeyboardKey.pageDown);
      expect(Directionality.of(tester.element(find.text('\u05e9\u05dc\u05d5\u05dd'))), TextDirection.rtl);
      await tester.key(LogicalKeyboardKey.equal);
      await tester.key(LogicalKeyboardKey.equal);
      final before = _page(tester, 0).left;
      await tester.key(LogicalKeyboardKey.arrowRight);
      expect(_page(tester, 0).left, lessThan(before), reason: 'Arrow Right shows more of the right side');
    });
  });

  group('the direction of a page', () {
    testWidgets('document-viewer/direction a page whose text comes later has the direction of its text', (
      tester,
    ) async {
      final text = Completer<String>();
      await tester.open(
        () => [
          _text(
            1,
            child: FutureBuilder<String>(
              future: text.future,
              // The box keeps its size, thus the new text gives the page no new layout.
              builder: (context, answer) =>
                  SizedBox.square(dimension: 300, child: Row(children: [Text(answer.data ?? '100 %')])),
            ),
          ),
        ],
        around: _wide.copyWith(direction: TextDirection.rtl),
      );
      expect(Directionality.of(tester.element(find.text('100 %'))), TextDirection.rtl);
      text.complete('Terms of the contract');
      await tester.pumpAndSettle();
      final line = find.text('Terms of the contract');
      expect(Directionality.of(tester.element(line)), TextDirection.ltr);
      expect(tester.getTopLeft(line).dx, _page(tester, 0).left);
    });

    testWidgets('document-viewer/direction a page keeps its direction when the app changes its own', (tester) async {
      final view = _button(() => _pages(1));
      await tester.pumpMono(view, around: _wide);
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      await tester.pumpMono(view, around: _wide.copyWith(direction: TextDirection.rtl), settle: false);
      while (tester.getCenter(_action('Close')).dx > 200) {
        await tester.pump();
      }
      expect(Directionality.of(tester.element(find.text('Text of page 1'))), TextDirection.ltr);
    });

    testWidgets('document-viewer/direction the app can give the direction', (tester) async {
      await tester.open(
        () => const [MonoDocumentPage.rendered(Text('Terms'), textDirection: TextDirection.rtl)],
        around: _phone,
      );
      expect(Directionality.of(tester.element(find.text('Terms'))), TextDirection.rtl);
    });
  });

  group('the zoom', () {
    testWidgets('document-viewer/zoom 100 % is the width of the area and at most 720 px', (tester) async {
      await tester.open(() => _pages(1));
      expect(_page(tester, 0).width, 720);
      await tester.key(LogicalKeyboardKey.escape);
      await tester.open(() => _pages(1), around: _phone);
      expect(_page(tester, 0).width, 390 - 28);
    });

    testWidgets('document-viewer/zoom the actions and the keys zoom from 100 % to 400 %', (tester) async {
      await tester.open(() => _pages(2));
      final center = tester.getCenter(_area);
      final place = _layout(tester).placeAt(_layout(tester).size.center(Offset.zero));
      await tester.key(LogicalKeyboardKey.equal);
      expect(_zoom(tester), 1.5);
      expect(find.text('150%'), findsOneWidget);
      final after = _layout(tester).placeAt(_layout(tester).size.center(Offset.zero));
      expect(after.y, closeTo(place.y, 0.002), reason: 'The center stays');
      expect(after.x, closeTo(place.x, 0.002));
      expect(_page(tester, 0).center.dx, closeTo(center.dx, 0.5));
      for (var i = 0; i < 5; i++) {
        await tester.key(LogicalKeyboardKey.equal);
      }
      expect(_zoom(tester), 4);
      await tester.key(LogicalKeyboardKey.minus);
      expect(_zoom(tester), closeTo(4 / 1.5, 0.001));
      await tester.key(LogicalKeyboardKey.digit0);
      expect(_zoom(tester), 1);
      await tester.tap(_action('Zoom in'));
      await tester.pumpAndSettle();
      expect(_zoom(tester), 1.5);
    });

    testWidgets('document-viewer/zoom the lines of a rendered page do not break again', (tester) async {
      await tester.open(() => [_text(1, child: Text('A long text with many words. ' * 20))]);
      final before = tester.getRect(find.textContaining('A long text'));
      await tester.key(LogicalKeyboardKey.equal);
      final after = tester.getRect(find.textContaining('A long text'));
      expect(after.size, before.size * 1.5);
    });

    testWidgets('document-viewer/zoom a page with a builder gets the zoom at the end of a motion', (tester) async {
      final zooms = <double>[];
      await tester.open(
        () => [
          MonoDocumentPage.builder((context, zoom) {
            zooms.add(zoom);
            return const Text('Plan of the garden');
          }, label: 'Plan'),
        ],
        around: _phone,
      );
      expect(zooms, [1]);
      expect(tester.semanticsOf(find.byType(DocumentPage)).label, 'Page 1 of 1, Plan');
      final width = tester.getSize(find.text('Plan of the garden')).width;
      await tester.key(LogicalKeyboardKey.equal);
      expect(zooms, [1, 1.5], reason: 'The page gets the end of the motion, and one time only');
      expect(tester.getSize(find.text('Plan of the garden')).width, width);
      expect(tester.getRect(find.text('Plan of the garden')).width, closeTo(width * 1.5, 0.01));
      final (one, two) = await tester.twoFingers(tester.getCenter(_area), 60);
      for (var i = 0; i < 6; i++) {
        await two.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_zoom(tester), closeTo(2.25, 0.001));
      expect(zooms, [1, 1.5], reason: 'The fingers still move');
      await tester.pump(const Duration(milliseconds: 200));
      expect(zooms.last, closeTo(2.25, 0.001), reason: 'The fingers rest');
      await two.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await two.up();
      await tester.pump();
      expect(zooms.last, closeTo(2.75, 0.001), reason: 'At the release');
      await one.up();
      await tester.pumpAndSettle();
      expect(zooms, hasLength(4));
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(tester.getCenter(_area));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      for (var i = 0; i < 3; i++) {
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(zooms, hasLength(4), reason: 'The wheel still turns');
      await tester.pump(const Duration(milliseconds: 200));
      expect(zooms, hasLength(5));
      expect(zooms.last, closeTo(_zoom(tester), 0.001));
    });

    testWidgets('document-viewer/zoom a step of a pinch does not build the pages again', (tester) async {
      await tester.open(() => _pages(300), around: _phone);
      final (one, two) = await tester.twoFingers(tester.getCenter(_area), 40);
      await tester.pump();
      final built = <Type>[];
      debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget.runtimeType);
      await two.moveBy(const Offset(2, 0));
      await tester.pump();
      debugOnRebuildDirtyWidget = null;
      expect(built, isNot(contains(DocumentPage)));
      expect(built, isNot(contains(DocumentView)));
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
    });

    testWidgets('document-viewer/zoom a pinch keeps the place below the fingers, and it has a limit', (tester) async {
      await tester.open(() => _pages(4), around: _phone);
      await tester.drag(_area, const Offset(0, -500));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(_area);
      final center = tester.getCenter(_area) + const Offset(30, -80);
      final (one, two) = await tester.twoFingers(center, 40);
      await tester.pump();
      final place = _layout(tester).placeAt(center - top);
      await one.moveBy(const Offset(-40, 0));
      await two.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(_zoom(tester), closeTo(2, 0.001));
      var now = _layout(tester).placeAt(center - top);
      expect(now.page, place.page);
      expect(now.x, closeTo(place.x, 0.001));
      expect(now.y, closeTo(place.y, 0.001));
      await one.moveBy(const Offset(20, 60));
      await two.moveBy(const Offset(20, 60));
      await tester.pump();
      now = _layout(tester).placeAt(center + const Offset(20, 60) - top);
      expect(now.y, closeTo(place.y, 0.001), reason: 'The page follows the two fingers');
      await one.moveBy(const Offset(-160, 0));
      await two.moveBy(const Offset(160, 0));
      await tester.pump();
      expect(_zoom(tester), inExclusiveRange(4, 5.5));
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
      expect(_zoom(tester), 4);
    });

    testWidgets('document-viewer/zoom a release near 100 % gives 100 %', (tester) async {
      await tester.open(() => _pages(2), around: _phone);
      final (one, two) = await tester.twoFingers(tester.getCenter(_area), 100);
      await two.moveBy(const Offset(8, 0));
      await tester.pump();
      expect(_zoom(tester), closeTo(1.04, 0.001));
      await two.up();
      await one.up();
      await tester.pumpAndSettle();
      expect(_zoom(tester), 1);
    });

    testWidgets('document-viewer/zoom a second finger starts a pinch while the first one scrolls', (tester) async {
      await tester.open(() => _pages(4), around: _phone);
      final center = tester.getCenter(_area);
      final one = await tester.startGesture(center);
      for (var i = 0; i < 5; i++) {
        await one.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final scrolled = _layout(tester).placeAt(Offset.zero);
      expect(scrolled.y > 0 || scrolled.page > 0, isTrue);
      final two = await tester.startGesture(center + const Offset(100, -150));
      await tester.pump();
      await two.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(_zoom(tester), closeTo(2, 0.001));
      await two.up();
      final still = _layout(tester).placeAt(Offset.zero);
      await one.moveBy(const Offset(0, -40));
      await one.up();
      await tester.pumpAndSettle();
      expect(_layout(tester).placeAt(Offset.zero).y, closeTo(still.y, 0.001), reason: 'No scroll after a pinch');
    });

    testWidgets('document-viewer/zoom a third finger does nothing', (tester) async {
      await tester.open(() => _pages(5), around: _phone);
      final center = tester.getCenter(_area), top = tester.getTopLeft(_area);
      for (final scrolls in [false, true]) {
        await tester.key(LogicalKeyboardKey.digit0);
        await tester.key(LogicalKeyboardKey.home);
        await tester.key(LogicalKeyboardKey.pageDown);
        final one = await tester.startGesture(center - const Offset(40, 0));
        for (var i = 0; scrolls && i < 4; i++) {
          await one.moveBy(Offset(0, i.isEven ? 30 : -30));
          await tester.pump(const Duration(milliseconds: 16));
        }
        final two = await tester.startGesture(center + const Offset(40, 0));
        await two.moveBy(const Offset(40, 0));
        await tester.pump();
        final middle = center + const Offset(20, 0) - top;
        final place = _layout(tester).placeAt(middle);
        final three = await tester.startGesture(center + const Offset(0, 100));
        Future<void> move() async {
          for (var i = 0; i < 10; i++) {
            await three.moveBy(const Offset(0, -20));
            await tester.pump(const Duration(milliseconds: 16));
          }
        }

        await move();
        void expectStill(String reason) {
          final now = _layout(tester).placeAt(middle);
          expect(now.page, place.page, reason: reason);
          expect(now.y, closeTo(place.y, 0.001), reason: reason);
        }

        expectStill('In the pinch');
        final zoom = _zoom(tester);
        await three.up();
        await tester.pump();
        await two.moveBy(const Offset(20, 0));
        await tester.pump();
        expect(_zoom(tester), greaterThan(zoom), reason: 'The pinch goes on after the third finger');
        await two.moveBy(const Offset(-20, 0));
        await one.up();
        await two.up();
        await tester.pumpAndSettle();
        expectStill('After the pinch');
      }
    });

    testWidgets('document-viewer/zoom the user can scroll while a zoom moves', (tester) async {
      await tester.open(() => _pages(5), around: _phone);
      final at = tester.getCenter(_area);
      Future<double> drag({required int wait}) async {
        for (final key in [LogicalKeyboardKey.digit0, LogicalKeyboardKey.home, LogicalKeyboardKey.pageDown]) {
          await tester.key(key);
        }
        await tester.tapAt(at);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(at);
        await tester.pump();
        await tester.pump(Duration(milliseconds: wait));
        final finger = await tester.startGesture(at);
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, -15));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 500));
        await finger.up();
        await tester.pumpAndSettle();
        expect(_zoom(tester), 2);
        return _start(tester, 1);
      }

      expect(await drag(wait: 50), closeTo(await drag(wait: 2000), 1), reason: 'With a finger');
      Future<double> press(LogicalKeyboardKey? key, {required bool quick}) async {
        for (final key in [LogicalKeyboardKey.digit0, LogicalKeyboardKey.home, LogicalKeyboardKey.pageDown]) {
          await tester.key(key);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        if (!quick) await tester.pumpAndSettle();
        if (key != null) await tester.key(key);
        await tester.pumpAndSettle();
        expect(_zoom(tester), 1.5);
        return _start(tester, 1);
      }

      final still = await press(null, quick: true);
      expect(await press(LogicalKeyboardKey.arrowDown, quick: false), closeTo(still - 50, 0.5));
      expect(await press(LogicalKeyboardKey.arrowDown, quick: true), closeTo(still - 50, 0.5));
    });

    testWidgets('document-viewer/zoom a key that goes to a place also goes there while a zoom moves', (tester) async {
      await tester.open(() => _pages(5));
      final area = tester.getRect(_area);
      Future<void> during(LogicalKeyboardKey key) async {
        await tester.key(LogicalKeyboardKey.digit0);
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        await tester.key(key);
        expect(_zoom(tester), 1.5);
      }

      await during(LogicalKeyboardKey.pageDown);
      expect(_start(tester, 1), closeTo(16, 1));
      await during(LogicalKeyboardKey.end);
      expect(_page(tester, 4).bottom, closeTo(area.bottom - 16, 1));
      await during(LogicalKeyboardKey.pageUp);
      expect(_start(tester, 3), closeTo(16, 1));
      await during(LogicalKeyboardKey.home);
      expect(_start(tester, 0), closeTo(16, 1));
      await tester.key(LogicalKeyboardKey.escape);
      // The pages are so low that the place of the zoom still shows after the way to the next page.
      const low = MonoDocumentPage.image(SampleImage(1, height: 100), size: Size(800, 100));
      await tester.open(() => [for (var i = 0; i < 30; i++) low]);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      await tester.key(LogicalKeyboardKey.pageDown);
      expect(_layout(tester).placeAt(const Offset(400, 17)).y, lessThan(0.01), reason: 'At the start of a page');
    });

    testWidgets('document-viewer/zoom a zoom stops the way to the next page', (tester) async {
      await tester.open(() => _pages(5));
      final center = _layout(tester).size.center(Offset.zero);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final before = _layout(tester).placeAt(center);
      expect(before.y, greaterThan(0.6));
      await tester.key(LogicalKeyboardKey.equal);
      final after = _layout(tester).placeAt(center);
      expect(after.page, before.page);
      expect(after.y, closeTo(before.y, 0.01));
    });

    testWidgets('document-viewer/zoom a double tap changes between 100 % and 200 % at its place', (tester) async {
      await tester.open(() => _pages(2), around: _phone);
      final at = tester.getCenter(_area) + const Offset(60, 100);
      final top = tester.getTopLeft(_area);
      final place = _layout(tester).placeAt(at - top);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at + const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(_zoom(tester), 2);
      expect(_layout(tester).placeAt(at + const Offset(4, 4) - top).y, closeTo(place.y, 0.02));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(_zoom(tester), 1);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(_zoom(tester), 1, reason: 'Two slow taps');
    });

    testWidgets('document-viewer/zoom a double tap on a control of a page is not a zoom', (tester) async {
      var presses = 0;
      await tester.open(
        () => [
          _text(
            1,
            child: Center(
              child: MonoButton(onPressed: () => presses++, child: const Text('Pay')),
            ),
          ),
        ],
        around: _phone,
      );
      await tester.tap(find.text('Pay'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Pay'));
      await tester.pumpAndSettle();
      expect(presses, 2);
      expect(_zoom(tester), 1);
    });

    testWidgets('document-viewer/zoom Control and the wheel zoom at the pointer, and the wheel alone scrolls', (
      tester,
    ) async {
      await tester.open(() => _pages(3));
      final at = tester.getCenter(_area) + const Offset(100, 50);
      final top = tester.getTopLeft(_area);
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 300)));
      await tester.pumpAndSettle();
      expect(_zoom(tester), 1);
      expect(_page(tester, 0).top, closeTo(top.dy + 16 - 300, 0.5));
      final place = _layout(tester).placeAt(at - top);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
      await tester.pump();
      expect(_zoom(tester), closeTo(1.4918, 0.001), reason: 'One event has a limit of 40 pixels');
      expect(_layout(tester).placeAt(at - top).y, closeTo(place.y, 0.001));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 200)));
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(_zoom(tester), closeTo(1, 0.001));
    });

    testWidgets('document-viewer/zoom a pinch on a trackpad', (tester) async {
      await tester.open(() => _pages(3));
      final at = tester.getCenter(_area);
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(at);
      await pad.panZoomUpdate(at, scale: 1.5);
      await pad.panZoomUpdate(at, scale: 2);
      await tester.pump();
      expect(_zoom(tester), closeTo(2, 0.001));
      await pad.panZoomEnd();
      await tester.pumpAndSettle();
      expect(_zoom(tester), 2);
      final before = _page(tester, 0).top;
      await pad.panZoomStart(at);
      for (var i = 1; i <= 5; i++) {
        await pad.panZoomUpdate(at, pan: Offset(0, -20.0 * i));
      }
      await tester.pump();
      expect(_page(tester, 0).top, lessThan(before), reason: 'Two fingers with no pinch scroll');
      await pad.panZoomEnd();
      await tester.pumpAndSettle();
    });

    testWidgets('document-viewer/zoom one finger moves a page with zoom in the two directions', (tester) async {
      await tester.open(() => _pages(2), around: _phone);
      await tester.key(LogicalKeyboardKey.equal);
      await tester.key(LogicalKeyboardKey.equal);
      final before = _page(tester, 0).topLeft;
      await tester.timedDrag(_area, const Offset(-80, -120), const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final moved = _page(tester, 0).topLeft - before;
      expect(moved.dx, lessThan(-50));
      expect(moved.dy, lessThan(-80));
    });

    testWidgets('document-viewer/zoom-actions the percent is between the actions, and one is disabled at a limit', (
      tester,
    ) async {
      await tester.open(() => _pages(2));
      double x(Finder finder) => tester.getCenter(finder).dx;
      expect(x(_action('Zoom out')), lessThan(x(find.text('100%'))));
      expect(x(find.text('100%')), lessThan(x(_action('Zoom in'))));
      bool enabled(String name) => tester.semanticsOf(_action(name)).hasAction(SemanticsAction.tap);
      expect((enabled('Zoom out'), enabled('Zoom in')), (false, true));
      for (var i = 0; i < 4; i++) {
        await tester.key(LogicalKeyboardKey.equal);
      }
      expect((enabled('Zoom out'), enabled('Zoom in')), (true, false));
    });

    testWidgets('document-viewer/zoom-actions in the full screen, they show only with the focus of the keyboard', (
      tester,
    ) async {
      await tester.open(() => _pages(2), around: _phone, onShare: (_) {});
      Rect name() => tester.getRect(find.ancestor(of: find.text(_name), matching: find.byType(Expanded)).first);
      final before = name().width;
      expect(tester.semanticsOf(_action('Zoom in')).label, 'Zoom in');
      expect(_action('Zoom in').hitTestable(), findsNothing);
      final order = <String?>[];
      for (var i = 0; i < 5; i++) {
        await tester.tab(back: true);
        await tester.pump();
        order.add(primaryFocus?.context?.findAncestorWidgetOfExactType<MonoIconButton>()?.label);
        final shows = _action('Zoom in').hitTestable().evaluate().isNotEmpty;
        expect(shows, order.last?.startsWith('Zoom') ?? false, reason: '$order');
        expect(name().width, shows ? lessThan(before - 80) : before);
      }
      expect(order.take(3), ['Share', 'Zoom in', 'Zoom out']);
    });

    testWidgets('document-viewer/zoom-actions with a large text in the full screen, they have a line below the name', (
      tester,
    ) async {
      const title = 'photos-of-the-summer-workshop-in-the-garden-2026.pdf';
      for (final direction in TextDirection.values) {
        await tester.open(
          () => _pages(2),
          name: title,
          around: Around(size: Windows.narrow, textSize: 2, direction: direction),
          onShare: (_) {},
        );
        final name = tester.getRect(find.text(title));
        final top = tester.getRect(_area).top;
        final order = <String?>[];
        for (var i = 0; i < 4; i++) {
          await tester.tab(back: true);
          await tester.pumpAndSettle();
          order.add(_focused);
          final shows = _focused!.startsWith('Zoom');
          expect(_action('Zoom in').hitTestable(), shows ? findsOneWidget : findsNothing, reason: '$order');
          expect(tester.getSize(find.text(title)), name.size, reason: 'The name keeps its width');
          if (!shows) {
            expect(tester.getRect(_area).top, top, reason: 'The hidden actions take no height');
            continue;
          }
          final action = tester.getRect(_action(_focused!));
          expect(action.top, greaterThanOrEqualTo(tester.getRect(find.text(title)).bottom));
          expect(action.bottom, lessThan(tester.getRect(_area).top));
          expect(tester.getSize(_area).height, greaterThan(300));
        }
        expect(order, ['Share', 'Zoom in', 'Zoom out', 'Close']);
        order.clear();
        for (var i = 0; i < 3; i++) {
          await tester.tab();
          await tester.pumpAndSettle();
          order.add(_focused);
        }
        expect(order, ['Zoom out', 'Zoom in', 'Share'], reason: 'The same sequence in the two directions');
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('document-viewer/zoom-actions a screen reader hears the new zoom', (tester) async {
      await tester.open(() => _pages(2));
      await tester.key(LogicalKeyboardKey.equal);
      expect(tester.spoken().first, '150%');
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(_action('Zoom in'));
      await tester.pumpAndSettle();
      expect(tester.spoken().first, '225%');
      await tester.pump(const Duration(seconds: 1));
      await tester.key(LogicalKeyboardKey.digit0);
      expect(tester.spoken().first, '100%');
    });

    testWidgets('document-viewer/motion a zoom of an action moves, and with reduced motion it is there at once', (
      tester,
    ) async {
      for (final reduced in [false, true]) {
        await tester.open(() => _pages(2), around: _wide.copyWith(reducedMotion: reduced));
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(_zoom(tester), reduced ? 1.5 : inExclusiveRange(1, 1.5));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final distance = (_page(tester, 1).top - tester.getRect(_area).top - 16).abs();
        expect(distance, reduced ? lessThan(1) : greaterThan(1));
        await tester.pumpAndSettle();
        final (one, two) = await tester.twoFingers(tester.getCenter(_area), 50);
        await two.moveBy(const Offset(-20, 0));
        await tester.pump();
        expect(_zoom(tester), closeTo(1.2, 0.001), reason: 'The page follows the fingers in each case');
        await one.up();
        await two.up();
        await tester.pumpAndSettle();
        await tester.key(LogicalKeyboardKey.escape);
      }
    });
  });

  group('the keys', () {
    testWidgets('document-viewer/keys the area has the focus, thus an arrow key scrolls at once', (tester) async {
      await tester.open(() => _pages(3));
      final before = _page(tester, 0).top;
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(_page(tester, 0).top, before - 50);
      await tester.key(LogicalKeyboardKey.arrowUp);
      expect(_page(tester, 0).top, before);
      await tester.key(LogicalKeyboardKey.space);
      expect(_page(tester, 0).top, lessThan(before - 300));
      final area = tester.semanticsOf(find.byType(DocumentRing));
      expect(area.label, 'Pages');
      expect(area.flagsCollection.isFocused, ui.Tristate.isTrue);
    });

    testWidgets('document-viewer/keys Page Down goes to the start of the next page, and a screen reader hears it', (
      tester,
    ) async {
      await tester.open(() => [_text(1, height: 1500), _text(2), _text(3), _text(4)]);
      double distance(int i) => _page(tester, i).top - tester.getRect(_area).top;
      for (final (key, page) in [
        (LogicalKeyboardKey.pageDown, 1),
        (LogicalKeyboardKey.pageDown, 2),
        (LogicalKeyboardKey.pageUp, 1),
      ]) {
        await tester.key(key);
        expect(distance(page), closeTo(16, 1));
        expect(tester.spoken().first, 'Page ${page + 1} of 4');
        await tester.pump(const Duration(seconds: 1));
      }
    });

    testWidgets('document-viewer/keys End goes to the end, also when the last pages get their height only then', (
      tester,
    ) async {
      final height = ValueNotifier<double>(2400);
      addTearDown(height.dispose);
      await tester.open(
        () => [
          for (var i = 0; i < 12; i++)
            _text(
              i,
              child: ValueListenableBuilder(
                valueListenable: height,
                builder: (context, height, _) => SizedBox(height: height),
              ),
            ),
        ],
      );
      double end() => tester.getRect(_area).bottom - _page(tester, 11).bottom;
      await tester.key(LogicalKeyboardKey.end);
      expect(end(), closeTo(16, 1));
      height.value = 3000;
      await tester.pumpAndSettle();
      expect(end(), closeTo(16, 1), reason: 'The page grows, for example because its images load');
      await tester.key(LogicalKeyboardKey.arrowUp);
      expect(end(), closeTo(16 - 50, 1));
      double part() => _layout(tester).placeAt(const Offset(400, 16)).y;
      final before = part();
      height.value = 3300;
      await tester.pumpAndSettle();
      expect(part(), closeTo(before, 0.001), reason: 'After a scroll, the part at the top stays');
      expect(end(), lessThan(16 - 60));
    });

    testWidgets('document-viewer/keys two quick keys go two pages', (tester) async {
      await tester.open(() => _pages(6));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(_page(tester, 2).top - tester.getRect(_area).top, closeTo(16, 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 30));
      final finger = await tester.startGesture(tester.getCenter(_area));
      await finger.moveBy(const Offset(0, 60));
      await finger.moveBy(const Offset(0, 60));
      await tester.pump();
      final held = _page(tester, 2).top;
      await tester.pump(const Duration(milliseconds: 400));
      expect(_page(tester, 2).top, held, reason: 'A finger stops the travel');
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('document-viewer/keys short pages: the next key counts from the last one', (tester) async {
      const size = Size(800, 300);
      await tester.open(
        () => [for (var i = 0; i < 9; i++) MonoDocumentPage.image(SampleImage(i, height: 300), size: size)],
      );
      for (var i = 1; i < 4; i++) {
        await tester.key(LogicalKeyboardKey.pageDown);
        expect(_page(tester, i).top - tester.getRect(_area).top, closeTo(16, 1), reason: 'Page ${i + 1}');
      }
      await tester.drag(_area, const Offset(0, -300));
      await tester.pumpAndSettle();
      final text = tester.widget<Text>(find.textContaining(' / 9')).data!;
      final shown = int.parse(text.split(' ').first);
      await tester.pump(const Duration(seconds: 3));
      await tester.key(LogicalKeyboardKey.pageUp);
      expect(tester.spoken().first, 'Page ${shown - 1} of 9', reason: 'After a scroll, it counts from the counter');
    });

    for (final (name, entry) in [
      ('a field', const MonoTextField(label: 'Note')),
      ('a text editor', const MonoRichTextEditor(label: 'Note')),
    ]) {
      testWidgets('document-viewer/keys $name in a page keeps its keys', (tester) async {
        await tester.open(() => [_text(1, child: Center(child: entry)), _text(2)]);
        await tester.tapAt(tester.getCenter(find.byWidget(entry)) + const Offset(0, 10));
        await tester.pumpAndSettle();
        expect(WrittenText.focused, isNotNull);
        final before = _page(tester, 0);
        for (final key in [LogicalKeyboardKey.minus, LogicalKeyboardKey.equal, LogicalKeyboardKey.pageDown]) {
          await tester.key(key);
        }
        expect(_zoom(tester), 1);
        expect(_page(tester, 0), before);
        await tester.tapAt(_page(tester, 0).topLeft + const Offset(20, 20));
        await tester.pumpAndSettle();
        await tester.key(LogicalKeyboardKey.equal);
        expect(_zoom(tester), 1.5, reason: 'A press on the page gives the focus to the area');
      });
    }

    testWidgets('document-viewer/keys the ring has two lines, thus it shows on each page', (tester) async {
      await tester.open(() => _pages(2));
      Iterable<Color> lines() => tester
          .widgetList<DecoratedBox>(find.descendant(of: find.byType(DocumentRing), matching: find.byType(DecoratedBox)))
          .map((box) => (box.decoration as BoxDecoration).border)
          .whereType<Border>()
          .map((border) => border.top.color);
      final color = tester.monoAt(_area).color;
      expect(lines(), isNot(contains(color.ring)), reason: 'The viewer opened with a finger');
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(lines(), containsAllInOrder([color.ring, color.surface]));
    });
  });

  group('the header', () {
    testWidgets('document-viewer/close VoiceOver hears Close one time in the full screen, and before the pages', (
      tester,
    ) async {
      for (final (around, count) in [(_phone, 1), (_wide, 2)]) {
        await tester.open(() => _pages(3), around: around);
        final spoken = tester.spoken();
        expect(spoken.where((text) => text.split(' | ').first == 'Close'), hasLength(count));
        if (count == 1) {
          expect(
            spoken.indexWhere((text) => text.startsWith('Close')),
            lessThan(spoken.indexWhere((text) => text.startsWith('Page 1'))),
          );
        }
        await tester.pumpMono(const SizedBox());
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('document-viewer/save Download in a wide window, and Share in a narrow one', (tester) async {
      final log = <String>[];
      for (final (around, given, name) in [
        (_wide, 'both', 'Download'),
        (_phone, 'both', 'Share'),
        (_wide, 'share', 'Share'),
        (_phone, 'download', 'Download'),
      ]) {
        log.clear();
        await tester.open(
          () => _pages(1),
          around: around,
          onDownload: given == 'share' ? null : () => log.add('Download'),
          onShare: given == 'download' ? null : (origin) => log.add('Share ${origin.size.longestSide >= 32}'),
        );
        final other = name == 'Share' ? 'Download' : 'Share';
        expect(_action(other), findsNothing);
        await tester.tap(_action(name));
        await tester.pumpAndSettle();
        expect(log, [name == 'Share' ? 'Share true' : name]);
        expect(_viewer, findsOneWidget);
        await tester.key(LogicalKeyboardKey.escape);
      }
      await tester.open(() => _pages(1));
      expect(_action('Share'), findsNothing);
      expect(_action('Download'), findsNothing);
    });

    testWidgets('document-viewer/target an action is 32 px for pointer and 44 px for touch', (tester) async {
      for (final (density, side) in [(MonoDensity.pointer, 32.0), (MonoDensity.touch, 44.0)]) {
        await tester.open(
          () => _pages(1),
          around: _wide.copyWith(density: density),
          onDownload: () {},
        );
        for (final name in ['Close', 'Download', 'Zoom in']) {
          expect(tester.getSize(_action(name)).shortestSide, side, reason: name);
        }
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('the texts and the digits of the app', (tester) async {
      await tester.open(
        () => _pages(2),
        locale: const Locale('ar', 'EG'),
        messages: MonoDocumentViewerMessages(
          page: (position, count) => 'Blatt $position von $count',
          counter: (position, count) => '$position von $count',
          pages: 'Seiten',
          close: 'Fertig',
        ),
      );
      expect(_action('Fertig'), findsOneWidget);
      expect(find.text('\u0661 von \u0662'), findsOneWidget);
      expect(tester.semanticsOf(find.byType(DocumentPage).first).label, 'Blatt \u0661 von \u0662');
    });
  });

  group('the states', () {
    testWidgets('document-viewer/loading a spinner in the area, and the header stays', (tester) async {
      final answer = Completer<List<MonoDocumentPage>>();
      await tester.open(() => answer.future, settle: false, onDownload: () {});
      expect(find.byType(Spinner), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Loading')), findsOneWidget);
      expect(find.text(_name), findsOneWidget);
      expect(tester.semanticsOf(_action('Download')).hasAction(SemanticsAction.tap), isTrue);
      expect(tester.semanticsOf(_action('Zoom in')).hasAction(SemanticsAction.tap), isFalse);
      answer.complete(_pages(2));
      await tester.pumpAndSettle();
      expect(find.byType(Spinner), findsNothing);
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(_page(tester, 0).top, lessThan(tester.getRect(_area).top), reason: 'The area keeps the focus');
    });

    testWidgets('document-viewer/loading a page has its place before it loads, and a spinner', (tester) async {
      final photo = LateImage('page', height: 1200);
      await tester.open(() => [MonoDocumentPage.image(photo, size: const Size(1600, 1200)), _text(2)], settle: false);
      final before = _page(tester, 0);
      expect(before.size, const Size(720, 540));
      expect(find.byType(Spinner), findsOneWidget);
      photo.load();
      await tester.pumpAndSettle();
      expect(_page(tester, 0), before);
      expect(find.byType(Spinner), findsNothing);
    });

    testWidgets('document-viewer/loading a page that loads a second time shows a spinner in its place', (tester) async {
      final images = [for (var i = 0; i < 12; i++) LateImage('$i', width: 400, height: 700)];
      await tester.open(
        () => [for (final image in images) MonoDocumentPage.image(image, size: const Size(400, 500))],
        settle: false,
      );
      // The real image is higher, thus it also loads for this larger size.
      images.first.load();
      await tester.frames(4);
      images.first.load();
      await tester.frames(10);
      final height = _page(tester, 0).height;
      expect(height, 720 * 7 / 4);
      final requests = images.first.requests;
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.frames(10);
      // In a long document, the memory of the images is full.
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.frames(10);
      final spinner = find.descendant(of: find.byType(DocumentPage).first, matching: find.byType(Spinner));
      expect(images.first.requests, requests + 1);
      expect(spinner, findsOneWidget);
      expect(_page(tester, 0).height, height, reason: 'The page keeps the ratio of its image');
      images.first.load();
      await tester.frames(10);
      expect(spinner, findsNothing);
    });

    testWidgets('document-viewer/loading the app can change its own state in loadPages', (tester) async {
      for (final isLate in [false, true]) {
        var attempts = 0;
        List<MonoDocumentPage> pages() => ++attempts == 1 ? throw Exception('no connection') : _pages(1);
        await tester.pumpMono(_Loader(isLate ? () async => pages() : pages), around: _wide);
        await tester.tap(find.text('View'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Calls: ${isLate ? 3 : 1}', skipOffstage: false), findsOneWidget);
        expect(find.text('Cannot show the document'), findsOneWidget);
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Text of page 1'), findsOneWidget);
        expect(attempts, 2);
        await tester.key(LogicalKeyboardKey.escape);
      }
    });

    testWidgets('document-viewer/failed the document: a text and Try again, and the focus stays', (tester) async {
      var attempts = 0;
      await tester.open(() async => ++attempts < 3 ? throw Exception('no connection') : _pages(2), onDownload: () {});
      expect(find.text('Cannot show the document'), findsOneWidget);
      expect(tester.spoken(), contains('Cannot show the document'));
      expect(_action('Download'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Cannot show the document'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(attempts, 3);
      expect(_page(tester, 0).width, 720);
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(_page(tester, 0).top, lessThan(tester.getRect(_area).top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('document-viewer/failed an error in the code of the app also goes to the log', (tester) async {
      await tester.open(() => throw StateError('defect'));
      expect(tester.takeException(), isStateError);
      expect(find.text('Cannot show the document'), findsOneWidget);
      await tester.key(LogicalKeyboardKey.escape);
      await tester.open(() => []);
      expect(find.text('Cannot show the document'), findsOneWidget, reason: 'A document with no pages');
    });

    testWidgets('document-viewer/failed one page: the other pages stay, and Try again loads only this page', (
      tester,
    ) async {
      final photo = LateImage('page', height: 1200);
      await tester.open(() => [MonoDocumentPage.image(photo, size: const Size(1600, 1200)), _text(2)], settle: false);
      photo.fail();
      await tester.pumpAndSettle();
      expect(find.text('Cannot show the page'), findsOneWidget);
      expect(find.text('Text of page 2'), findsOneWidget);
      expect(_page(tester, 0).size, const Size(720, 540));
      expect(tester.semanticsOf(find.byType(DocumentPage).first).label, 'Page 1 of 2');
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(photo.requests, 2);
      photo.load();
      await tester.pumpAndSettle();
      expect(find.text('Cannot show the page'), findsNothing);
      await tester.key(LogicalKeyboardKey.arrowDown);
      expect(_page(tester, 0).top, lessThan(tester.getRect(_area).top + 16), reason: 'The focus stays in the viewer');
    });

    testWidgets('an answer after the close does nothing', (tester) async {
      final answer = Completer<List<MonoDocumentPage>>();
      await tester.open(() => answer.future, settle: false);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      answer.complete(_pages(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  final samples = <String, WidgetBuilder>{
    'pages': (_) => _view(() => _pages(3), onDownload: () {}, onShare: (_) {}),
    'failed': (_) => _view(() => throw Exception('no connection'), onShare: (_) {}),
    'a page that fails': (_) => _view(() => const [MonoDocumentPage.image(BrokenImage(), size: Size(1600, 400))]),
  };
  sizeTests('document-viewer', samples);
  targetTests('document-viewer', samples);
  contrastTests('document-viewer', samples);
  backTests(
    'document-viewer',
    page: (_) => _button(() => _pages(2)),
    open: (tester) => tester.tap(find.text('View')),
    surface: () => _viewer,
  );
  changeTests(
    'document-viewer',
    page: (_) => _button(() => _pages(2)),
    open: (tester) => tester.tap(find.text('View')),
    // A page keeps the direction of its own text, thus this looks at the header.
    content: () => _action('Close'),
    around: _wide,
  );
}

/// An image that cannot load.
class BrokenImage extends ImageProvider<BrokenImage> {
  const BrokenImage();

  @override
  Future<BrokenImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(BrokenImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Future<ImageInfo>.error(Exception('no image')));
}
