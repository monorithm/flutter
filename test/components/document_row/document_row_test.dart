import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/file_name.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/value_track.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/card/card.dart';
import 'package:monorithm_ui/src/components/dialog/dialog.dart';
import 'package:monorithm_ui/src/components/document_row/document_page.dart';
import 'package:monorithm_ui/src/components/document_row/document_row.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/text/text.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/l10n/localizations.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

const _name = 'payout-statement-october-2026.pdf';

void _nothing() {}

/// The text sizes of Android 14 at 200 %: a small text gets the full factor, and a size of 100 or more does not change.
class _AndroidScaler extends TextScaler {
  const _AndroidScaler();

  @override
  double scale(double fontSize) => switch (fontSize) {
    <= 14 => fontSize * 2,
    >= 100 => fontSize,
    _ => 28 + 72 * (fontSize - 14) / 86,
  };

  @override
  // The method is abstract in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => 2;
}

/// The words of a language with long words.
class _German extends MonoLocalizations {
  const _German();

  @override
  String get commonRemove => 'Entfernen';

  @override
  String get documentRowFailed => 'Das Hochladen wurde nicht abgeschlossen.';
}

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
  // True when the name shows its extension.
  bool hasExtension(WidgetTester tester) {
    final shown = name(tester);
    return shown.text.toPlainText().endsWith('.pdf') &&
        shown.size.width + 0.01 >= shown.getMaxIntrinsicWidth(double.infinity);
  }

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

  testWidgets(
    'document-row/role: below a heading with the same text, a phone does not read the name of the list again',
    (tester) async {
      await tester.pumpMono(
        const Column(
          children: [
            MonoHeading('Statements', level: 2),
            MonoDocumentList(label: 'Statements', children: [ready]),
          ],
        ),
      );
      final list = tester.semanticsOf(find.byType(MonoDocumentList));
      expect((list.role, list.label), (SemanticsRole.list, ''));
    },
  );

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

  testWidgets('document-row/role: with each type of key, a row keeps its state when the app sorts the list', (
    tester,
  ) async {
    for (final (first, second) in [
      (GlobalKey(), GlobalKey()),
      (const GlobalObjectKey('a'), const GlobalObjectKey('b')),
      (const ValueKey('a'), const ValueKey('b')),
    ]) {
      final a = MonoDocumentRow.failed(key: first, name: 'a.pdf', onRemove: _nothing);
      final b = MonoDocumentRow.failed(key: second, name: 'b.pdf', onRemove: _nothing);
      await tester.pumpMono(MonoDocumentList(label: 'Files', children: [a, b]));
      expect(tester.takeException(), isNull, reason: '$first');
      final state = tester.state(find.byKey(second));
      focusIn(tester, byLabel('Remove b.pdf'));
      await tester.pump();
      await tester.pumpMono(MonoDocumentList(label: 'Files', children: [b, a]));
      expect(tester.takeException(), isNull, reason: '$first');
      expect(tester.getRect(find.byKey(second)).bottom, lessThan(tester.getRect(find.byKey(first)).top));
      expect(tester.state(find.byKey(second)), same(state));
      expect(focused(), 'Remove b.pdf');
    }
  });

  testWidgets('document-row/role document-row/uploading: a child can be a builder, thus one upload builds one row', (
    tester,
  ) async {
    final uploaded = ValueNotifier(1000);
    addTearDown(uploaded.dispose);
    var others = 0;
    await tester.pumpMono(
      MonoDocumentList(
        label: 'Files',
        children: [
          ValueListenableBuilder(
            valueListenable: uploaded,
            builder: (context, value, _) => value < 10000
                ? MonoDocumentRow.uploading(name: 'a.pdf', size: 10000, uploaded: value, onCancel: _nothing)
                : const MonoDocumentRow(name: 'a.pdf', size: 10000, onView: _nothing),
          ),
          Builder(
            builder: (context) {
              others++;
              return const MonoDocumentRow(name: 'b.pdf', size: 10);
            },
          ),
        ],
      ),
    );
    expect(tester.spoken().where((text) => text.endsWith('.pdf') && !text.contains(' ')), ['a.pdf', 'b.pdf']);
    await tester.tab();
    expect(focused(), 'Cancel the upload of a.pdf');
    uploaded.value = 5000;
    await tester.pump();
    expect(find.textContaining('50%'), findsOne);
    expect(focused(), 'Cancel the upload of a.pdf');
    uploaded.value = 10000;
    await tester.pumpAndSettle();
    expect(focused(), 'View a.pdf');
    expect(others, 1);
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
    await tester.pumpMono(uploading, around: const Around(direction: TextDirection.rtl));
    final amount = text(tester, '96 of 240');
    expect((amount.textDirection, amount.textAlign), (TextDirection.ltr, TextAlign.right));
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
      ('IMG_0042.HEIC', null, true),
      ('photo.heif', null, true),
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

  testWidgets('document-row/uploading: the percentage is exact', (tester) async {
    // With decimals, 0.29 * 100 is less than 29.
    for (final percent in [1, 29, 57, 58, 98]) {
      await tester.pumpMono(MonoDocumentRow.uploading(name: _name, size: 100000, uploaded: percent * 1000));
      expect(find.textContaining('$percent% '), findsOne, reason: '$percent');
    }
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
    await show(const MonoDocumentRow.examining(name: 'README'));
    await show(const MonoDocumentRow(name: 'README', onDownload: _nothing));
    expect(told, [
      'Uploading $_name',
      '$_name. Examining the file',
      '$_name. Use PDF, JPG, or PNG.',
      '$_name. The upload did not complete.',
      '$_name. Ready. PDF \u00b7 240 KB \u00b7 3 pages',
      'README. Examining the file',
      'README. Ready',
    ]);
    expect(find.textContaining('Ready'), findsNothing, reason: 'The actions show it');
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
      expect(focused(), 'After');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a dialog confirms the removal: the focus goes to the next row after a key, and stays near after a press',
      (tester) async {
        for (final byKey in [true, false]) {
          var files = ['a.pdf', 'b.pdf', 'c.pdf'];
          await tester.pumpMono(
            StatefulBuilder(
              builder: (context, setState) => page([
                for (final name in files)
                  MonoDocumentRow.failed(
                    key: ValueKey(name),
                    name: name,
                    onRetry: _nothing,
                    onRemove: () async {
                      final isConfirmed = await showMonoDialog(
                        context: context,
                        title: 'Delete this file?',
                        description: 'The file goes to the trash.',
                        confirmLabel: 'Delete file',
                        cancelLabel: 'Keep file',
                      );
                      if (isConfirmed) setState(() => files = [...files]..remove(name));
                    },
                  ),
              ]),
            ),
          );
          Future<void> press(Finder control) async {
            if (byKey) {
              focusIn(tester, control);
              await tester.pump();
              await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            } else {
              await tester.tap(control);
            }
            await tester.pumpAndSettle();
          }

          await press(byLabel('Remove b.pdf'));
          await tester.pump(const Duration(seconds: 1));
          await press(find.text('Delete file'));
          expect(files, ['a.pdf', 'c.pdf']);
          expect(focused(), byKey ? 'Try again: c.pdf' : null);
          final place = FocusManager.instance.primaryFocus!.context!;
          expect(place.findAncestorWidgetOfExactType<FocusHome>(), isNotNull);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );

    testWidgets('a file that came at the top goes away: the focus goes to the next row on the screen', (tester) async {
      await tester.pumpMono(page([file('b.pdf'), file('c.pdf')]));
      await tester.pumpMono(page([file('a.pdf'), file('b.pdf'), file('c.pdf')]));
      focusIn(tester, byLabel('Remove a.pdf'));
      await tester.pump();
      expect(focused(), 'Remove a.pdf');
      await tester.pumpMono(page([file('b.pdf'), file('c.pdf')]));
      expect(focused(), 'Try again: b.pdf');
    });

    testWidgets('the first action is the first one on the screen, also when it came later', (tester) async {
      const key = ValueKey('a.pdf');
      const both = MonoDocumentRow(key: key, name: 'a.pdf', onView: _nothing, onDownload: _nothing);
      await tester.pumpMono(
        page([const MonoDocumentRow(key: key, name: 'a.pdf', onDownload: _nothing), file('b.pdf')]),
      );
      await tester.pumpMono(page([both, file('b.pdf')]));
      focusIn(tester, byLabel('Remove b.pdf'));
      await tester.pump();
      await tester.pumpMono(page([both]));
      expect(focused(), 'View a.pdf');
    });

    testWidgets('a different file takes the place of the row with the focus', (tester) async {
      await tester.pumpMono(page([file('a.pdf'), file('b.pdf'), file('c.pdf')]));
      await tester.tab(times: 4);
      expect(focused(), 'Remove b.pdf');
      await tester.pumpMono(page([file('a.pdf'), file('c.pdf'), file('d.pdf')]));
      expect(focused(), 'Try again: c.pdf');
    });

    testWidgets('the list goes away with its last row: the focus stays near it', (tester) async {
      Widget screen({required bool hasFile}) => FocusHome(
        child: Column(
          children: [
            MonoButton(semanticLabel: 'Before', onPressed: () {}, child: const Text('Before')),
            if (hasFile) MonoDocumentList(label: 'Files', children: [file('a.pdf')]) else const Text('No files'),
            MonoButton(semanticLabel: 'After', onPressed: () {}, child: const Text('After')),
          ],
        ),
      );
      for (final byKey in [true, false]) {
        await tester.pumpMono(screen(hasFile: true));
        focusIn(tester, byLabel('Remove a.pdf'));
        await tester.pump();
        byKey ? await tester.sendKeyEvent(LogicalKeyboardKey.enter) : await tester.tap(byLabel('Remove a.pdf'));
        await tester.pumpMono(screen(hasFile: false));
        expect(focused(), byKey ? 'After' : null);
        if (!byKey) expect(FocusManager.instance.primaryFocus!.debugLabel, 'focus home');
      }
    });

    testWidgets('a row with no list goes away: the focus stays near it', (tester) async {
      Widget screen({required bool hasFile}) => FocusHome(
        child: Column(
          children: [
            if (hasFile) file('a.pdf'),
            MonoButton(semanticLabel: 'After', onPressed: () {}, child: const Text('After')),
          ],
        ),
      );
      await tester.pumpMono(screen(hasFile: true));
      await tester.tab(times: 2);
      expect(focused(), 'Remove a.pdf');
      await tester.pumpMono(screen(hasFile: false));
      expect(focused(), 'After');
    });

    testWidgets('an action goes away with no new state: the focus goes to the first action, or to the row', (
      tester,
    ) async {
      const key = ValueKey('a.pdf');
      Future<void> show({VoidCallback? onView, VoidCallback? onDownload}) => tester.pumpMono(
        page([MonoDocumentRow(key: key, name: 'a.pdf', size: 10, onView: onView, onDownload: onDownload)]),
      );
      await show(onView: _nothing, onDownload: _nothing);
      await tester.tab(times: 2);
      expect(focused(), 'Download a.pdf');
      await show(onView: _nothing);
      expect(focused(), 'View a.pdf');
      await show();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'document row');
    });

    testWidgets('a new text size does not take the focus from an action', (tester) async {
      await tester.pumpMono(in300(ready));
      await tester.tab(times: 2);
      for (final textSize in [2.0, 1.3, 1.4]) {
        await tester.pumpMono(in300(ready), around: Around(textSize: textSize));
        expect(focused(), 'Download $_name', reason: '$textSize');
      }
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

  testWidgets('document-row/size: up to 130 %, the actions stay next to the text for each name and each state', (
    tester,
  ) async {
    for (final name in ['quarterly-report.numbers', 'price-list-WM-2026.docx', _name]) {
      final states = [
        MonoDocumentRow.uploading(name: name, size: 240000, uploaded: 96000, onCancel: _nothing),
        MonoDocumentRow.examining(name: name),
        MonoDocumentRow(name: name, type: 'PDF', size: 240000, onView: _nothing, onDownload: _nothing),
        // A message that needs one more line makes the row higher, thus this one is short.
        MonoDocumentRow.failed(name: name, error: 'Stopped.', onRetry: _nothing, onRemove: _nothing),
      ];
      for (final (width, textSize) in [(320.0, 1.0), (300.0, 1.0), (280.0, 1.0), (320.0, 1.3), (300.0, 1.3)]) {
        final heights = <double>{};
        for (final state in states) {
          await tester.pumpMono(
            in300(state, width: width),
            around: Around(size: Windows.narrow, textSize: textSize),
            settle: false,
          );
          heights.add(tester.getSize(row()).height);
        }
        expect(heights, hasLength(1), reason: '$name, $width px, $textSize');
      }
    }
    // A name with little space is cut before its last characters too, and its extension stays.
    const short = MonoDocumentRow.failed(name: _name, error: 'Not sent.', onRetry: _nothing, onRemove: _nothing);
    await tester.pumpMono(in300(short, width: 280), around: const Around(textSize: 1.3));
    expect(name(tester).text.toPlainText(), matches(RegExp(r'^p?a?y?\u2026\.pdf$')));
    expect(tester.getRect(byLabel('Remove $_name')).top, lessThan(tester.getRect(find.byType(FileName)).bottom));
  });

  group('document-row/size: up to 130 %, a message with too little room goes below the name and the actions:', () {
    Widget sized(MonoDocumentRow child, double width, {MonoLocalizations words = const _German()}) => MonoWords(
      words: words,
      child: in300(child, width: width),
    );
    RenderParagraph message(WidgetTester tester, MonoDocumentRow row) =>
        text(tester, row == refused ? 'Use PDF' : RegExp('complete|abgeschlossen'));
    bool hasEachWord(RenderParagraph text) =>
        text.size.width + 0.01 >= text.getMinIntrinsicWidth(double.infinity) && !text.didExceedMaxLines;

    testWidgets('the name and the actions are on one line, and the row does not jump', (tester) async {
      for (final direction in TextDirection.values) {
        for (final (words, width, textSize) in [
          (const MonoLocalizations(), 288.0, 1.3),
          (const _German(), 288.0, 1.0),
          (const _German(), 328.0, 1.15),
          (const _German(), 361.0, 1.3),
          (const _German(), 288.0, 1.3),
        ]) {
          final around = Around(size: Size(width + 32, 700), textSize: textSize, direction: direction);
          await tester.pumpMono(sized(uploading, width, words: words), around: around);
          final during = tester.getSize(row()).height;
          await tester.pumpMono(sized(failed, width, words: words), around: around);
          final reason = '${words.commonRemove}, $width px, $textSize, $direction';
          final (all, named) = (tester.getRect(row()), tester.getRect(find.byType(FileName)));
          final (retry, remove) = (
            tester.getRect(byLabel('Try again: $_name')),
            tester.getRect(byLabel('Remove $_name')),
          );
          final paragraph = message(tester, failed);
          final below = paragraph.localToGlobal(Offset.zero) & paragraph.size;
          for (final at in [retry, remove, tester.getRect(find.byType(DocumentPage))]) {
            expect(at.center.dy, closeTo(named.center.dy, 0.51), reason: reason);
          }
          expect(below.top, remove.bottom + 2, reason: reason);
          expect(all.height, closeTo(12 + 44 + 2 + below.height + 12, 0.01), reason: reason);
          expect(all.height, lessThan(during * 1.6), reason: reason);
          // The message has the full width below the name, and no word breaks.
          expect(paragraph.constraints.maxWidth, closeTo(width - 28 - 36 - 12, 0.01));
          expect(hasEachWord(paragraph), isTrue, reason: reason);
          if (direction == TextDirection.ltr) {
            expect(below.left, closeTo(named.left, 0.01));
            expect(all.right - remove.right, 14);
            expect(named.right, lessThanOrEqualTo(retry.left + 0.01), reason: reason);
          } else {
            expect(below.right, closeTo(named.right, 0.01));
            expect(remove.left - all.left, 14);
            expect(named.left, greaterThanOrEqualTo(retry.right - 0.01), reason: reason);
          }
          expect(hasExtension(tester), isTrue, reason: reason);
        }
      }
    });

    testWidgets('a narrower row becomes higher by one line or less at a time', (tester) async {
      for (final density in MonoDensity.values) {
        for (final textSize in [1.0, 1.15, 1.3]) {
          for (final child in [failed, refused]) {
            double? last;
            for (var width = 440.0; width >= 272; width -= 8) {
              await tester.pumpMono(
                sized(child, width),
                around: Around(size: const Size(480, 700), textSize: textSize, density: density),
                settle: false,
              );
              final height = tester.getSize(row()).height;
              final paragraph = message(tester, child);
              final line = paragraph.getMaxIntrinsicHeight(double.infinity);
              expect(hasEachWord(paragraph), isTrue);
              expect(
                height - (last ?? height),
                lessThanOrEqualTo(line + 0.01),
                reason: '$width px, $textSize, $density',
              );
              last = height;
            }
          }
        }
      }
    });

    testWidgets('a message with enough room stays next to the actions', (tester) async {
      await tester.pumpMono(sized(failed, 600), around: const Around(size: Windows.tablet));
      final paragraph = message(tester, failed);
      final shown = paragraph.localToGlobal(Offset.zero) & paragraph.size;
      expect(tester.getSize(row()).height, 68);
      expect(tester.getRect(byLabel('Remove $_name')).center.dy, tester.getRect(row()).center.dy);
      expect(shown.top, tester.getRect(find.byType(FileName)).bottom + 2);
    });

    testWidgets('a screen reader gets the message before the actions, and each action works', (tester) async {
      final used = <String>[];
      await tester.pumpMono(
        sized(
          MonoDocumentRow.failed(name: _name, onRetry: () => used.add('retry'), onRemove: () => used.add('remove')),
          288,
          words: const MonoLocalizations(),
        ),
        around: const Around(textSize: 1.3),
      );
      expect(tester.spoken(), [_name, 'The upload did not complete.', 'Try again: $_name', 'Remove $_name']);
      await tester.tap(byLabel('Try again: $_name'));
      await tester.tap(byLabel('Remove $_name'));
      expect(used, ['retry', 'remove']);
    });

    testWidgets('a parent that asks for the height gets the same one', (tester) async {
      for (final (width, textSize) in [(600.0, 1.0), (288.0, 1.3), (240.0, 1.3), (361.0, 2.0)]) {
        for (final child in [ready, failed, refused]) {
          await tester.pumpMono(
            sized(child, width),
            around: Around(size: Windows.tablet, textSize: textSize),
          );
          final box = tester.renderObject<RenderBox>(row());
          expect(box.getMaxIntrinsicHeight(width), box.size.height, reason: '$width px, $textSize');
          expect(box.getDryLayout(BoxConstraints(maxWidth: width)), box.size);
          expect(box.getDryBaseline(BoxConstraints(maxWidth: width), TextBaseline.alphabetic), isNotNull);
        }
      }
    });
  });

  testWidgets('document-row/size: in a very narrow row, no word of a message breaks, and each action is there', (
    tester,
  ) async {
    for (final (width, textSize) in [(240.0, 1.3), (200.0, 1.0), (160.0, 1.0)]) {
      for (final child in [failed, refused, ready, uploading]) {
        await tester.pumpMono(
          in300(child, width: width),
          around: Around(size: Windows.narrow, textSize: textSize),
        );
        expect(tester.takeException(), isNull, reason: '$width');
        final box = tester.getRect(row());
        for (final type in [MonoIconButton, MonoButton]) {
          for (final button in find.byType(type).evaluate()) {
            final at = tester.getRect(find.byWidget(button.widget));
            expect(at.left >= box.left && at.right <= box.right, isTrue, reason: '$width, $type');
          }
        }
        if (child != uploading) expect(hasExtension(tester), isTrue, reason: '$width');
        if (child == failed || child == refused) {
          final message = text(tester, child == failed ? 'complete' : 'Use PDF');
          expect(message.size.width, greaterThanOrEqualTo(message.getMinIntrinsicWidth(double.infinity)));
        }
      }
    }
  });

  testWidgets('document-row/size: with the text sizes of Android, the actions go below at the same place', (
    tester,
  ) async {
    final child = in300(
      const MonoDocumentRow(name: 'a b c d e f.pdf', size: 240000, details: '3 pages', onDownload: _nothing),
      width: 330,
    );
    bool isBelow() => tester.getRect(find.byType(MonoIconButton)).top >= tester.getRect(find.byType(FileName)).bottom;
    await tester.pumpMono(child, around: const Around(textSize: 2));
    expect(isBelow(), isTrue);
    await tester.pumpMono(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const _AndroidScaler()),
          child: child,
        ),
      ),
    );
    expect(isBelow(), isTrue);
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

  testWidgets('document-row/page: four wide letters become smaller, and no letter is cut', (tester) async {
    const family = '\u{1f468}\u200d\u{1f469}\u200d\u{1f467}';
    for (final type in ['WWWW', '\u753b\u50cf\u66f8\u985e', '\u0412\u0438\u0434\u0435', family * 4]) {
      for (final textSize in [1.0, 2.0]) {
        await tester.pumpMono(
          MonoDocumentRow(name: 'photo.jpg', type: type),
          around: Around(textSize: textSize),
        );
        final letters = richText(find.byType(DocumentPage));
        final paragraph = tester.renderObject<RenderParagraph>(letters);
        expect(paragraph.size.width, greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity)));
        final (shown, page) = (tester.getRect(letters), tester.getRect(find.byType(DocumentPage)));
        expect(shown.left, greaterThanOrEqualTo(page.left - 0.01), reason: '$type, $textSize');
        expect(shown.right, lessThanOrEqualTo(page.right + 0.01), reason: '$type, $textSize');
        expect(shown.center.dx, closeTo(page.center.dx, 0.01));
        expect(page.bottom - shown.bottom, closeTo(6, 0.01));
      }
    }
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

  group('in a list with `flush`,', () {
    Widget card(List<Widget> rows, {bool flush = true}) => MonoCard(
      children: [
        const MonoCardHeader(title: 'Statements', headingLevel: 2),
        MonoCardBody(
          child: MonoDocumentList(label: 'Statements', flush: flush, children: rows),
        ),
      ],
    );

    testWidgets('the page of each file is in line with the title of a card, and the actions end at the other edge', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        for (final (flush, inset) in [(true, 0.0), (false, 14.0)]) {
          for (final MapEntry(key: state, value: row) in all.entries) {
            // A spinner never stops.
            await tester.pumpMono(
              card([ready, row], flush: flush),
              around: Around(direction: direction),
              settle: false,
            );
            final isLtr = direction == TextDirection.ltr;
            final reason = '$state, ${direction.name}, flush $flush';
            final list = tester.getRect(find.byType(MonoDocumentList));
            final title = tester.getRect(find.text('Statements'));
            final page = tester.getRect(find.byType(DocumentPage).last);
            expect(isLtr ? title.left : title.right, isLtr ? list.left : list.right);
            expect(isLtr ? page.left - list.left : list.right - page.right, inset, reason: reason);
            final action = byLabel('Download $_name');
            final end = tester.getRect(action.first);
            expect(isLtr ? list.right - end.right : end.left - list.left, inset, reason: reason);
          }
        }
      }
    });

    testWidgets('a control of the app next to a row stays in the list, and the row keeps its space at this side', (
      tester,
    ) async {
      final presses = <String>[];
      Widget control(String name) =>
          MonoIconButton(label: name, icon: const MonoIcon(MonoIcons.more), onPressed: () => presses.add(name));
      for (final direction in TextDirection.values) {
        for (final (isBefore, isAfter) in [(false, true), (true, false), (true, true), (false, false)]) {
          await tester.pumpMono(
            card([
              Row(
                children: [
                  if (isBefore) control('Before'),
                  const Expanded(child: ready),
                  if (isAfter) control('After'),
                ],
              ),
            ]),
            around: Around(direction: direction),
          );
          final isLtr = direction == TextDirection.ltr;
          final reason = '${direction.name}, before $isBefore, after $isAfter';
          final list = tester.getRect(find.byType(MonoDocumentList));
          // The space from the start side of the list to the start and to the end of a part.
          (double, double) place(Finder part) {
            final box = tester.getRect(part);
            return isLtr
                ? (box.left - list.left, box.right - list.left)
                : (list.right - box.right, list.right - box.left);
          }

          final page = place(find.byType(DocumentPage));
          final download = place(byLabel('Download $_name'));
          expect(page.$1, isBefore ? place(byLabel('Before')).$2 + 14 : 0, reason: reason);
          expect(download.$2, isAfter ? place(byLabel('After')).$1 - 14 : list.width, reason: reason);
          if (isBefore) expect(place(byLabel('Before')).$1, 0, reason: reason);
          if (isAfter) expect(place(byLabel('After')).$2, list.width, reason: reason);
          for (final name in [if (isBefore) 'Before', if (isAfter) 'After']) {
            final box = tester.getRect(byLabel(name));
            for (final x in [box.left + 1, box.right - 1]) {
              await tester.tapAt(Offset(x, box.center.dy));
              expect(presses.removeLast(), name, reason: reason);
            }
          }
        }
      }
    });

    testWidgets('the focus ring is around the content of the row, and the line has the width of the list', (
      tester,
    ) async {
      await tester.pumpMono(card([uploading, ready]));
      final list = tester.getRect(find.byType(MonoDocumentList));
      for (final part in [
        find.descendant(of: row(), matching: find.byType(FocusRing)).first,
        find.ancestor(of: row(1), matching: find.byType(DecoratedBox)).first,
      ]) {
        final box = tester.getRect(part);
        expect((box.left, box.right), (list.left, list.right));
      }
    });

    testWidgets('a row keeps the focus when the list changes', (tester) async {
      await tester.pumpMono(card([ready]));
      focusIn(tester, byLabel('Download $_name'));
      await tester.pumpMono(card([ready], flush: false));
      expect(focused(), 'Download $_name');
    });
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
  removalTests(
    'document-row',
    build: (items, onRemove) => MonoDocumentList(
      label: 'Files',
      children: [
        for (final item in items)
          MonoDocumentRow.failed(key: ValueKey(item), name: item, onRemove: () => onRemove(item)),
      ],
    ),
    remove: (item) => byLabel('Remove $item'),
  );
  sizeTests('document-row', samples);
  targetTests('document-row', samples);
  contrastTests('document-row', samples);
}
