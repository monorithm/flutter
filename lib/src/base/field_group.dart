import 'package:flutter/widgets.dart';

import 'field_value.dart';

/// Tells the [FieldGroup] that the focus came into one of its parts, or that it went out.
typedef FieldPartFocus = void Function(Object part, bool focused);

/// A field that has more than one control, for example an address.
///
/// - The app gets one message when the focus comes into the group, and one message when it goes out. A move between two parts gives no
///   message.
/// - The form of the page does not know the parts. The group is a field of the form, or it gives its parts to the form.
class FieldGroup extends StatefulWidget {
  /// Makes the group around the parts of [builder].
  const FieldGroup({super.key, this.onFocusChange, this.form, required this.builder});

  /// Called when the focus comes into the group and when it goes out.
  final ValueChanged<bool>? onFocusChange;

  /// The form of the parts, for a group that examines each part by itself. Null: the parts have no form.
  final FormRegistry? form;

  /// Builds the parts. Each part tells its focus with the function that it gets: a part can have its focus on a sheet, thus at a
  /// different place of the tree.
  final Widget Function(BuildContext context, FieldPartFocus tell) builder;

  @override
  State<FieldGroup> createState() => _FieldGroupState();
}

class _FieldGroupState extends State<FieldGroup> {
  final FocusNode _node = FocusNode(debugLabel: 'field group', canRequestFocus: false, skipTraversal: true);
  final Set<Object> _parts = {};
  bool _focused = false;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  void _tell(Object part, bool focused) {
    focused ? _parts.add(part) : _parts.remove(part);
    // In a move to a different part, the old part tells its end before the new part tells its start. The focus is already there.
    final now = _parts.isNotEmpty || _node.hasFocus;
    if (now == _focused || !mounted) return;
    _focused = now;
    widget.onFocusChange?.call(now);
  }

  @override
  Widget build(BuildContext context) {
    final form = widget.form;
    final parts = Builder(builder: (context) => widget.builder(context, _tell));
    return Focus(
      focusNode: _node,
      includeSemantics: false,
      child: form == null ? FormScope.none(child: parts) : FormScope(registry: form, child: parts),
    );
  }
}

/// A part of a [FieldGroup] that is not a field itself, for example a search.
class FieldPart extends StatefulWidget {
  /// Follows the focus of [child].
  const FieldPart({super.key, required this.onFocusChange, required this.child});

  /// Called when the focus comes into the part and when it goes out.
  final ValueChanged<bool> onFocusChange;

  /// The part.
  final Widget child;

  @override
  State<FieldPart> createState() => _FieldPartState();
}

class _FieldPartState extends State<FieldPart> {
  final FocusNode _node = FocusNode(debugLabel: 'field part', canRequestFocus: false, skipTraversal: true);
  bool _focused = false;

  @override
  void dispose() {
    FieldFocus.forget(_follow);
    _node.dispose();
    super.dispose();
  }

  void _follow() {
    if (!mounted || _node.hasFocus == _focused) return;
    _focused = _node.hasFocus;
    if (_focused) FieldFocus.comes(_follow);
    widget.onFocusChange(_focused);
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, includeSemantics: false, onFocusChange: (_) => _follow(), child: widget.child);
}
