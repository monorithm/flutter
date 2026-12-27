import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Takes the place of a hidden trigger in the reading order, thus a screen reader finds the open surface.
///
/// An [OverlayPortal] puts its surface below its trigger in the reading order. When the page hides the trigger, or when a lazy
/// list keeps its row out of view, the trigger is not in the reading order. Flutter then also removes the surface from it,
/// although the surface shows. This part is in the overlay, after the page. It takes the surface only while the page hides the
/// trigger.
class TriggerNode extends LeafRenderObjectWidget {
  /// Watches the [trigger] of the [portal]. The two do not change while this part is there.
  const TriggerNode({super.key, required this.portal, required this.trigger});

  /// The state of the [OverlayPortal]. It identifies the parent of the surface in the reading order.
  final State<OverlayPortal> portal;

  /// The part of the page with the trigger.
  final RenderObject trigger;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTriggerNode(portal, trigger);
}

class _RenderTriggerNode extends RenderBox {
  _RenderTriggerNode(this.portal, this.trigger);

  final State<OverlayPortal> portal;
  final RenderObject trigger;
  SemanticsNode? _parent;
  int? _nextFrame;

  /// The part of the page that had the surface in the last frame. Only a debug build knows it.
  SemanticsNode? _last;

  /// The page can hide the trigger, or show it again, in each frame.
  void _watch() => _nextFrame = SchedulerBinding.instance.scheduleFrameCallback((_) {
    markNeedsSemanticsUpdate();
    _watch();
  }, scheduleNewFrame: false);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch();
  }

  @override
  void detach() {
    SchedulerBinding.instance.cancelFrameCallbackWithId(_nextFrame!);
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
    final isHidden = _isHidden;
    var takesSurface = isHidden;
    // A row of a list can have the surface in its own node, and it keeps this node. Flutter then reads the new parent before the
    // row, and only a debug build examines this. It gets the new parent in the next frame. With no such wait in the app, the
    // cursor of a screen reader stays in the surface.
    assert(() {
      if (takesSurface && (_last?.attached ?? false)) {
        takesSurface = false;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (attached) markNeedsSemanticsUpdate();
        });
      }
      _last = null;
      for (RenderObject? part = trigger; part != null && _last == null && !isHidden; part = part.parent) {
        if (part.debugSemantics case final node? when node.traversalParentIdentifier == portal) _last = node;
      }
      return true;
    }());
    super.assembleSemanticsNode(node, config, [
      if (takesSurface)
        (_parent ??= SemanticsNode())
          ..rect = semanticBounds
          ..updateWith(config: SemanticsConfiguration()..traversalParentIdentifier = portal),
    ]);
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _parent = null;
  }

  /// True when a part of the page around the trigger does not give it to a screen reader.
  bool get _isHidden {
    for (var part = trigger, around = part.parent; around != null; part = around, around = part.parent) {
      var isThere = false;
      around.visitChildrenForSemantics((child) => isThere = isThere || child == part);
      if (!isThere) return true;
    }
    return false;
  }
}
