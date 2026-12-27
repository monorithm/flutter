import 'package:flutter/widgets.dart';

/// Gives each step of the key Tab in [child] to [onStep], for example to leave a popover after its last control.
///
/// It is an action and not a handler of the key. On macOS, a text field gives its keys to the input method first, and the step
/// then comes from the text input with no key.
class TabSteps extends StatefulWidget {
  /// Gets the steps in [child]. With no [onStep], the focus goes to the next control as usual.
  const TabSteps({super.key, required this.onStep, required this.child});

  /// Called for Tab, and for Shift and Tab with `isForward` false. The function `goOn` moves the focus as usual, and it gives
  /// false when there is no next control. The result is false when the focus did not move.
  final bool Function({required bool isForward, required bool Function() goOn})? onStep;

  /// The part of the page.
  final Widget child;

  @override
  State<TabSteps> createState() => _TabStepsState();
}

class _TabStepsState extends State<TabSteps> {
  late final Map<Type, Action<Intent>> _steps = {
    NextFocusIntent: _Step<NextFocusIntent>(this, isForward: true),
    PreviousFocusIntent: _Step<PreviousFocusIntent>(this, isForward: false),
  };

  @override
  Widget build(BuildContext context) =>
      Actions(actions: widget.onStep == null ? const {} : _steps, child: widget.child);
}

class _Step<T extends Intent> extends Action<T> {
  _Step(this._part, {required this.isForward});

  final _TabStepsState _part;
  final bool isForward;

  // The action around this part is the one of Flutter, or of a part of the page around it.
  bool _goOn(T intent) => Actions.maybeInvoke(_part.context, intent) != false;

  @override
  bool invoke(T intent) => switch (_part.widget.onStep) {
    final onStep? => onStep(isForward: isForward, goOn: () => _goOn(intent)),
    null => _goOn(intent),
  };

  // As for the action of Flutter: a key that moves nothing goes to the handlers after the controls.
  @override
  KeyEventResult toKeyEventResult(T intent, bool invokeResult) =>
      invokeResult ? KeyEventResult.handled : KeyEventResult.skipRemainingHandlers;
}
