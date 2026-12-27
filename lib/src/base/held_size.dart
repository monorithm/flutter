import 'package:flutter/widgets.dart';

/// A box as large as the largest of its contents. Thus a control keeps its width when its label changes, for example to a
/// loading label or to a stronger weight.
class HeldSize extends StatelessWidget {
  /// Shows [child] in a box that has space for each widget of [others].
  const HeldSize({super.key, required this.others, this.alignment = Alignment.center, required this.child});

  /// The other contents, which give only their size (see [HiddenContent]).
  final List<Widget> others;

  /// The place of [child] in the box.
  final AlignmentGeometry alignment;

  /// The content that shows.
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: alignment,
    children: [
      for (final other in others) HiddenContent(child: other),
      child,
    ],
  );
}

/// A content that keeps its space and does not show. Its animations stop, and a pointer, the focus, a selection, and a screen
/// reader do not find it.
///
/// The finders of a test skip it too, as they skip the child of an `Offstage`. Thus an app finds a control by its text, and
/// `find.text` gives only the text on the screen.
class HiddenContent extends StatelessWidget {
  /// Hides [child].
  const HiddenContent({super.key, required this.child});

  /// The content.
  final Widget child;

  @override
  StatelessElement createElement() => _HiddenElement(this);

  @override
  Widget build(BuildContext context) => Visibility.maintain(
    visible: false,
    child: TickerMode(
      enabled: false,
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: IgnorePointer(child: SelectionContainer.disabled(child: child)),
        ),
      ),
    ),
  );
}

class _HiddenElement extends StatelessElement {
  _HiddenElement(HiddenContent super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}
}
