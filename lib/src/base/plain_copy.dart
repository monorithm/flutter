import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../l10n/true_minus.dart';

/// A number in a text that the user can select. A copy of it has a hyphen for the true minus sign, and a normal space for a space
/// that does not break a line. Thus a spreadsheet and other apps read an amount and a phone number.
///
/// It has an effect only in a selection area of the app.
class PlainCopy extends StatefulWidget {
  /// Changes the copy of [child].
  const PlainCopy({super.key, required this.child});

  /// The number.
  final Widget child;

  @override
  State<PlainCopy> createState() => _PlainCopyState();
}

class _PlainCopyState extends State<PlainCopy> {
  _PlainMinus? _delegate;

  @override
  void dispose() {
    _delegate?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SelectionContainer.maybeOf(context) == null
      ? widget.child
      : SelectionContainer(delegate: _delegate ??= _PlainMinus(), child: widget.child);
}

class _PlainMinus extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final content = super.getSelectedContent();
    return content == null ? null : SelectedContent(plainText: withPlainMinus(content.plainText));
  }
}
