import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_engine.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_frame.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

/// The snap points on a phone of 390 x 844 px with no safe area.
const double half = 422, full = 828;

/// A computer: the sheet is a side sheet.
const Around pointer = Around(density: MonoDensity.pointer, size: Windows.desktop);

/// The key of the full screen in a picture.
const Key screenKey = ValueKey('screen');

/// Puts [screenKey] around the pages, for `pumpMono`.
Widget screen(BuildContext context, Widget? child) => RepaintBoundary(key: screenKey, child: child);

/// The sheets.
final Finder sheet = find.byType(SheetFrame);

/// The handle.
final Finder handle = find.bySemanticsLabel('Resize the sheet');

/// The close button.
final Finder close = find.byType(MonoIconButton);

/// A footer with one button.
final Widget save = MonoButton(block: true, onPressed: () {}, child: const Text('Save'));

/// True when the control around [finder] has the focus of its scope.
bool focusIsAt(Finder finder) =>
    FocusScope.of(finder.evaluate().first).focusedChild == Focus.of(finder.evaluate().first);

/// The names of the moments of the sheet, with their variants.
List<String> namesOf(List<MonoMomentEvent> moments) => [
  for (final event in moments)
    if (event.source == 'bottom-sheet') [event.moment.name, ?event.variant].join(' '),
];

/// A button. [act] gets a context that has only this button.
Widget button(String name, [FutureOr<void> Function(BuildContext context)? act, Key? key]) => Builder(
  key: key,
  builder: (context) => MonoButton(onPressed: () => act?.call(context), child: Text(name)),
);

/// The text of the button that has the focus, or "field", or the name of a different node.
String focus() {
  final node = FocusManager.instance.primaryFocus;
  final place = node?.context;
  if (place == null || !place.mounted || node is FocusScopeNode) return 'lost: $node';
  String? name;
  place.visitAncestorElements((element) {
    if (element.widget case MonoButton(child: Text(:final data?))) name = data;
    if (element.widget is EditableText) name = 'field';
    return name == null;
  });
  return name ?? node!.debugLabel ?? '$node';
}

/// The functions of a test of a sheet.
extension SheetTester on WidgetTester {
  /// Presses the button [name] with a finger, or gives it the focus and presses Enter.
  Future<void> pressButton(String name, {required bool byKey}) async {
    final finder = find.widgetWithText(MonoButton, name);
    if (!byKey) return tap(finder);
    focusIn(this, finder);
    await pump();
    await sendKeyEvent(LogicalKeyboardKey.enter);
  }

  /// Shows [opener], opens its sheet, and waits for the end of the entrance. The result is the list of the later moments.
  Future<List<MonoMomentEvent>> openSheet(Widget opener, {Around around = const Around()}) async {
    final moments = await pumpMono(opener, around: around);
    await tap(find.text('Open'));
    await pumpAndSettle();
    moments.clear();
    return moments;
  }

  /// The engine of the last sheet.
  SheetEngine get engine => widget<SheetFrame>(find.byType(SheetFrame).last).engine;

  /// The height of the sheet in view.
  double get sheetX => engine.x;

  /// The opacity of the sheet.
  double get sheetOpacity => engine.opacity;

  /// The part of the scrim that shows.
  double get scrim => engine.scrim;

  /// Moves a finger from [start] by [steps], up or down, and lets it go. With [pause], the release has no velocity.
  Future<TestGesture> dragBy(
    Offset start,
    List<double> steps, {
    bool ends = true,
    bool pause = true,
    Duration step = const Duration(milliseconds: 10),
  }) async {
    final finger = await startGesture(start);
    var time = Duration.zero;
    for (final distance in steps) {
      time += step;
      await finger.moveBy(Offset(0, distance), timeStamp: time);
      await pump(step);
    }
    if (pause) await pump(const Duration(milliseconds: 60));
    if (ends) await finger.up(timeStamp: time + const Duration(milliseconds: 1));
    return finger;
  }
}

/// The height of the handle and the header with one line, for touch.
const double headerHeight = 72;

/// The space above the content and below it.
const double spaceAbove = 8, spaceBelow = 16;

/// Rows of 50 px with the names Row 1, Row 2, and so on.
class Rows extends StatelessWidget {
  /// Makes [count] rows.
  const Rows({super.key, this.count = 40, this.onPressed});

  /// The number of rows.
  final int count;

  /// Called for a press on a row.
  final ValueChanged<int>? onPressed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 1; i <= count; i++)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed == null ? null : () => onPressed!(i),
          child: SizedBox(height: 50, child: Text('Row $i')),
        ),
    ],
  );
}

/// A button that opens a sheet.
class SheetOpener extends StatelessWidget {
  /// Opens a sheet with [child].
  const SheetOpener({
    super.key,
    this.title = 'Comments',
    this.count,
    this.child = const Rows(),
    this.header,
    this.footer,
    this.scrolls = true,
    this.initialSnap = MonoSheetSnap.half,
    this.onSnapChanged,
    this.initialFocusNode,
    this.onResult,
    this.label = 'Open',
    this.focusNode,
  });

  /// The parameters of the sheet.
  final String title;

  /// The number of items.
  final int? count;

  /// The content.
  final Widget child;

  /// The part below the title.
  final Widget? header;

  /// The footer.
  final Widget? footer;

  /// See `showMonoSheet`.
  final bool scrolls;

  /// See `showMonoSheet`.
  final MonoSheetSnap initialSnap;

  /// See `showMonoSheet`.
  final ValueChanged<MonoSheetSnap>? onSnapChanged;

  /// See `showMonoSheet`.
  final FocusNode? initialFocusNode;

  /// Gets the result.
  final ValueChanged<String?>? onResult;

  /// The label of the button.
  final String label;

  /// The focus of the button.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => MonoButton(
    focusNode: focusNode,
    onPressed: () async {
      final result = await showMonoSheet<String>(
        context: context,
        title: title,
        count: count,
        scrolls: scrolls,
        initialSnap: initialSnap,
        onSnapChanged: onSnapChanged,
        initialFocusNode: initialFocusNode,
        builder: (context) => child,
        headerBuilder: header == null ? null : (context) => header!,
        footerBuilder: footer == null ? null : (context) => footer!,
      );
      onResult?.call(result);
    },
    child: Text(label),
  );
}

/// A text field with no frame.
class SampleField extends StatefulWidget {
  /// Makes a field.
  const SampleField({super.key, this.focusNode, this.maxLines = 1});

  /// The focus.
  final FocusNode? focusNode;

  /// The number of lines.
  final int maxLines;

  @override
  State<SampleField> createState() => _SampleFieldState();
}

class _SampleFieldState extends State<SampleField> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _node = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextEntry(controller: _text, focusNode: widget.focusNode ?? _node, maxLines: widget.maxLines);
}
