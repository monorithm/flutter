import 'package:flutter/widgets.dart';

import '../../base/focus_after.dart';
import '../../base/state_block.dart';
import '../button/button.dart';

/// The one action of a [MonoEmptyState]: a primary button.
@immutable
class MonoEmptyStateAction {
  /// Makes the action. A null [onPressed] disables it.
  const MonoEmptyStateAction({required this.label, required this.onPressed, this.startIcon, this.disabledReason});

  /// The next step, as a verb, for example "Add a product".
  final String label;

  /// The action. The button emits its moment before this call.
  final VoidCallback? onPressed;

  /// An icon at the start side of the label.
  final Widget? startIcon;

  /// The cause of the disabled state, for a screen reader. Also show the cause in the text.
  final String? disabledReason;
}

/// Tells why there is no content, and gives the next step.
///
/// Show it only when the result is known. While the content loads, show the skeleton of the content. If the content does
/// not load because of a failure, show an alert with a retry action.
///
/// The empty state has the width of its container, and it is as high as its content. In a container that is too low, for
/// example above the on-screen keyboard, it scrolls.
///
/// ```dart
/// MonoEmptyState(
///   icon: const MonoIcon(MonoIcons.box),
///   title: 'No orders at this time',
///   text: 'When a customer orders an item, the order shows here.',
///   action: MonoEmptyStateAction(label: 'Add an item', onPressed: _add),
/// )
/// ```
class MonoEmptyState extends StatelessWidget {
  /// Makes the empty state.
  const MonoEmptyState({
    super.key,
    required this.title,
    required this.text,
    this.icon,
    this.action,
    this.headingLevel = 2,
  }) : assert(headingLevel >= 1 && headingLevel <= 6, 'A heading has a level from 1 to 6.');

  /// What is not there, for example "No orders at this time".
  final String title;

  /// One line of text: why there is no content, or when the content comes.
  final String text;

  /// An icon of the content. Assistive technology does not read it.
  final Widget? icon;

  /// The one primary action, or null for no action.
  final MonoEmptyStateAction? action;

  /// The level of the title in the page.
  final int headingLevel;

  @override
  Widget build(BuildContext context) => FocusAfter(
    child: Center(
      heightFactor: 1,
      child: Actions(
        actions: {ScrollIntent: _PageKeys(context)},
        child: SingleChildScrollView(
          primary: false,
          child: StateBlock(
            icon: icon,
            title: title,
            description: text,
            headingLevel: headingLevel,
            actions: [
              if (action case final action?)
                MonoButton(
                  variant: MonoButtonVariant.primary,
                  startIcon: action.startIcon,
                  onPressed: action.onPressed,
                  disabledReason: action.disabledReason,
                  child: Text(action.label),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Page Down and Page Up on the action scroll the page around, when the empty state has space for all its content.
class _PageKeys extends ContextAction<ScrollIntent> {
  _PageKeys(this._page);

  final BuildContext _page;
  final ScrollAction _scroll = ScrollAction();

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) {
    final position = context == null ? null : Scrollable.maybeOf(context)?.position;
    final scrolls = position != null && position.hasContentDimensions && position.maxScrollExtent > 0;
    _scroll.invoke(intent, scrolls ? context : _page);
  }
}
