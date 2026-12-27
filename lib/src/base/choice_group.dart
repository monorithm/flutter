import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../l10n/localizations.dart';
import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'directed_text.dart';
import 'message_line.dart';
import 'roving.dart';
import 'spoken.dart';
import 'text_style.dart';

/// A group of options with one selection: the name above, the options with one Tab stop, and the message below.
///
/// A screen reader gets a radio group with the name, and with the error or the help text as its description. Each option is
/// a [RovingItem] with a `Pressable`.
class ChoiceGroup extends StatefulWidget {
  /// Puts [label] above [child] and the message below it.
  const ChoiceGroup({
    super.key,
    required this.label,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.help,
    this.error,
    this.disabledReason,
    this.enabled = true,
    required this.labelGap,
    required this.messageGap,
    required this.focusNode,
    this.onFocusChange,
    required this.child,
  });

  /// The name of the group.
  final String label;

  /// True shows the mark for a group that is not necessary.
  final bool optional;

  /// A different text of the mark.
  final String? optionalLabel;

  /// True: a screen reader tells that the user must select an option.
  final bool isRequired;

  /// The help text.
  final String? help;

  /// The error that shows.
  final String? error;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// False disables all options. The keys still go to each option, and they change nothing.
  final bool enabled;

  /// The gap between the name and the options.
  final double labelGap;

  /// The gap between the options and the message.
  final double messageGap;

  /// The node of the group. When it gets the focus, the focus goes to the Tab stop, see [focusTabStop].
  final FocusNode focusNode;

  /// Tells when the focus goes into the group and out of it.
  final ValueChanged<bool>? onFocusChange;

  /// The options.
  final Widget child;

  /// Moves the focus to the Tab stop of the group with [node]: the selected option, else the first one.
  static void focusTabStop(FocusNode node) => node.traversalDescendants.firstOrNull?.requestFocus();

  @override
  State<ChoiceGroup> createState() => _ChoiceGroupState();
}

class _ChoiceGroupState extends State<ChoiceGroup> {
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(ChoiceGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  // The app gave the focus to the group. When an option had it before, the Tab stop is correct only after the next build.
  void _onFocus() {
    if (!widget.focusNode.hasPrimaryFocus) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && widget.focusNode.hasPrimaryFocus) ChoiceGroup.focusTabStop(widget.focusNode);
      })
      ..ensureVisualUpdate();
  }

  // The node also tells a move between the group and its option.
  void _onFocusChange(bool hasFocus) {
    if (hasFocus == _hasFocus) return;
    _hasFocus = hasFocus;
    widget.onFocusChange?.call(hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    final ChoiceGroup(
      :label,
      :optional,
      :isRequired,
      :help,
      :error,
      :disabledReason,
      :enabled,
      :labelGap,
      :messageGap,
      :focusNode,
      :child,
    ) = widget;
    final mono = context.mono;
    final spoken = spokenField(
      context,
      label: optional ? '$label ${_optional(context)}' : label,
      isRequired: isRequired,
      enabled: enabled,
      error: error,
      help: help,
      disabledReason: disabledReason,
    );
    final hasMessage = (enabled && error != null) || (!enabled && disabledReason != null) || help != null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: spoken.label,
      hint: spoken.hint,
      child: Focus(
        focusNode: focusNode,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: _onFocusChange,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: labelGap),
              child: ExcludeSemantics(
                child: Wrap(
                  spacing: mono.space.x1,
                  children: [
                    DirectedText(
                      label,
                      style: textStyleOf(
                        context,
                        MonoTextSize.small,
                        color: mono.color.fg2,
                        weight: mono.fontWeight.strong,
                      ),
                    ),
                    if (optional)
                      DirectedText(
                        _optional(context),
                        style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
                      ),
                  ],
                ),
              ),
            ),
            RovingGroup(homeAndEnd: false, visitsDisabled: !enabled, remembersLast: false, child: child),
            if (hasMessage)
              Padding(
                padding: EdgeInsets.only(top: messageGap),
                child: MessageLine(error: error, disabledReason: disabledReason, help: help, enabled: enabled),
              ),
          ],
        ),
      ),
    );
  }

  String _optional(BuildContext context) => widget.optionalLabel ?? MonoLocalizations.of(context).commonOptional;
}

/// The flag `selected` of an option for a screen reader: iOS and macOS read it in place of `checked`. The other platforms get
/// null, because they would read the state two times.
bool? selectsLikeApple({required bool isSelected}) => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => isSelected,
  _ => null,
};
