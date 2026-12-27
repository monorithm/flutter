import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/file_name.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/value_track.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/document_row/document_page.dart';
import 'package:monorithm_ui/src/components/document_row/document_row.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const _name = 'payout-statement-october-2026.pdf';

void _nothing() {}

void main() {
  Finder row([int index = 0]) => find.byType(MonoDocumentRow).at(index);
  Finder byLabel(String label) => find.byWidgetPredicate(
    (widget) =>
        widget is MonoIconButton && widget.label == label || widget is MonoButton && widget.semanticLabel == label,
  );
  Finder richText(Finder of) => find.descendant(of: of, matching: find.byType(RichText), matchRoot: true);
  RenderParagraph text(WidgetTester tester, Pattern value) =>
      tester.renderObject(richText(find.textContaining(value, findRichText: true)).first);
  RenderParagraph name(WidgetTester tester) => tester.renderObject(richText(find.byType(FileName)).first);
  // The name of the control with the focus, or null.
  String? focused() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<MonoIconButton>()?.label ??
        context?.findAncestorWidgetOfExactType<MonoButton>()?.semanticLabel;
  }

  Widget in300(Widget child, {double width = 300}) => SizedBox(width: width, child: child);

  const ready = MonoDocumentRow(name: _name, size: 240000, details: '3 pages', onView: _nothing, onDownload: _nothing);
  const uploading = MonoDocumentRow.uploading(name: _name, size: 240000, uploaded: 96000, onCancel: _nothing);
  const examining = MonoDocumentRow.examining(name: _name);
  const refused = MonoDocumentRow.refused(name: _name, error: 'Use PDF, JPG, or PNG.', onRemove: _nothing);
  const failed = MonoDocumentRow.failed(name: _name, onRetry: _nothing, onRemove: _nothing);
  const all = {'ready': ready, 'uploading': uploading, 'examining': examining, 'refused': refused, 'failed': failed};

  testWidgets('document-row/role: a list with a name, and each row is a group with the file name', (tester) async {
    await tester.pumpMono(
      const MonoDocumentList(
        label: 'Statements',
        children: [
          ready,
          MonoDocumentRow(key: ValueKey(2), name: 'orders.csv', size: 18000),
        ],
      ),
    );
    final list = tester.semanticsOf(find.byType(MonoDocumentList));
    expect(list.role, SemanticsRole.list);
    expect(list.label, 'Statements');
    final items = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.listItem,
    );
    expect(items, findsNWidgets(2));
    expect(tester.semanticsOf(row()).label, _name);
    expect(tester.spoken(), [
      'Statements',
      _name,
      'PDF \u00b7 240 KB \u00b7 3 pages',
      'View $_name',
      'Download $_name',
      'orders.csv',
      'CSV \u00b7 18 KB',
    ]);
  });

  testWidgets('document-row/details document-row/density: the type, the size, and one more fact', (tester) async {
    for (final (density, body, caption, action) in [
      (MonoDensity.pointer, 14.0, 12.0, 32.0),
      (MonoDensity.touch, 16.0, 13.0, 44.0),
    ]) {
      await tester.pumpMono(
        ready,
        around: Around(size: Windows.tablet, density: density),
      );
      final mono = tester.monoAt(row());
      final facts = text(tester, '240 KB');
      expect(facts.text.toPlainText().replaceAll(RegExp('[\u2068\u2069]'), ''), 'PDF \u00b7 240 KB \u00b7 3 pages');
      expect((facts.text.style!.fontSize, facts.text.style!.color), (caption, mono.color.fgMuted));
      final style = name(tester).text.style!;
      expect((style.fontSize, style.color, style.fontWeight), (body, mono.color.fgStrong, mono.fontWeight.strong));
      expect(tester.getSize(byLabel('View $_name')), Size.square(action));
      expect(
        tester.getRect(byLabel('Download $_name')).left - tester.getRect(byLabel('View $_name')).right,
        12,
        reason: 'The gap of the row',
      );
      final at = tester.getRect(row());
      final page = tester.getRect(find.byType(DocumentPage));
      expect(page.topLeft - at.topLeft, const Offset(14, 12));
      expect(page.size, const Size(36, 44));
      expect(tester.getRect(find.byType(FileName)).left - page.right, 12);
      expect(at.right - tester.getRect(byLabel('Download $_name')).right, 14);
    }
  });

  testWidgets('document-row/name-cut: a long name is cut in the middle, and a larger text wraps', (tester) async {
    await tester.pumpMono(in300(ready));
    expect(name(tester).text.toPlainText(), matches(RegExp(r'^pay.*\u20262026\.pdf$')));
    expect(tester.semanticsOf(row()).label, _name);
    await tester.pumpMono(in300(ready), around: const Around(textSize: 1.4));
    expect(name(tester).text.toPlainText(), _name);
    expect(name(tester).size.height, greaterThan(40));
  });

  testWidgets('document-row/direction: the page is at the start side, and each text keeps its direction', (
    tester,
  ) async {
    await tester.pumpMono(ready, around: const Around(direction: TextDirection.rtl));
    final page = tester.getRect(find.byType(DocumentPage));
    final file = tester.getRect(find.byType(FileName));
    final (view, download) = (tester.getRect(byLabel('View $_name')), tester.getRect(byLabel('Download $_name')));
    expect(page.left, greaterThan(file.right));
    expect(view.right, lessThan(file.left));
    expect(download.right, lessThan(view.left));
    expect(name(tester).textDirection, TextDirection.ltr);
    expect(text(tester, '240').text.toPlainText(), matches('\u2068240.KB\u2069'), reason: 'Each fact is separate');
    await tester.pumpMono(refused, around: const Around(direction: TextDirection.rtl));
    expect(text(tester, 'Use PDF').textDirection, TextDirection.ltr);
    // The fold of the page has no mirror.
    final fold = find.descendant(of: find.byType(DocumentPage), matching: find.byType(DecoratedBox));
    expect(tester.getRect(fold).topRight, tester.getRect(find.byType(DocumentPage)).topRight);
  });

  testWidgets('document-row/view document-row/action-name: only a PDF file and an image open in the viewer', (
    tester,
  ) async {
    final calls = <String>[];
    for (final (file, type, canView) in [
      ('report.pdf', null, true),
      ('photo.JPG', null, true),
      ('orders.csv', null, false),
      ('drawing.svg', null, false),
      ('photo.png', 'Bild', true),
      ('scan', 'PDF', true),
    ]) {
      await tester.pumpMono(
        MonoDocumentRow(
          name: file,
          type: type,
          onView: () => calls.add('view $file'),
          onDownload: () => calls.add('download $file'),
        ),
      );
      expect(byLabel('View $file'), canView ? findsOne : findsNothing);
      if (canView) await tester.tap(byLabel('View $file'));
      await tester.tap(byLabel('Download $file'));
      await tester.pumpAndSettle();
      expect(calls, [if (canView) 'view $file', 'download $file']);
      calls.clear();
    }
  });

  testWidgets('document-row/uploading: the bar, the percentage, the amount, and the action to cancel', (tester) async {
    var cancels = 0;
    await tester.pumpMono(
      MonoDocumentRow.uploading(name: _name, size: 240000, uploaded: 96000, onCancel: () => cancels++),
    );
    expect(find.text('40% \u00b7 96 of 240 KB'), findsOne);
    final bar = find.byType(ValueTrack);
    expect(tester.widget<ValueTrack>(bar).value, 0.4);
    expect(tester.getSize(bar).height, 4);
    final progress = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.role == SemanticsRole.progressBar,
    );
    final node = tester.semanticsOf(progress);
    expect(node.label, 'Uploading $_name, 40% \u00b7 96 of 240 KB');
    expect(node.value, '40%');
    await tester.tap(byLabel('Cancel the upload of $_name'));
    expect(cancels, 1);
    // With more space, the bar has its full width. With less, it becomes shorter first.
    await tester.pumpMono(uploading, around: const Around(size: Windows.tablet));
    expect(tester.getSize(bar).width, 160);
    await tester.pumpMono(in300(uploading));
    expect(tester.getSize(bar).width, inExclusiveRange(10, 100));
    expect(text(tester, 'of 240').didExceedMaxLines, isFalse);
    await tester.pumpMono(in300(uploading, width: 220));
    expect(tester.takeException(), isNull);
  });

  testWidgets('document-row/not-done: the bar never tells 100 % before the next state', (tester) async {
    for (final (uploaded, percent) in [(239999, '99%'), (240000, '99%'), (300000, '99%'), (0, '0%'), (-5, '0%')]) {
      await tester.pumpMono(MonoDocumentRow.uploading(name: _name, size: 240000, uploaded: uploaded));
      expect(find.textContaining(percent), findsOne, reason: '$uploaded');
      expect(tester.widget<ValueTrack>(find.byType(ValueTrack)).value, lessThan(1));
    }
    await tester.pumpMono(const MonoDocumentRow.uploading(name: _name, size: 0, uploaded: 0));
    expect(find.textContaining('0%'), findsOne);
  });

  testWidgets('document-row/examining: a spinner and a text, and no action', (tester) async {
    await tester.pumpMono(examining, settle: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Spinner), findsOne);
    expect(tester.getSize(find.byType(Spinner)), const Size.square(12));
    expect(find.text('Examining the file'), findsOne);
    expect(find.byType(MonoIconButton), findsNothing);
    expect(find.byType(MonoButton), findsNothing);
  });

  testWidgets('document-row/refused document-row/failed: the problem in words, and the actions', (tester) async {
    final calls = <String>[];
    await tester.pumpMono(
      MonoDocumentRow.refused(name: _name, error: 'Use PDF, JPG, or PNG.', onRemove: () => calls.add('remove')),
    );
    final color = tester.monoAt(row()).color;
    expect(text(tester, 'Use PDF').text.style!.color, color.dangerText);
    expect(find.byType(MonoIconButton), findsNothing);
    await tester.tap(byLabel('Remove $_name'));
    await tester.pumpMono(
      MonoDocumentRow.failed(name: _name, onRetry: () => calls.add('retry'), onRemove: () => calls.add('remove')),
    );
    expect(find.text('The upload did not complete.'), findsOne);
    expect(text(tester, 'PDF').text.style!.color, color.dangerText, reason: 'The type on the page');
    await tester.tap(byLabel('Try again: $_name'));
    await tester.tap(byLabel('Remove $_name'));
    expect(calls, ['remove', 'retry', 'remove']);
    await tester.pumpMono(const MonoDocumentRow.failed(name: _name, error: 'You stopped the upload.'));
    expect(find.text('You stopped the upload.'), findsOne);
  });

  testWidgets('document-row/announce: a screen reader tells each new state with the file name', (tester) async {
    Iterable<String> live() => find
        .byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false))
        .evaluate()
        .map((element) => (element.widget as Semantics).properties.label ?? '')
        .where((label) => label.isNotEmpty);
    final told = <String>[];
    Future<void> show(MonoDocumentRow row) async {
      await tester.pumpMono(row, settle: false);
      await tester.pump();
      told.addAll(live());
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
    }

    await show(failed);
    expect(told, isEmpty, reason: 'Nothing changed');
    await show(uploading);
    await show(const MonoDocumentRow.uploading(name: _name, size: 240000, uploaded: 200000));
    await show(examining);
    await show(refused);
    await show(failed);
    await show(ready);
    expect(told, [
      'Uploading $_name',
      '$_name. Examining the file',
      '$_name. Use PDF, JPG, or PNG.',
      '$_name. The upload did not complete.',
      '$_name. PDF \u00b7 240 KB \u00b7 3 pages',
    ]);
  });

  group('document-row/focus:', () {
    Widget page(List<MonoDocumentRow> rows) => FocusHome(
      child: Column(
        children: [
          MonoDocumentList(label: 'Files', children: rows),
          MonoButton(semanticLabel: 'After', onPressed: () {}, child: const Text('After')),
        ],
      ),
    );
    MonoDocumentRow file(String name, {MonoDocumentRow? state}) =>
        state ?? MonoDocumentRow.failed(key: ValueKey(name), name: name, onRetry: _nothing, onRemove: _nothing);

    testWidgets('with a new state, the focus goes to the first action of the row, or to the row', (tester) async {
      const key = ValueKey('a.pdf');
      await tester.pumpMono(page([file('a.pdf')]));
      await tester.tab(times: 2);
      expect(focused(), 'Remove a.pdf');
      await tester.pumpMono(
        page(const [MonoDocumentRow.uploading(key: key, name: 'a.pdf', size: 10, uploaded: 1, onCancel: _nothing)]),
      );
      expect(focused(), 'Cancel the upload of a.pdf');
      await tester.pumpMono(page(const [MonoDocumentRow.examining(key: key, name: 'a.pdf')]), settle: false);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'document row');
      await tester.pumpMono(
        page(const [MonoDocumentRow(key: key, name: 'a.pdf', onView: _nothing, onDownload: _nothing)]),
      );
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'document row', reason: 'Nothing went away');
      await tester.tab();
      expect(focused(), 'View a.pdf');
    });

    testWidgets('an action that stays keeps the focus, and a focus at a different place stays', (tester) async {
      await tester.pumpMono(page([file('a.pdf')]));
      await tester.tab(times: 2);
      await tester.pumpMono(
        page(const [MonoDocumentRow.refused(key: ValueKey('a.pdf'), name: 'a.pdf', error: 'No', onRemove: _nothing)]),
      );
      expect(focused(), 'Remove a.pdf');
      await tester.tab();
      expect(focused(), 'After');
      await tester.pumpMono(page([file('a.pdf')]));
      expect(focused(), 'After');
    });

    testWidgets('when a row goes away, the focus goes to the next row, or to the previous row', (tester) async {
      await tester.pumpMono(page([file('a.pdf'), file('b.pdf'), file('c.pdf')]));
      await tester.tab(times: 4);
      expect(focused(), 'Remove b.pdf');
      await tester.pumpMono(page([file('a.pdf'), file('c.pdf')]));
      expect(focused(), 'Try again: c.pdf');
      await tester.pumpMono(page([file('a.pdf')]));
      expect(focused(), 'Try again: a.pdf');
      await tester.pumpMono(page(const []));
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row with no action gets the focus itself', (tester) async {
      const last = MonoDocumentRow.examining(key: ValueKey('b.pdf'), name: 'b.pdf');
      await tester.pumpMono(page([file('a.pdf'), last]), settle: false);
      await tester.tab();
      await tester.pumpMono(page(const [last]), settle: false);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'document row');
    });
  });

  testWidgets('document-row/size: the state does not change the height, and only a message adds a line', (
    tester,
  ) async {
    for (final density in MonoDensity.values) {
      for (final width in [300.0, 360.0]) {
        for (final MapEntry(key: state, value: child) in all.entries) {
          await tester.pumpMono(
            in300(child, width: width),
            around: Around(density: density),
            settle: false,
          );
          await tester.pump(const Duration(seconds: 1));
          final height = tester.getSize(row()).height;
          if (state == 'failed' || state == 'refused') {
            expect(height, inInclusiveRange(68, 100), reason: '$state, $width');
          } else {
            expect(height, 24 + 44, reason: '$state, $width');
          }
        }
      }
    }
    const long = 'The address https://example.com/files/with/a/very/long/path/and/no/space is not correct.';
    await tester.pumpMono(in300(const MonoDocumentRow.refused(name: _name, error: long, onRemove: _nothing)));
    expect(text(tester, 'example').didExceedMaxLines, isFalse);
    expect(tester.getSize(row()).height, greaterThan(90));
  });

  testWidgets('document-row/size: with a text of 200 %, no text is cut and the actions go below', (tester) async {
    for (final child in all.values) {
      await tester.pumpMono(child, around: const Around(textSize: 2), settle: false);
      await tester.pump(const Duration(seconds: 1));
      for (final element in richText(row()).evaluate()) {
        final paragraph = element.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(paragraph.text.toPlainText(), isNot(contains('\u2026')));
      }
    }
    await tester.pumpMono(failed, around: const Around(textSize: 2));
    final button = tester.getRect(byLabel('Remove $_name'));
    expect(button.top, greaterThanOrEqualTo(tester.getRect(find.text('The upload did not complete.')).bottom));
    expect(tester.getRect(row()).right - button.right, 14);
  });

  testWidgets('document-row/page: four letters or less, and its text stops at 13 px', (tester) async {
    for (final (size, textSize) in [(1.0, 9.0), (1.3, 11.7), (2.0, 13.0)]) {
      await tester.pumpMono(
        const MonoDocumentRow(name: 'a.spreadsh'),
        around: Around(textSize: size),
      );
      final paragraph = tester.renderObject<RenderParagraph>(richText(find.byType(DocumentPage)));
      expect(paragraph.text.toPlainText(), 'SPRE');
      expect(paragraph.text.style!.fontSize, closeTo(textSize, 0.01));
      expect(paragraph.text.style!.color, tester.monoAt(row()).color.fg2);
      expect(paragraph.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(36));
      final page = tester.getRect(find.byType(DocumentPage));
      expect(page.size, const Size(36, 44));
      expect(page.bottom - tester.getRect(richText(find.byType(DocumentPage))).bottom, 6);
    }
    await tester.pumpMono(const MonoDocumentRow(name: 'README', size: 10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a line of 1 px divides two rows', (tester) async {
    await tester.pumpMono(
      const MonoDocumentList(
        label: 'Files',
        children: [
          MonoDocumentRow(key: ValueKey(1), name: 'a.pdf'),
          MonoDocumentRow(key: ValueKey(2), name: 'b.pdf'),
        ],
      ),
    );
    expect(tester.getRect(row(1)).top - tester.getRect(row()).bottom, 1);
  });

  testWidgets('document-row/no-direct-feedback: only the buttons emit a moment', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(uploading);
    await tester.pumpMono(failed, moments: moments);
    expect(moments, isEmpty);
    calls.clear();
    await tester.tap(byLabel('Remove $_name'));
    await tester.pumpAndSettle();
    expect(moments, [moment(MonoMoment.press, 'button')]);
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  // n/a document-row/forced-colors: Flutter has no forced colors.

  final samples = <String, WidgetBuilder>{for (final entry in all.entries) entry.key: (_) => entry.value};
  sizeTests('document-row', samples);
  targetTests('document-row', samples);
  contrastTests('document-row', samples);
}
