import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'visible_part.dart';

/// The trigger of a surface in the page. It is not in the reading order while the page cuts all of it, for example in a closed part
/// with a height of 0, and its surface is open. Flutter also removes such a trigger, but the [TriggerNode] cannot see that.
class TriggerPart extends SingleChildRenderObjectWidget {
  /// Makes [child] a trigger.
  const TriggerPart({super.key, super.child});

  @override
  RenderTriggerPart createRenderObject(BuildContext context) => RenderTriggerPart();
}

/// See [TriggerPart].
class RenderTriggerPart extends RenderProxyBox {
  bool _isWatched = false;

  /// Reads the place of the trigger again in this frame. After the end, the trigger is always in the reading order.
  void _watch({bool ends = false}) {
    _isWatched = !ends;
    if (attached) markNeedsSemanticsUpdate();
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_isWatched || !isCut(this)) super.visitChildrenForSemantics(visitor);
  }
}

/// Takes the place of a hidden trigger in the reading order, thus a screen reader finds the open surface.
///
/// An [OverlayPortal] puts its surface below its trigger in the reading order. When the page hides or cuts the trigger, or when a
/// lazy list keeps its row out of view, the trigger is not in the reading order. Flutter then also removes the surface from it,
/// although the surface shows. This part is in the overlay, after the page. It takes the surface only while the trigger is not
/// in the reading order.
class TriggerNode extends LeafRenderObjectWidget {
  /// Watches the [trigger] of the [portal]. The two do not change while this part is there.
  const TriggerNode({super.key, required this.portal, required this.trigger});

  /// The state of the [OverlayPortal]. It identifies the parent of the surface in the reading order.
  final State<OverlayPortal> portal;

  /// The part of the page with the trigger.
  final RenderTriggerPart trigger;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTriggerNode(portal, trigger);
}

class _RenderTriggerNode extends RenderBox {
  _RenderTriggerNode(this.portal, this.trigger);

  final State<OverlayPortal> portal;
  final RenderTriggerPart trigger;
  int? _nextFrame;

  /// The nodes of this part while it has the surface, from the outer one to the parent of the surface.
  final List<SemanticsNode> _parents = [];

  /// The page can hide the trigger, or show it again, in each frame.
  void _watch() {
    trigger._watch();
    _nextFrame = SchedulerBinding.instance.scheduleFrameCallback((_) {
      markNeedsSemanticsUpdate();
      _watch();
    }, scheduleNewFrame: false);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch();
  }

  @override
  void detach() {
    SchedulerBinding.instance.cancelFrameCallbackWithId(_nextFrame!);
    trigger._watch(ends: true);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }

  /// This comes after the layout, thus the answer is that of this frame. Two parents of one surface are an error in Flutter.
  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    if (!_isHidden) {
      _parents.clear();
    } else if (_parents.isEmpty) {
      _parents.add(SemanticsNode());
      // A row of a list can have the surface in its own node, and it keeps this node. A debug build of Flutter examines the
      // nodes from the root to the leaves, and the row must come before the new parent. Thus the new parent is below the
      // deepest node there.
      assert(() {
        final root = owner!.semanticsOwner!.rootSemanticsNode;
        final last = root == null ? 0 : _lastDepth(root);
        while (node.depth + _parents.length <= last) {
          _parents.add(SemanticsNode());
        }
        return true;
      }());
    }
    SemanticsNode? child;
    for (final parent in _parents.reversed) {
      parent
        ..rect = semanticBounds
        ..updateWith(
          config: SemanticsConfiguration()..traversalParentIdentifier = child == null ? portal : null,
          childrenInInversePaintOrder: [?child],
        );
      child = parent;
    }
    super.assembleSemanticsNode(node, config, [?child]);
  }

  static int _lastDepth(SemanticsNode node) {
    var last = node.depth;
    node.visitChildren((child) {
      last = math.max(last, _lastDepth(child));
      return true;
    });
    return last;
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _parents.clear();
  }

  /// True when a part of the page around the trigger does not give it to a screen reader.
  bool get _isHidden {
    if (isCut(trigger)) return true;
    RenderObject part = trigger;
    for (var around = part.parent; around != null; part = around, around = part.parent) {
      var isThere = false;
      around.visitChildrenForSemantics((child) => isThere = isThere || child == part);
      if (!isThere) return true;
    }
    return false;
  }
}
