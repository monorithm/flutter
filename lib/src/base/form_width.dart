import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'bottom_edge.dart';

/// The largest width of the fields of a form at [context]. A sheet and a dialog have the width for their content, thus the fields
/// fill them.
double formWidthOf(BuildContext context) => BottomEdge.isBuiltInSurface(context) || ModalRoute.of(context) is PopupRoute
    ? double.infinity
    : context.mono.size.formMaxWidth;
