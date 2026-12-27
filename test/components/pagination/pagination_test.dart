import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/focus_spot.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/pagination/page_window.dart';
import 'package:monorithm_ui/src/components/pagination/pagination.dart';
import 'package:monorithm_ui/src/components/pagination/pagination_more.dart';
import 'package:monorithm_ui/src/components/pagination/pagination_pages.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

// n/a pagination/forced-colors: Flutter has no forced colors.

const _wide = Around(size: Size(900, 800));
const _computer = Around(size: Size(900, 800), density: MonoDensity.pointer);

void main() {
  Widget pages({int page = 6, int? count = 12, ValueChanged<int>? onPageChanged}) =>
      MonoPagination.pages(page: page, pageCount: count, onPageChanged: onPageChanged ?? (_) {});
  Widget more({int shown = 20, int total = 1200, bool loading = false, VoidCallback? onLoadMore}) =>
      MonoPagination.loadMore(shown: shown, total: total, loading: loading, onLoadMore: onLoadMore ?? () {});
  Widget auto({int page = 2, int? count = 5, int shown = 20, ValueChanged<int>? onPageChanged}) => MonoPagination(
    page: page,
    pageCount: count,
    onPageChanged: onPageChanged ?? (_) {},
    shown: shown,
    total: 86,
    onLoadMore: () {},
  );

  Finder control(Object name) => find.byWidgetPredicate((widget) => widget is Pressable && widget.label == name);
  Finder page(int page) => control('Page $page');
  final previous = control('Previous page'), next = control('Next page');
  final loadMore = find.descendant(of: find.byType(MonoButton), matching: find.byType(Pressable));
  bool ring(WidgetTester tester, Finder part) =>
      tester.widget<FocusRing>(find.descendant(of: part, matching: find.byType(FocusRing)).first).show;
  bool hasFocus(WidgetTester tester, Finder part) {
    final focused = FocusManager.instance.primaryFocus!.context!;
    final target = part.evaluate().single;
    var isIn = focused == target;
    focused.visitAncestorElements((element) => !(isIn = isIn || element == target));
    return isIn;
  }

  BoxDecoration look(WidgetTester tester, Finder part) =>
      tester.widget<DecoratedBox>(find.descendant(of: part, matching: find.byType(DecoratedBox)).first).decoration
          as BoxDecoration;
  TextStyle style(WidgetTester tester, Finder part) => tester
      .renderObject<RenderParagraph>(find.descendant(of: part, matching: find.byType(RichText)).first)
      .text
      .style!;

  testWidgets('pagination/role pagination/current pagination/ends: the semantics', (tester) async {
    await tester.pumpMono(pages(page: 1), around: _wide);
    expect(tester.semanticsOf(find.bySemanticsLabel('Pagination')).role, SemanticsRole.navigation);
    expect(tester.semanticsOf(page(1)).flagsCollection.isSelected, Tristate.isTrue);
    expect(tester.semanticsOf(page(1)).flagsCollection.isButton, isTrue);
    expect(tester.semanticsOf(page(2)).flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.semanticsOf(previous).flagsCollection.isEnabled, Tristate.isFalse);
    expect(tester.semanticsOf(next).flagsCollection.isEnabled, Tristate.isTrue);
    expect(tester.spoken(), ['Pagination', 'Previous page', 'Page 1', 'Page 2', 'Page 3', 'Page 12', 'Next page']);
    await tester.pumpMono(pages(page: 12), around: _wide);
    expect(tester.semanticsOf(next).flagsCollection.isEnabled, Tristate.isFalse);
    // The name has the number that shows.
    await tester.pumpMono(pages(page: 1200, count: 1200), around: _wide);
    expect(control('Page 1,200'), findsOneWidget);
    expect(find.text('1,200'), findsOneWidget);
  });

  testWidgets('pagination/current: the fill, the border, and the weight', (tester) async {
    await tester.pumpMono(pages(), around: _computer);
    final mono = tester.monoAt(find.byType(MonoPagination));
    expect(look(tester, page(6)).color, mono.color.selected);
    expect(look(tester, page(6)).border, Border.all(color: mono.color.line));
    expect(style(tester, page(6)).fontWeight, mono.fontWeight.strong);
    expect(style(tester, page(6)).color, mono.color.fgStrong);
    expect(style(tester, page(5)).fontWeight, mono.fontWeight.regular);
    expect(style(tester, page(5)).color, mono.color.fg2);
    expect(look(tester, page(5)).color!.a, 0);
    await tester.hover(page(5));
    await tester.pumpAndSettle();
    expect(look(tester, page(5)).color, mono.color.hover);
    // The list became shorter than the current page.
    await tester.pumpMono(pages(page: 9, count: 3), around: _computer);
    expect(tester.semanticsOf(page(3)).flagsCollection.isSelected, Tristate.isTrue);
    await tester.pumpMono(pages(page: 0, count: 3), around: _computer);
    expect(tester.semanticsOf(page(1)).flagsCollection.isSelected, Tristate.isTrue);
  });

  testWidgets('pagination/layouts: the width of the window selects one part', (tester) async {
    for (final (width, hasPages) in [(320.0, false), (767.0, false), (768.0, true), (1300.0, true)]) {
      await tester.pumpMono(auto(), around: Around(size: Size(width, 800)));
      expect(find.byType(PaginationPages), hasPages ? findsOneWidget : findsNothing, reason: '$width');
      expect(find.byType(PaginationMore), hasPages ? findsNothing : findsOneWidget, reason: '$width');
    }
    await tester.pumpMono(pages());
    expect(find.byType(PaginationPages), findsOneWidget);
    await tester.pumpMono(more(), around: _wide);
    expect(find.byType(PaginationMore), findsOneWidget);
  });

  test('pagination/window: the pages that show', () {
    const gap = null;
    expect(pageWindow(1, 1), [1]);
    expect(pageWindow(1, 2), [1, 2]);
    expect(pageWindow(1, 5), [1, 2, 3, 4, 5], reason: 'A gap of one page shows the page');
    expect(pageWindow(1, 12), [1, 2, 3, gap, 12]);
    expect(pageWindow(2, 12), [1, 2, 3, gap, 12]);
    expect(pageWindow(4, 12), [1, 2, 3, 4, 5, gap, 12]);
    expect(pageWindow(6, 12), [1, gap, 5, 6, 7, gap, 12]);
    expect(pageWindow(9, 12), [1, gap, 8, 9, 10, 11, 12]);
    expect(pageWindow(12, 12), [1, gap, 10, 11, 12]);
    for (var count = 1; count < 15; count++) {
      for (var page = 1; page <= count; page++) {
        final shown = pageWindow(page, count).nonNulls;
        expect(shown, containsAll({1, page, count, if (page > 1) page - 1, if (page < count) page + 1}));
        expect(shown.toSet(), hasLength(shown.length));
      }
    }
  });

  test('pagination/window: the pages that show in a place that is too narrow for them', () {
    const gap = null;
    expect(pageWindow(6, 12, near: false), [1, gap, 6, gap, 12]);
    expect(pageWindow(1, 12, near: false), [1, gap, 12]);
    expect(pageWindow(12, 12, near: false), [1, gap, 12]);
    expect(pageWindow(3, 12, near: false), [1, 2, 3, gap, 12], reason: 'A gap of one page shows the page');
    expect(pageWindow(2, 3, near: false), [1, 2, 3]);
    for (var count = 1; count < 15; count++) {
      for (var page = 1; page <= count; page++) {
        final shown = pageWindow(page, count, near: false).nonNulls;
        expect(shown, containsAll({1, page, count}));
        expect(pageWindow(page, count).nonNulls, containsAll(shown));
      }
    }
  });

  group('pagination/window on a phone:', () {
    final numbers = [for (var number = 1; number <= 12; number++) number];
    List<int> shown(WidgetTester tester) => [
      for (final number in numbers)
        if (find.text('$number').evaluate().isNotEmpty) number,
    ];
    // The place of an arrow, and of the letters of a number, on the screen.
    Rect icon(WidgetTester tester, Finder part) =>
        tester.getRect(find.descendant(of: part, matching: find.byType(MonoIcon)));
    Rect letters(WidgetTester tester, String text) {
      final box = tester.renderObject<RenderParagraph>(find.text(text));
      final rects = box.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
      return rects.first.toRect().shift(box.localToGlobal(Offset.zero));
    }

    testWidgets('the two arrows and the pages are on one line', (tester) async {
      for (final direction in TextDirection.values) {
        for (final (width, textSize, expected) in [
          // The places on a phone of 320, 330, 390, and 412 px, and a place with sufficient space.
          (288.0, 1.0, [1, 6, 12]),
          (288.0, 1.3, [1, 6, 12]),
          (298.0, 1.0, [1, 6, 12]),
          (358.0, 1.0, [1, 6, 12]),
          (358.0, 2.0, [1, 6, 12]),
          (380.0, 1.0, [1, 6, 12]),
          (400.0, 1.0, [1, 5, 6, 7, 12]),
        ]) {
          await tester.pumpMono(
            SizedBox(width: width, child: pages()),
            around: Around(size: const Size(430, 844), direction: direction, textSize: textSize),
          );
          final reason = '$width px, text $textSize, ${direction.name}';
          expect(tester.takeException(), isNull, reason: reason);
          expect(shown(tester), expected, reason: reason);
          expect(find.text('\u2026'), findsNWidgets(2), reason: reason);
          final line = icon(tester, previous).center.dy;
          expect(icon(tester, next).center.dy, line, reason: reason);
          final isLtr = direction == TextDirection.ltr;
          var edge = isLtr ? icon(tester, previous).right : icon(tester, previous).left;
          for (final rect in [for (final page in expected) letters(tester, '$page'), icon(tester, next)]) {
            expect(rect.center.dy, closeTo(line, 1), reason: reason);
            expect(isLtr ? rect.left > edge : rect.right < edge, isTrue, reason: reason);
            edge = isLtr ? rect.right : rect.left;
          }
          // The row starts at the start edge.
          final area = tester.getRect(find.byType(MonoPagination));
          expect(
            isLtr ? tester.getRect(previous).left : tester.getRect(previous).right,
            isLtr ? area.left : area.right,
          );
        }
      }
    });

    testWidgets('a gap sign gives its space only when the line has no place without it', (tester) async {
      for (final direction in TextDirection.values) {
        for (final (width, space) in [(700.0, 10.0), (358.0, 10.0), (292.0, 10.0), (288.0, 6.0), (276.0, 6.0)]) {
          await tester.pumpMono(
            pages(),
            around: Around(size: Size(width, 844), direction: direction),
          );
          final reason = '$width px, $direction';
          expect(icon(tester, next).center.dy, icon(tester, previous).center.dy, reason: reason);
          expect(shown(tester), width == 700 ? [1, 5, 6, 7, 12] : [1, 6, 12], reason: reason);
          final parts = [
            for (final slot in shown(tester)) tester.getRect(page(slot)),
            for (final sign in find.text('\u2026').evaluate())
              MatrixUtils.transformRect(
                (sign.renderObject! as RenderBox).getTransformTo(null),
                (sign.renderObject! as RenderBox).paintBounds,
              ),
          ]..sort((a, b) => a.left.compareTo(b.left));
          final signs = [
            for (final (index, part) in parts.indexed)
              if (part.height < 30) index,
          ];
          expect(signs, hasLength(2), reason: reason);
          for (final index in signs) {
            expect(parts[index].left - parts[index - 1].right, closeTo(space, 0.01), reason: 'Before a sign: $reason');
            expect(parts[index + 1].left - parts[index].right, closeTo(space, 0.01), reason: 'After a sign: $reason');
          }
        }
      }
    });

    testWidgets('when the short row is also too wide, it goes to a second line', (tester) async {
      await tester.pumpMono(SizedBox(width: 200, child: pages()));
      expect(shown(tester), [1, 6, 12]);
      expect(icon(tester, next).top, greaterThan(icon(tester, previous).bottom));
      expect(tester.getRect(next).top - tester.getRect(previous).bottom, 4);
      expect(tester.getRect(next).right, lessThanOrEqualTo(tester.getRect(find.byType(MonoPagination)).right));
    });

    testWidgets('a page that does not show has no semantics and no Tab stop', (tester) async {
      await tester.pumpMono(pages(), around: const Around(size: Size(358, 800)));
      expect(tester.spoken(), ['Pagination', 'Previous page', 'Page 1', 'Page 6', 'Page 12', 'Next page']);
      for (final part in [previous, page(1), page(6), page(12), next]) {
        await tester.tab();
        expect(ring(tester, part), isTrue);
      }
    });

    testWidgets('a press goes to the page that shows, and the pages come back with the space', (tester) async {
      var current = 6;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => pages(page: current, onPageChanged: (page) => setState(() => current = page)),
        ),
        around: const Around(size: Size(358, 800)),
      );
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(shown(tester), [1, 7, 12]);
      await tester.tap(page(12));
      await tester.pumpAndSettle();
      expect(current, 12);
      expect(shown(tester), [1, 10, 11, 12]);
      await tester.tap(page(1));
      await tester.pumpAndSettle();
      expect(current, 1);
      expect(shown(tester), [1, 2, 3, 12]);
      await tester.tap(page(3));
      await tester.pumpAndSettle();
      expect(current, 3);
      expect(shown(tester), [1, 2, 3, 12]);
      expect(icon(tester, next).center.dy, icon(tester, previous).center.dy);
    });

    testWidgets('pagination/focus-stays: a page that the narrower place hides gives its focus to the current page', (
      tester,
    ) async {
      await tester.pumpMono(pages(), around: const Around(size: Size(700, 390)));
      await tester.tab(times: 3);
      expect(ring(tester, page(5)), isTrue);
      await tester.pumpMono(pages(), around: const Around(size: Size(358, 800)));
      expect(page(5), findsNothing);
      expect(ring(tester, page(6)), isTrue);
      // An arrow keeps its focus.
      await tester.tab(times: 2);
      expect(ring(tester, next), isTrue);
      await tester.pumpMono(pages(), around: const Around(size: Size(700, 390)));
      expect(page(5), findsOneWidget);
      expect(ring(tester, next), isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.tab(times: 3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      expect(ring(tester, page(6)), isTrue, reason: 'Page 7 is a Tab stop again');
    });

    testWidgets('the pages show in a parent that asks for its size', (tester) async {
      for (final width in [298.0, 358.0, 420.0]) {
        for (final child in [IntrinsicWidth(child: pages()), IntrinsicHeight(child: pages())]) {
          await tester.pumpMono(
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: child,
            ),
            around: const Around(size: Size(430, 844)),
          );
          expect(tester.takeException(), isNull);
          expect(icon(tester, next).center.dy, icon(tester, previous).center.dy);
          expect(shown(tester), width == 420 ? [1, 5, 6, 7, 12] : [1, 6, 12]);
          expect(tester.getSize(find.byType(MonoPagination)).height, 44);
        }
      }
    });

    testWidgets('a parent can put a text on the line of the numbers', (tester) async {
      for (final around in const [Around(), Around(textSize: 2), _wide, _computer]) {
        await tester.pumpMono(
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Go to'),
              Expanded(child: pages()),
            ],
          ),
          around: around,
        );
        double line(String text) {
          final box = tester.renderObject<RenderParagraph>(find.text(text));
          return box.localToGlobal(Offset(0, box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!)).dy;
        }

        // The highest baseline is the one of the gap sign, which has a smaller text.
        expect(line('Go to'), closeTo(line('6'), 1), reason: '$around');
      }
    });

    testWidgets('pagination/window from 768 px, the pages next to the current page also show in a narrow place', (
      tester,
    ) async {
      await tester.pumpMono(SizedBox(width: 300, child: pages()), around: _wide);
      expect(shown(tester), [1, 5, 6, 7, 12]);
      expect(icon(tester, next).top, greaterThan(icon(tester, previous).bottom));
    });
  });

  testWidgets('pagination/one-page: one page shows nothing, and an unknown number keeps the pages', (tester) async {
    await tester.pumpMono(pages(page: 1, count: 1), around: _wide);
    expect(tester.getSize(find.byType(MonoPagination)), Size.zero);
    await tester.pumpMono(pages(page: 1, count: null), around: _wide);
    expect(find.byType(PaginationPages), findsNothing);
    await tester.pumpMono(pages(page: 2, count: 4), around: _wide);
    await tester.click(page(3));
    await tester.pumpMono(pages(page: 3, count: null), around: _wide);
    expect(page(4), findsOneWidget);
    expect(hasFocus(tester, page(3)), isTrue);
  });

  testWidgets('pagination/target pagination/direction: the sizes, the gaps, and the start edge', (tester) async {
    for (final (density, size) in [(MonoDensity.pointer, 32.0), (MonoDensity.touch, 44.0)]) {
      for (final direction in TextDirection.values) {
        await tester.pumpMono(
          SizedBox(width: 800, child: pages(page: 2, count: 4)),
          around: Around(size: _wide.size, density: density, direction: direction),
        );
        final area = tester.getRect(find.byType(MonoPagination));
        final isLtr = direction == TextDirection.ltr;
        var edge = isLtr ? area.left : area.right;
        for (final (index, part) in [previous, page(1), page(2), page(3), page(4), next].indexed) {
          final rect = tester.getRect(part);
          expect(rect.size, Size.square(size));
          expect(isLtr ? rect.left - edge : edge - rect.right, index == 0 ? 0 : 4);
          edge = isLtr ? rect.right : rect.left;
        }
        final mono = tester.monoAt(find.byType(MonoPagination));
        final icon = find.descendant(of: next, matching: find.byType(MonoIcon));
        expect(tester.getSize(icon), Size.square(mono.size.icon));
        expect(DefaultTextStyle.of(tester.element(icon)).style.color, mono.color.fg);
      }
    }
    await tester.pumpMono(pages(page: 123456, count: 123456), around: _computer);
    expect(tester.getSize(control('Page 123,456')).width, greaterThan(50));
    // A narrow place has a second line.
    await tester.pumpMono(SizedBox(width: 200, child: pages()));
    expect(tester.takeException(), isNull);
    expect(tester.getRect(next).top, greaterThan(tester.getRect(previous).bottom));
  });

  testWidgets('pagination/count pagination/direction: the count, and its message for a screen reader', (tester) async {
    await tester.pumpMono(more());
    final mono = tester.monoAt(find.byType(MonoPagination));
    final count = find.text('20 of 1,200');
    expect(tester.renderObject<RenderParagraph>(count).text.style!.color, mono.color.fgMuted);
    expect(tester.renderObject<RenderParagraph>(count).text.style!.fontSize, mono.fontSize.caption);
    expect(tester.getRect(loadMore).top - tester.getRect(count).bottom, 8);
    expect(tester.getRect(count).center.dx, closeTo(195, 0.5));
    expect(tester.getRect(count).top - tester.getRect(find.byType(MonoPagination)).top, 12);
    await tester.pumpMono(more(shown: 40), settle: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.spoken().where((text) => text == '40 of 1,200'), hasLength(2), reason: 'The count and one message');
    await tester.pumpAndSettle();
    await tester.pumpMono(
      MonoPagination.loadMore(
        shown: 20,
        total: 86,
        onLoadMore: () {},
        countLabel: (shown, total) => '$shown of $total orders',
      ),
      around: const Around(direction: TextDirection.rtl),
    );
    expect(tester.renderObject<RenderParagraph>(find.text('20 of 86 orders')).textDirection, TextDirection.ltr);
  });

  testWidgets('pagination/load-more pagination/automatic: a press loads one time, and the focus stays', (tester) async {
    var loads = 0;
    Widget list({int shown = 20, bool loading = false}) => ListView(
      children: [
        for (var item = 0; item < shown; item++) SizedBox(height: 40, child: Text('item $item')),
        more(shown: shown, total: 60, loading: loading, onLoadMore: () => loads++),
      ],
    );
    await tester.pumpMono(list(), alignment: null);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(loads, 0, reason: 'A scroll loads nothing');
    await tester.tab();
    expect(ring(tester, find.byType(MonoButton)), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(loads, 1);
    await tester.pumpMono(list(loading: true), alignment: null, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(loadMore);
    expect(loads, 1);
    expect(tester.semanticsOf(loadMore).label, contains('Loading'));
    expect(hasFocus(tester, loadMore), isTrue);
    await tester.pumpMono(list(shown: 40), alignment: null);
    expect(find.text('item 19', skipOffstage: false), findsOneWidget);
  });

  testWidgets('pagination/end-of-list: the button goes away, and the count gets its focus', (tester) async {
    await tester.pumpMono(more(shown: 60, total: 86));
    await tester.tab();
    await tester.pumpMono(more(shown: 86, total: 86));
    expect(find.byType(MonoButton), findsNothing);
    expect(find.text('86 of 86'), findsOneWidget);
    expect(ring(tester, find.byType(FocusSpot)), isTrue);
    // The count is not a Tab stop.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await tester.tab();
    expect(ring(tester, find.byType(FocusSpot)), isFalse);
  });

  testWidgets('pagination/focus: Tab goes to each control, also to a disabled one', (tester) async {
    await tester.pumpMono(pages(page: 1, count: 4), around: _wide);
    for (final part in [previous, page(1), page(2), page(3), page(4), next]) {
      await tester.tab();
      expect(ring(tester, part), isTrue);
    }
    await tester.tap(page(2));
    await tester.pumpAndSettle();
    expect(ring(tester, page(2)), isFalse);
  });

  group('pagination/focus-stays pagination/ends:', () {
    testWidgets('the focus stays on the arrow until the last page and after it', (tester) async {
      var current = 10;
      await tester.pumpMono(
        StatefulBuilder(
          builder: (context, setState) => pages(page: current, onPageChanged: (page) => setState(() => current = page)),
        ),
        around: _wide,
      );
      await tester.tab();
      while (!ring(tester, next)) {
        await tester.tab();
      }
      for (final expected in [11, 12, 12]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(current, expected);
        expect(ring(tester, next), isTrue);
      }
    });

    testWidgets('a page that goes away gives its focus to the current page', (tester) async {
      await tester.pumpMono(pages(), around: _wide);
      await tester.tab(times: 3);
      expect(ring(tester, page(5)), isTrue);
      await tester.pumpMono(pages(page: 11), around: _wide);
      expect(page(5), findsNothing);
      expect(ring(tester, page(11)), isTrue);
    });

    testWidgets('a different layout gives the focus to the part that shows, and it comes into the window', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget app() => CustomScrollView(
        controller: scroll,
        slivers: [
          const SliverToBoxAdapter(child: SizedBox(height: 700)),
          SliverToBoxAdapter(child: auto()),
          const SliverToBoxAdapter(child: SizedBox(height: 900)),
        ],
      );
      await tester.pumpMono(app(), around: _wide, alignment: null);
      await tester.tab(times: 4);
      expect(ring(tester, page(3)), isTrue);
      await tester.pumpMono(app(), around: const Around(size: Size(600, 500)), alignment: null);
      expect(ring(tester, find.byType(FocusSpot)), isTrue);
      expect(tester.getRect(find.byType(FocusSpot)).bottom, lessThan(500));
      await tester.pumpMono(app(), around: _wide, alignment: null);
      expect(ring(tester, page(2)), isTrue, reason: 'The current page');
      // After a touch, the page does not move.
      scroll.jumpTo(0);
      await tester.pump();
      await tester.tap(page(3));
      await tester.pumpAndSettle();
      await tester.pumpMono(app(), around: const Around(size: Size(600, 500)), alignment: null);
      final count = find.byType(FocusSpot, skipOffstage: false);
      expect(hasFocus(tester, count), isTrue);
      expect(scroll.offset, 0);
    });

    testWidgets('with no part, a control of the same content gets the focus, and not a bar', (tester) async {
      Widget button(String name) =>
          Pressable(source: 'button', onPressed: () {}, label: name, builder: (context, state) => Text(name));
      Widget app(Widget? pagination) => Column(
        children: [
          FocusHome(child: Column(children: [button('row'), ?pagination])),
          button('bar'),
        ],
      );
      for (final gone in [null, pages(page: 1, count: 1)]) {
        await tester.pumpMono(app(pages(page: 1, count: 3)), around: _wide);
        while (!hasFocus(tester, find.byType(PaginationPages))) {
          await tester.tab();
        }
        await tester.pumpMono(app(gone), around: _wide);
        expect(hasFocus(tester, control('row')), isTrue, reason: '$gone');
        await tester.pumpMono(const SizedBox());
      }
    });
  });

  fingerAndMouse('pagination/moment pagination/no-direct-feedback: only a change of the page emits select', (
    tester,
    press,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method.startsWith('Haptic') || call.method.startsWith('SystemSound')) calls.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final selected = <int>[];
    final moments = await tester.pumpMono(pages(page: 1, count: 4, onPageChanged: selected.add), around: _wide);
    await press(page(1));
    await press(previous);
    expect(moments, isEmpty);
    expect(selected, isEmpty);
    await press(page(3));
    await press(next);
    expect(selected, [3, 2]);
    expect(moments, [moment(MonoMoment.select, 'pagination'), moment(MonoMoment.select, 'pagination')]);
    moments.clear();
    await tester.pumpMono(more(), moments: moments);
    await press(loadMore);
    expect(moments, [moment(MonoMoment.press, 'button')]);
    expect(calls, isEmpty);
    await tester.pumpAndSettle();
  });

  Widget long(BuildContext context) => MonoPagination.loadMore(
    shown: 12000,
    total: 1200000,
    loadingLabel: 'Die Bestellungen werden geladen',
    countLabel: (shown, total) => '$shown von $total Bestellungen und Lieferungen',
    onLoadMore: () {},
  );
  sizeTests('pagination', {'pages': (context) => pages(page: 1200, count: 2400), 'more': long});
  targetTests('pagination', {'pages': (context) => pages(), 'more': long});
  contrastTests('pagination', {'pages': (context) => pages(), 'more': (context) => more()});

  testWidgets('pagination/count pagination/load-more: a list whose total the app does not know', (tester) async {
    Widget list(int shown, {bool hasMore = true}) =>
        MonoPagination.loadMore(shown: shown, total: null, onLoadMore: hasMore ? () {} : null);
    await tester.pumpMono(list(20));
    expect(find.text('20 shown'), findsOneWidget);
    expect(find.byType(MonoButton), findsOneWidget);
    await tester.pumpMono(list(34, hasMore: false));
    expect(find.text('34 shown'), findsOneWidget);
    expect(find.byType(MonoButton).hitTestable(), findsNothing);
  });
}
