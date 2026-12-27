import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/last_input.dart';
import '../../base/name_tip.dart';
import '../../base/spoken.dart';

/// The side of the control that a tooltip prefers. With no space there, it goes to the other side.
enum MonoTooltipSide {
  /// Above the control.
  top,

  /// Below the control.
  bottom,
}

/// Tells one short fact about a control, or its key, with a mouse or a keyboard.
///
/// It shows after 500 ms of hover, or at once when a key moves the focus to the control. There is no tooltip on a phone or on
/// a tablet with no mouse: put necessary text on the screen. A screen reader reads the text as the description of the control
/// on each device.
///
/// A control with only an icon, for example a `MonoIconButton`, shows its name with no tooltip around it. A tooltip around it
/// takes the place of this name.
///
/// ```dart
/// MonoTooltip(
///   label: 'Toggle the sidebar',
///   keys: 'Ctrl B',
///   child: MonoIconButton(label: 'Sidebar', icon: const MonoIcon(MonoIcons.sidebar), onPressed: toggle),
/// )
/// ```
class MonoTooltip extends StatefulWidget {
  /// Adds a tooltip to [child].
  const MonoTooltip({
    super.key,
    required this.label,
    this.keys,
    this.side = MonoTooltipSide.top,
    this.onOpenChanged,
    required this.child,
  });

  /// The text: one short fact. A tooltip holds no control.
  final String label;

  /// The key of the control, for example "Ctrl B".
  final String? keys;

  /// The side of the control.
  final MonoTooltipSide side;

  /// Called when the tip shows, and at the start of its exit.
  final ValueChanged<bool>? onOpenChanged;

  /// One control with its own name, for example a button.
  final Widget child;

  @override
  State<MonoTooltip> createState() => _MonoTooltipState();
}

class _MonoTooltipState extends State<MonoTooltip> with FocusRingState<MonoTooltip> {
  bool _hovered = false;

  void _hover(bool hovered) => setState(() => _hovered = hovered);

  @override
  Widget build(BuildContext context) => NameTip(
    text: widget.label,
    keys: widget.keys,
    above: widget.side == MonoTooltipSide.top,
    hovered: _hovered,
    focused: isFocused,
    byKey: showsRing,
    isTooltip: true,
    onOpenChanged: widget.onOpenChanged,
    child: MouseRegion(
      onEnter: (_) => _hover(true),
      onExit: (_) => _hover(false),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: focusChanged,
        child: _Description(
          label: widget.label,
          keys: widget.keys,
          both: joinSpoken(context, [widget.label, widget.keys])!,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// Gives the text of the tooltip to the semantics of the control.
class _Description extends SingleChildRenderObjectWidget {
  const _Description({required this.label, required this.keys, required this.both, required super.child});

  final String label;
  final String? keys;
  final String both;

  @override
  _RenderDescription createRenderObject(BuildContext context) => _RenderDescription(this);

  @override
  void updateRenderObject(BuildContext context, _RenderDescription renderObject) => renderObject.values = this;
}

/// One node of the semantics for the control and its description, as `MergeSemantics` makes it.
///
/// A screen reader reads each text one time: a label that is already the name of the control, or the cause of its disabled
/// state, does not go into the description. Only the node of the control knows this.
class _RenderDescription extends RenderProxyBox {
  _RenderDescription(this._values);

  _Description _values;
  set values(_Description values) {
    _values = values;
    // The name of the control can also be new.
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true;
  }

  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    // A text and a control with no node of its own are in the values of this node.
    final texts = {
      config.label,
      config.hint,
      config.value,
      for (final child in children)
        if (child.getSemanticsData() case final data) ...[data.label, data.hint, data.value],
    };
    final description = texts.contains(_values.label) ? _values.keys : _values.both;
    final hasControl = children.isNotEmpty || texts.any((text) => text.isNotEmpty);
    super.assembleSemanticsNode(
      node,
      description == null || !hasControl ? config : (config.copy()..tooltip = description),
      children,
    );
  }
}
