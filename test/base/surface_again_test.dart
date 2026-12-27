import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/pressable.dart';

import '../common/common_tests.dart';

class _Popover extends StatefulWidget {
  const _Popover({required this.first});

  /// The control that gets the focus at the open.
  final FocusNode? first;

  @override
  State<_Popover> createState() => _PopoverState();
}

class _PopoverState extends State<_Popover> {
  final MonoOverlayController _controller = MonoOverlayController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _button(String label, VoidCallback onPressed, [FocusNode? node]) => Pressable(
    source: 'button',
    onPressed: onPressed,
    focusNode: node,
    builder: (context, state) => SizedBox(width: 120, height: 48, child: Text(label)),
  );

  @override
  Widget build(BuildContext context) => AnchoredSurface(
    controller: _controller,
    source: 'popover',
    initialFocusNode: widget.first,
    surface: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [_button('First', () {}), _button('Second', () {}, widget.first)],
    ),
    child: _button('Trigger', _controller.toggle),
  );
}

void main() {
  for (final gives in [true, false]) {
    testWidgets('a surface that opens again gets the focus${gives ? ' on the control of the app' : ''}', (
      tester,
    ) async {
      final first = FocusNode();
      addTearDown(first.dispose);
      await tester.pumpMono(_Popover(first: gives ? first : null));
      bool has(String label) => Focus.of(tester.element(find.text(label))).hasPrimaryFocus;
      await tester.tab();
      for (var opens = 0; opens < 3; opens++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(has(gives ? 'Second' : 'First'), isTrue, reason: 'open $opens');
        await tester.tab(back: gives);
        expect(has(gives ? 'First' : 'Second'), isTrue, reason: 'Tab in open $opens');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(has('Trigger'), isTrue, reason: 'close $opens');
      }
    });
  }
}
