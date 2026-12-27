import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/common_tests.dart';

/// The German words of the platform.
class _German extends DefaultWidgetsLocalizations {
  const _German();

  @override
  String get copyButtonLabel => 'Kopieren';
}

class _GermanDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  const _GermanDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) => SynchronousFuture(const _German());

  @override
  bool shouldReload(_GermanDelegate old) => false;
}

void main() {
  const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  final input = find.byType(EditableText);
  final handles = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter.runtimeType.toString() == '_HandlePainter',
  );

  /// The calls of the platform. The clipboard has a text.
  List<String> platform(WidgetTester tester) {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      if (call.method == 'Clipboard.getData') return {'text': 'four'};
      return call.method == 'Clipboard.hasStrings' ? {'value': true} : null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    return calls;
  }

  /// Selects the word at the start of the text.
  Future<void> select(WidgetTester tester) async {
    await tester.longPressAt(tester.getTopLeft(input) + const Offset(12, 10));
    await tester.pumpAndSettle();
  }

  testWidgets('text-field/edit-menu: cut, copy, paste, and select all', (tester) async {
    platform(tester);
    final changes = <String>[];
    await tester.pumpMono(MonoTextField(label: 'Name', initialValue: 'one two', onChanged: changes.add));
    await select(tester);
    for (final name in ['Cut', 'Copy', 'Paste']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(changes, ['four two']);
    // With no selection, the menu has the action that selects the full text.
    await tester.pumpMono(const SizedBox());
    await tester.pumpMono(const MonoTextField(label: 'Name', initialValue: 'one two'));
    await tester.showKeyboard(input);
    final state = tester.state<EditableTextState>(input);
    state.userUpdateTextEditingValue(
      state.textEditingValue.copyWith(selection: const TextSelection.collapsed(offset: 3)),
      SelectionChangedCause.tap,
    );
    await tester.pump();
    state.showToolbar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(state.textEditingValue.selection, const TextSelection(baseOffset: 0, extentOffset: 7));
  }, variant: phones);

  testWidgets('text-field/edit-menu: only the actions that the text permits, in the language of the user', (
    tester,
  ) async {
    platform(tester);
    await tester.pumpMono(
      const MonoTextField(label: 'Name', initialValue: 'one two', readOnly: true),
      builder: (context, page) =>
          Localizations.override(context: context, delegates: const [_GermanDelegate()], child: page),
    );
    await select(tester);
    expect([find.text('Kopieren'), find.text('Cut'), find.text('Paste')], [findsOneWidget, findsNothing, findsNothing]);
  }, variant: phones);

  testWidgets('text-field/handle-haptic: the field emits no moment and starts no second haptic', (tester) async {
    final calls = platform(tester);
    final moments = await tester.pumpMono(const MonoTextField(label: 'Name', initialValue: 'one two three four'));
    await select(tester);
    calls.clear();
    final gesture = await tester.startGesture(tester.getCenter(handles.last));
    await tester.pump(const Duration(milliseconds: 50));
    var moves = 0;
    for (; moves < 6; moves++) {
      await gesture.moveBy(const Offset(12, 0));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.state<EditableTextState>(input).textEditingValue.selection.end, greaterThan(3));
    expect(moments, isEmpty);
    // Flutter itself has one haptic for each move of a handle.
    expect(calls.where((call) => call.startsWith('Haptic')).length, lessThanOrEqualTo(moves));
  }, variant: phones);
}
