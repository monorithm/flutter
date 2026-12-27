import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/file_name.dart';

import '../common/common_tests.dart';

const _name = 'payout-statement-october-2026.pdf';

void main() {
  test('the type of a file is its extension', () {
    expect(fileType('report.pdf'), 'PDF');
    expect(fileType('a.b.tar.gz'), 'GZ');
    for (final name in ['README', '.gitignore', 'a file. with a dot', 'name.averylongend']) {
      expect(fileType(name), '', reason: name);
    }
    for (final type in ['PDF', 'JPG', 'JPEG', 'PNG', 'WEBP', 'GIF', 'AVIF', 'HEIC', 'HEIF']) {
      expect(isViewable(type), isTrue, reason: type);
    }
    expect(isViewable('SVG') || isViewable('CSV') || isViewable(''), isFalse);
  });

  test('the cut keeps the last characters and the extension', () {
    final cuts = cutsOf(_name);
    expect(cuts.first, _name);
    expect(cuts[1], 'payout-statement-october\u20262026.pdf');
    expect(
      cuts,
      containsAllInOrder(['pay\u20262026.pdf', 'pay\u2026026.pdf', 'pay\u2026.pdf', 'p\u2026.pdf', '\u2026.pdf']),
    );
    for (var i = 1; i < cuts.length; i++) {
      expect(cuts[i].endsWith('.pdf'), isTrue);
      expect(cuts[i].length, lessThanOrEqualTo(cuts[i - 1].length + 1));
    }
    expect(cutsOf('note.pdf'), ['note.pdf'], reason: 'A short name is never cut');
    expect(cutsOf('reports').skip(1).first, 'report\u2026');
  });

  test('a character with more than one code unit is never cut, and an Arabic letter keeps its form', () {
    const people = '\u{1f468}\u200d\u{1f469}\u200d\u{1f467}';
    for (final cut in cutsOf('${people * 9}.png')) {
      expect(cut.replaceAll(people, ''), anyOf('.png', '\u2026.png'));
    }
    // Beh joins the next letter, and alef does not.
    final beh = cutsOf('${'\u0628' * 12}.pdf')[1];
    expect(beh, contains('\u0628\u200d\u2026\u200d\u0628'));
    final alef = cutsOf('${'\u0627' * 12}.pdf')[1];
    expect(alef, isNot(contains('\u200d')));
  });

  group('the line', () {
    const style = TextStyle(fontSize: 14);
    RenderParagraph text(WidgetTester tester) =>
        tester.renderObject(find.descendant(of: find.byType(FileName), matching: find.byType(RichText)));
    String shown(WidgetTester tester) => text(tester).text.toPlainText();

    testWidgets('it shows the longest name that has the space, and it changes with the width', (tester) async {
      Future<void> show(double width) => tester.pumpMono(
        SizedBox(
          width: width,
          child: const FileName(_name, style: style),
        ),
      );
      await show(400);
      expect(shown(tester), _name);
      var before = _name.length + 1;
      for (final width in [200.0, 150.0, 110.0, 60.0]) {
        await show(width);
        expect(shown(tester), matches(RegExp(r'^.*\u2026.*\.pdf$')));
        expect(shown(tester).length, lessThan(before));
        expect(text(tester).size.width, lessThanOrEqualTo(width));
        expect(text(tester).didExceedMaxLines, isFalse);
        before = shown(tester).length;
      }
      await show(400);
      expect(shown(tester), _name);
      expect(tester.semanticsOf(find.byType(FileName)).label, _name);
    });

    testWidgets('with the text options of the user, the end of the name shows', (tester) async {
      tester.useTextOptions();
      for (final width in [240.0, 180.0, 120.0, 80.0]) {
        await tester.pumpMono(
          SizedBox(
            width: width,
            child: const FileName(_name, style: style),
          ),
        );
        expect(shown(tester), matches(RegExp(r'^.*\u2026.*\.pdf$')));
        expect(text(tester).didExceedMaxLines, isFalse, reason: '$width');
        expect(text(tester).getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(width));
      }
    });

    testWidgets('it is as wide as its text, also in a parent that asks for its width', (tester) async {
      await tester.pumpMono(const IntrinsicWidth(child: FileName(_name, style: style)));
      expect(shown(tester), _name);
      await tester.pumpMono(const FileName('note.pdf', style: style));
      expect(tester.getSize(find.byType(FileName)).width, lessThan(100));
    });

    testWidgets('with a text size of more than 130 %, it wraps', (tester) async {
      for (final (size, wraps) in [(1.3, false), (1.35, true), (2.0, true)]) {
        await tester.pumpMono(
          const SizedBox(width: 120, child: FileName(_name, style: style)),
          around: Around(textSize: size),
        );
        expect(shown(tester).contains('\u2026'), !wraps, reason: '$size');
        expect(text(tester).size.height > 14 * size * 2, wraps, reason: '$size');
      }
    });

    testWidgets('a name has its own direction', (tester) async {
      await tester.pumpMono(
        const FileName(_name, style: style),
        around: const Around(direction: TextDirection.rtl),
      );
      expect(text(tester).textDirection, TextDirection.ltr);
      await tester.pumpMono(const FileName('\u05d3\u05d5\u05d7.pdf', style: style));
      expect(text(tester).textDirection, TextDirection.rtl);
    });

    testWidgets('a copy of a name with a cut gives the full name', (tester) async {
      final region = GlobalKey<SelectableRegionState>();
      await tester.pumpMono(
        SelectableRegion(
          key: region,
          selectionControls: emptyTextSelectionControls,
          child: const SizedBox(width: 120, child: FileName(_name, style: style)),
        ),
      );
      expect(shown(tester), contains('\u2026'));
      String? copy;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copy = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      region.currentState!
        ..selectAll()
        ..copySelection(SelectionChangedCause.toolbar); // ignore: deprecated_member_use
      await tester.pumpAndSettle();
      expect(copy, _name);
    });
  });
}
