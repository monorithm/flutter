import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/form/form_summary.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

/// A window of a computer in which a short form does not scroll.
const computer = Around(size: Size(1024, 1200), density: MonoDensity.pointer);

const noValue = 'Enter a value.';

/// The check of a required text field.
String? need(String value) => value.isEmpty ? noValue : null;

Finder entry(String label) =>
    find.descendant(of: find.widgetWithText(MonoTextField, label), matching: find.byType(EditableText));

Finder save() => find.widgetWithText(MonoButton, 'Save');

Finder summary() => find.byType(FormSummary);

/// The row of an error in the summary.
Finder rowOf(String label) =>
    find.descendant(of: summary(), matching: find.textContaining('$label ', findRichText: true));

String textOf(WidgetTester tester, String label) => tester.widget<EditableText>(entry(label)).controller.text;

/// True when the control with the focus is in [finder].
bool hasFocus(Finder finder) => find
    .descendant(of: finder, matching: find.byElementPredicate((it) => it == primaryFocus?.context))
    .evaluate()
    .isNotEmpty;

bool onSummary() => primaryFocus?.debugLabel == 'form summary';

/// The texts of the summary: the title and each error.
List<String> rows(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(find.descendant(of: summary(), matching: find.byType(RichText))))
    if (text.text.toPlainText() case final words when words.length > 1) words,
];

/// Shows a form in the full window.
Future<List<MonoMomentEvent>> show(
  WidgetTester tester,
  Widget child, {
  Around around = computer,
  List<MonoMomentEvent>? moments,
  bool settle = true,
}) => tester.pumpMono(child, around: around, alignment: null, moments: moments, settle: settle);

/// The frames from the press on an action to the call of `onSubmit`.
Future<void> send(WidgetTester tester) async {
  await tester.click(save());
  for (var i = 0; i < 3; i++) {
    await tester.pump();
  }
}
