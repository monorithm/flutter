import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Moves a screen reader to the part of [context], or to the nearest part around it that a screen reader knows.
///
/// On a phone, a screen reader does not follow each move of the focus of the keyboard. Call this after the frame that shows
/// the part: before it, a screen reader does not know the part.
void moveReaderTo(BuildContext? context) => context?.findRenderObject()?.sendSemanticsEvent(const FocusSemanticEvent());

/// True when [context] is in a dialog that is below [surface]. A screen reader goes into a new dialog without help, and it
/// starts at its name.
bool isInDialog(BuildContext context, {required BuildContext surface}) {
  final end = surface.findRenderObject();
  for (var part = context.findRenderObject(); part != null && part != end; part = part.parent) {
    if (part is RenderSemanticsAnnotations && (part.properties.scopesRoute ?? false)) return true;
  }
  return false;
}
