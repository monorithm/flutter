import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/icon_button/icon_button.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';

/// The keys of a text field on macOS.
///
/// The app gets each key first. A text field does not use the plain keys, for example Tab and Escape: the input method gets them
/// next. When it does not use the key, the app gets a command, and no key. `sendKeyEvent` does all of this, but it always sends
/// the command, also while the input method composes a word.
extension MacTextInput on WidgetTester {
  /// Sends [command] to the text field with the focus, and no key: `insertTab:`, `insertBacktab:`, or `cancelOperation:`. An
  /// input method does it at the end of a word, for example in Korean.
  Future<void> sendCommand(String command) async {
    final client =
        testTextInput.log.lastWhere((call) => call.method == 'TextInput.setClient').arguments as List<Object?>;
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.performSelectors', [
          client.first,
          [command],
        ]),
      ),
      (_) {},
    );
    await pump();
  }

  /// Starts a word that the input method composes in the text field with the focus.
  void compose() => testTextInput.updateEditingValue(
    const TextEditingValue(
      text: '\u304a',
      selection: TextSelection.collapsed(offset: 1),
      composing: TextRange(start: 0, end: 1),
    ),
  );

  /// Goes one step with Tab, or with Shift and Tab. With [byCommand], a text field gets only the command of macOS.
  Future<void> step({bool back = false, bool byCommand = false}) async {
    final isInText = focusedContext.findAncestorStateOfType<EditableTextState>() != null;
    if (byCommand && isInText) {
      expect(defaultTargetPlatform, TargetPlatform.macOS);
      await sendCommand(back ? 'insertBacktab:' : 'insertTab:');
    } else {
      if (back) await sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await sendKeyEvent(LogicalKeyboardKey.tab);
      if (back) await sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await pumpAndSettle();
  }

  /// The names of the controls on the way of Tab, until the focus comes to one of them again.
  Future<List<String>> wayOfTab({bool back = false, bool byCommand = false}) async {
    final names = <FocusNode, String>{};
    for (var i = 0; i < 30; i++) {
      await step(back: back, byCommand: byCommand);
      final node = FocusManager.instance.primaryFocus!;
      if (names.containsKey(node)) break;
      names[node] = focusedName;
    }
    return [...names.values];
  }
}

/// The place of the focus in the tree.
BuildContext get focusedContext => FocusManager.instance.primaryFocus!.context!;

/// The label of the control that has the focus, or the name of its focus node.
String get focusedName {
  String? name;
  focusedContext.visitAncestorElements((element) {
    name = switch (element.widget) {
      MonoTextField(:final label) || MonoIconButton(:final label) => label,
      MonoButton(child: Text(:final data?)) => data,
      _ => null,
    };
    return name == null;
  });
  return name ?? FocusManager.instance.primaryFocus!.debugLabel ?? '';
}
