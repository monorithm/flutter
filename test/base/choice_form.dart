import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';

import '../common/common_tests.dart';

/// A form for the tests of the choices, with only the data and the reset. The real form has its own tests.
class ChoiceForm extends FormRegistry {
  final List<FormEntry> _fields = [];
  final Map<String, String> _errors = {};

  /// The number of times that Enter sent the form.
  int sends = 0;

  /// The data that the form sends: the fields that are enabled, have a name, and have a value.
  Map<String, Object> get data => {
    for (final field in _fields)
      if (field.isEnabled && field.name != null && field.formValue != null) field.name!: field.formValue!,
  };

  /// Brings each field back to its first value.
  void reset() {
    for (final field in [..._fields]) {
      field.reset();
    }
  }

  /// The server refuses the field [name].
  void refuse(String name, String error) {
    _errors[name] = error;
    notifyListeners();
  }

  @override
  void add(FormEntry field) => _fields.add(field);

  @override
  void remove(FormEntry field) => _fields.remove(field);

  @override
  void changed(FormEntry field) {
    if (_errors.remove(field.name) != null) notifyListeners();
  }

  @override
  String? serverErrorOf(String name) => _errors[name];

  @override
  bool get isSending => false;

  @override
  void submitFrom(FormEntry field) => sends++;

  @override
  void submit({String? action, bool validate = true}) {}
}

/// Tests that [body] starts no haptic and no sound of the platform.
Future<void> expectNoPlatformFeedback(WidgetTester tester, Future<void> Function() body) async {
  final calls = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    calls.add(call.method);
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  await body();
  await tester.pumpAndSettle();
  expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
}

/// Tests that an error of the app waits for the end of a press, thus the pressed control below the choice does not move
/// away from the pointer.
void errorWaitsTest(String id, Widget Function(String? error) build) {
  testWidgets('$id/error: an error that comes or goes away during a press waits for the end of the press', (
    tester,
  ) async {
    const next = SizedBox(key: Key('next'), width: 100, height: 44);
    final place = find.byKey(const Key('next'));
    final error = ValueNotifier<String?>(null);
    addTearDown(error.dispose);
    final moments = await tester.pumpMono(
      ValueListenableBuilder(
        valueListenable: error,
        builder: (context, error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            build(error),
            const ColoredBox(color: Color(0xff000000), child: next),
          ],
        ),
      ),
    );
    final errors = moments.where((event) => event.moment == MonoMoment.error);
    for (final text in ['This is not correct', null]) {
      final before = tester.getTopLeft(place);
      final shows = find.text('This is not correct').evaluate().length;
      final finger = await tester.startGesture(tester.getCenter(place));
      error.value = text;
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getTopLeft(place), before);
      expect(find.text('This is not correct').evaluate(), hasLength(shows));
      expect(errors, hasLength(shows));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('This is not correct').evaluate(), hasLength(1 - shows));
      expect(errors, hasLength(1));
    }
  });
}

/// True when the character [first] is at the left of the character [second] of the text [text].
bool isBefore(WidgetTester tester, String text, String first, String second, {int at = 0}) {
  final paragraph = tester.renderObjectList<RenderParagraph>(find.text(text, findRichText: true)).elementAt(at);
  double left(String part) {
    final index = text.indexOf(part);
    return paragraph
        .getBoxesForSelection(TextSelection(baseOffset: index, extentOffset: index + 1))
        .first
        .toRect()
        .left;
  }

  return left(first) < left(second);
}
