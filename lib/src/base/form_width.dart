import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';

/// The largest width of the fields of a form at [context]. A sheet and a dialog have the width for their content, thus the fields
/// fill them. Around the fields, a [FormWidth] gives the limit in a dialog with no width of its own.
double formWidthOf(BuildContext context) => BottomEdge.isBuiltInSurface(context) || ModalRoute.of(context) is PopupRoute
    ? double.infinity
    : context.mono.size.formMaxWidth;

/// The limit of a form in a dialog that is not from this package. A dialog with a fixed width keeps it, and the fields fill it. A
/// `Dialog` of Flutter takes the width of its content, thus the form has its largest width there.
class FormWidth extends StatelessWidget {
  /// Limits [child] to the largest width of the fields and the horizontal space [margin] around them.
  const FormWidth({super.key, this.margin = 0, required this.child});

  /// The space at the two sides of the fields.
  final double margin;

  /// The form.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isLimited = !BottomEdge.isBuiltInSurface(context) && ModalRoute.of(context) is PopupRoute;
    final limit = isLimited ? context.mono.size.formMaxWidth + margin : double.infinity;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: limit),
      child: child,
    );
  }
}
