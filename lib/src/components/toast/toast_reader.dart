import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/kept_focus.dart';
import 'toast_queue.dart';

/// Marks the semantics nodes of a toast.
final class ToastTag extends SemanticsTag {
  /// Marks the nodes of [entry].
  ToastTag(this.entry) : super('toast');

  /// The toast.
  final ToastEntry entry;
}

/// The cursor of a screen reader.
///
/// Android and iOS tell each part of the screen that gets the cursor. The keyboard focus is a different one: on a phone, it is
/// not at the control that a screen reader pressed.
abstract final class ReaderCursor {
  /// The part with the cursor, or null with no screen reader.
  static int? get now =>
      SemanticsBinding.instance.semanticsEnabled ? ServicesBinding.instance.accessibilityFocus.value : null;

  static SemanticsNode? _nodeOf(int? id, BuildContext place) {
    final object = place.findRenderObject();
    return id == null || object == null || !object.attached ? null : object.owner?.semanticsOwner?.getSemanticsNode(id);
  }

  /// The toast around the part [id] in the window of [place], or null.
  static ToastEntry? toastAt(int? id, BuildContext place) {
    for (var node = _nodeOf(id, place); node != null; node = node.parent) {
      if (node.tags?.whereType<ToastTag>().firstOrNull case final tag?) return tag.entry;
    }
    return null;
  }

  /// Moves the cursor to the part [id] in the window of [place]. The result is false when the part is not on the screen.
  static bool goToPart(int? id, BuildContext place) {
    final node = _nodeOf(id, place);
    node?.sendEvent(const FocusSemanticEvent());
    return node != null;
  }

  /// Moves the cursor to the control of [node], or to the first text of a [FocusHome].
  static void goTo(FocusNode node) {
    final place = node.context!;
    final object = place.findRenderObject();
    if (object == null || !object.attached) return;
    final target = FocusHome.maybeOf(place) == node ? _firstText(object) ?? object : object;
    target.sendSemanticsEvent(const FocusSemanticEvent());
  }

  static RenderParagraph? _firstText(RenderObject object) {
    RenderParagraph? first;
    void visit(RenderObject child) {
      if (first != null) return;
      final isText = child is RenderParagraph && child.text.toPlainText(includePlaceholders: false).trim().isNotEmpty;
      isText ? first = child : child.visitChildrenForSemantics(visit);
    }

    visit(object);
    return first;
  }
}
