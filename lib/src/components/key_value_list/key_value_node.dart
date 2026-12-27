import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One row for a screen reader: the key together with the texts and the pictures of its value.
///
/// A control in the value, for example a link, stays a part of its own. Thus only this control is the target, and not the row.
class KeyValueNode extends StatelessWidget {
  /// Joins the parts of [child]. Its first part is the key.
  const KeyValueNode({super.key, required this.child});

  /// The key and its value.
  final Widget child;

  // Flutter looks for a new control only between the control and the node of the row. Thus the two are not one render object.
  @override
  Widget build(BuildContext context) => _Row(child: _Parts(child: child));
}

class _Row extends SingleChildRenderObjectWidget {
  const _Row({required super.child});

  @override
  _RenderRow createRenderObject(BuildContext context) => _RenderRow();
}

class _RenderRow extends RenderProxyBox {
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }

  // Flutter puts a plain control next to the row, and it sorts the two by their places. With the place of the key, the row
  // comes first, also when the control is below the key.
  @override
  Rect get semanticBounds {
    final parts = child! as _RenderParts;
    RenderBox? key;
    if (parts.hasPlainControl) parts.child!.visitChildren((part) => key ??= part as RenderBox);
    return key == null
        ? super.semanticBounds
        : MatrixUtils.transformRect(key!.getTransformTo(this), Offset.zero & key!.size);
  }
}

class _Parts extends SingleChildRenderObjectWidget {
  const _Parts({required super.child});

  @override
  _RenderParts createRenderObject(BuildContext context) => _RenderParts();
}

class _RenderParts extends RenderProxyBox {
  /// True for a control with no node of its own, for example a `GestureDetector`. The controls of this package have one.
  bool hasPlainControl = false;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.childConfigurationsDelegate = (parts) {
      final result = ChildSemanticsConfigurationsResultBuilder();
      final controls = parts.where(_isControl).toList();
      hasPlainControl = controls.isNotEmpty;
      for (final part in parts) {
        controls.contains(part) ? result.markAsSiblingMergeGroup([part]) : result.markAsMergeUp(part);
      }
      return result.build();
    };
  }

  static bool _isControl(SemanticsConfiguration part) =>
      part.isButton || part.isLink || SemanticsAction.values.any((action) => part.getActionHandler(action) != null);
}
