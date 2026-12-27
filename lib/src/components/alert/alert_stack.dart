import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/focus_after.dart';
import '../../base/kept_focus.dart';
import '../../base/text_style.dart';
import '../../base/tone.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'alert.dart';

/// One banner of a [MonoAlertStack].
@immutable
final class MonoAlertBanner {
  /// Makes a banner with an [id] that stays the same while the problem is there.
  const MonoAlertBanner({
    required this.id,
    this.tone = MonoTone.info,
    this.icon,
    required this.title,
    required this.text,
    this.secondLine,
    this.action,
    this.dismissible = false,
  }) : assert(tone != MonoTone.highlight, 'A banner has a signal, or it is neutral'),
       assert((tone == MonoTone.neutral) == (icon != null), 'Only a neutral banner has an icon of its own');

  /// The name of the banner. Each banner of a stack has a different one.
  final String id;

  /// The type of the message.
  final MonoTone tone;

  /// The icon of a neutral banner.
  final Widget? icon;

  /// The result of the message.
  final String title;

  /// The details of the message and the step for the user.
  final String text;

  /// A second line of text.
  final String? secondLine;

  /// One action or no action.
  final MonoAlertAction? action;

  /// True when the user can close the banner. A banner about a problem that stops the user stays.
  final bool dismissible;
}

/// The banners of a page, two at most. The others wait until one of the two goes away.
///
/// ```dart
/// MonoAlertStack(
///   banners: [if (isOffline) offline, for (final problem in problems) problem.banner],
///   dismissedLabel: 'You closed all the messages that you can close.',
/// )
/// ```
///
/// The sequence is danger, warning, info, neutral, and success. A closed banner comes back only with a new title or a new text.
class MonoAlertStack extends StatefulWidget {
  /// Shows [banners].
  const MonoAlertStack({
    super.key,
    required this.banners,
    this.label,
    this.onDismiss,
    this.dismissLabel,
    this.actionBelow,
    this.dismissedLabel,
    this.showAgainLabel,
    this.onShowAgain,
  });

  /// All banners that the page has now.
  final List<MonoAlertBanner> banners;

  /// The name of the stack for a screen reader. The default is "Messages".
  final String? label;

  /// Called with the id of a banner after the user closed it.
  final ValueChanged<String>? onDismiss;

  /// The name of each close button. The default is "Close".
  final String? dismissLabel;

  /// The place of the actions, as in [MonoAlert].
  final bool? actionBelow;

  /// The message that shows when the user closed all banners that have a close button. Null shows no message.
  final String? dismissedLabel;

  /// The action next to [dismissedLabel]. The default is "Show all messages again".
  final String? showAgainLabel;

  /// Called after the closed banners show again.
  final VoidCallback? onShowAgain;

  @override
  State<MonoAlertStack> createState() => _MonoAlertStackState();
}

class _MonoAlertStackState extends State<MonoAlertStack> with AutomaticKeepAliveClientMixin {
  static const int _most = 2;
  static const List<MonoTone> _order = [
    MonoTone.danger,
    MonoTone.warning,
    MonoTone.info,
    MonoTone.neutral,
    MonoTone.success,
  ];

  /// The words of each closed banner, with its id.
  final Map<String, String> _closed = {};

  static String _wordsOf(MonoAlertBanner banner) => '${banner.title}\n${banner.text}';

  /// A new message with the same id can come while the old one closes. It is not closed.
  bool _isClosed(MonoAlertBanner banner) => _closed[banner.id] == _wordsOf(banner);

  /// In a list that scrolls far away and back, a closed banner does not come back.
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(MonoAlertStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final words = {for (final banner in widget.banners) banner.id: _wordsOf(banner)};
    _closed.removeWhere((id, closed) => words[id] != closed);
  }

  List<MonoAlertBanner> get _open => [
    for (final tone in _order)
      for (final banner in widget.banners)
        if (banner.tone == tone && !_isClosed(banner)) banner,
  ];

  void _dismiss(MonoAlertBanner banner) {
    if (!mounted) return;
    setState(() => _closed[banner.id] = _wordsOf(banner));
    widget.onDismiss?.call(banner.id);
  }

  void _showAgain() {
    setState(_closed.clear);
    widget.onShowAgain?.call();
  }

  /// True for the first button of a banner. Its own home is the nearest one around it, and each button has its place there.
  static bool _isFirstButton(FocusNode node) {
    final place = node.context!;
    if (place.findAncestorWidgetOfExactType<_StackItem>() == null) return false;
    double placeOf(FocusNode it) => (FocusTraversalOrder.maybeOf(it.context!)! as NumericFocusOrder).order;
    return FocusHome.maybeOf(place)!.traversalDescendants.every((it) => placeOf(it) >= placeOf(node));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    assert(
      widget.banners.map((banner) => banner.id).toSet().length == widget.banners.length,
      'Two banners of a MonoAlertStack have the same id',
    );
    final open = _open;
    final shown = open.take(_most).toList();
    final again =
        widget.dismissedLabel != null && widget.banners.any(_isClosed) && !open.any((banner) => banner.dismissible);
    if (shown.isEmpty && !again) return const SizedBox.shrink();
    final words = MonoLocalizations.of(context);
    return FocusAfter(
      child: Semantics(
        role: SemanticsRole.region,
        container: true,
        explicitChildNodes: true,
        label: widget.label ?? words.alertStack,
        child: FocusHome(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AlertGeometry(context.mono).stackGap,
            children: [
              for (final banner in shown)
                _StackItem(
                  key: ValueKey(banner.id),
                  child: FocusAfter(
                    accepts: _isFirstButton,
                    child: MonoAlert.banner(
                      tone: banner.tone,
                      icon: banner.icon,
                      title: banner.title,
                      text: banner.text,
                      secondLine: banner.secondLine,
                      action: banner.action,
                      actionBelow: widget.actionBelow,
                      onDismiss: banner.dismissible ? () => _dismiss(banner) : null,
                      dismissLabel: widget.dismissLabel,
                    ),
                  ),
                ),
              if (again) _message(context, widget.showAgainLabel ?? words.alertShowAgain),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message(BuildContext context, String action) => FocusAfter(
    accepts: (_) => false,
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AlertGeometry(context.mono).iconGap,
      children: [
        Semantics(
          container: true,
          role: SemanticsRole.status,
          child: DirectedText(
            widget.dismissedLabel!,
            style: textStyleOf(context, MonoTextSize.small, color: context.mono.color.fg2),
          ),
        ),
        MonoButton(
          variant: MonoButtonVariant.link,
          size: MonoButtonSize.sm,
          onPressed: _showAgain,
          child: Text(action),
        ),
      ],
    ),
  );
}

/// The place of one banner in the stack.
class _StackItem extends StatelessWidget {
  const _StackItem({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
