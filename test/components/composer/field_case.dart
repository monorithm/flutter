import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../../common/field_tests.dart';

/// The field for the common tests of all fields.
final fieldCase = FieldCase<String>(
  'composer',
  first: 'Sam',
  second: 'Sam R',
  hasValidator: false,
  enter: (tester, field) => tester.enterText(find.descendant(of: field, matching: find.byType(EditableText)), 'Sam R'),
  build: (props) => props.value == null ? _composer(props) : _Kept(props),
);

MonoComposer _composer(
  FieldProps<String> props, {
  TextEditingController? controller,
  ValueChanged<String>? onChanged,
}) => MonoComposer(
  label: props.label,
  controller: controller,
  initialValue: controller == null ? props.initialValue : null,
  onChanged: onChanged ?? props.onChanged,
  name: props.name,
  form: props.form,
  focusNode: props.focusNode,
  autofocus: props.autofocus,
  onFocusChange: props.onFocusChange,
  enabled: props.enabled,
  error: props.error,
  onSend: (_) {},
);

/// An app that keeps the text.
class _Kept extends StatefulWidget {
  const _Kept(this.props);

  final FieldProps<String> props;

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> {
  late final TextEditingController _controller = TextEditingController(text: widget.props.value);

  @override
  void didUpdateWidget(_Kept oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    if (_controller.text != widget.props.value) _controller.text = widget.props.value!;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _composer(
    widget.props,
    controller: _controller,
    onChanged: (text) {
      widget.props.onChanged?.call(text);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _follow();
      });
    },
  );
}
