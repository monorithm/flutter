import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/in_view.dart';
import '../../base/last_input.dart';
import '../../base/list_navigator.dart';
import '../../base/option_row.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';

/// One option of a [SelectList].
@immutable
final class SelectItem {
  /// Makes an option.
  const SelectItem({
    required this.id,
    required this.name,
    this.locale,
    this.detail,
    this.enabled = true,
    required this.isSelected,
  });

  /// The value.
  final Object id;

  /// The name.
  final String name;

  /// The language of the name.
  final Locale? locale;

  /// The description, or the cause that the option is not available.
  final String? detail;

  /// False: the user cannot select it.
  final bool enabled;

  /// True shows the check.
  final bool isSelected;
}

/// The options of a select. The focus is in the list, and [list] tells the active option.
class SelectList extends StatefulWidget {
  /// Shows [options].
  const SelectList({
    super.key,
    required this.label,
    required this.options,
    required this.list,
    required this.focusNode,
    required this.onChosen,
    required this.onTab,
  });

  /// The name of the list for a screen reader.
  final String label;

  /// The options.
  final List<SelectItem> options;

  /// The active option. The owner gives it the items.
  final ListNavigator list;

  /// The focus of the list.
  final FocusNode focusNode;

  /// Called for a press on an option, and for Enter and Space.
  final ValueChanged<int> onChosen;

  /// Called for Tab. Null: Tab goes to the next control of the surface.
  final void Function({required bool forward})? onTab;

  @override
  State<SelectList> createState() => _SelectListState();
}

class _SelectListState extends State<SelectList> {
  final Map<Object, GlobalKey> _rows = {};
  late bool _byKey = LastInput.isKey;
  bool _isPointing = false;

  @override
  void initState() {
    super.initState();
    widget.list.addListener(_onActive);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showActive());
  }

  @override
  void didUpdateWidget(SelectList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final option in widget.options) option.id};
    _rows.removeWhere((id, _) => !ids.contains(id));
  }

  @override
  void dispose() {
    widget.list.removeListener(_onActive);
    super.dispose();
  }

  void _onActive() {
    if (!mounted) return;
    setState(() {});
    // The list does not move below a mouse.
    if (!_isPointing) _showActive();
  }

  void _showActive() {
    final active = widget.list.active;
    if (!mounted || active == null) return;
    final row = _rows[widget.options[active].id]?.currentContext;
    if (row != null) bringIntoView(row, margin: SelectGeometry(context.mono).listPadding, animate: false);
  }

  void _point(int index) {
    if (widget.list.active == index && !_byKey) return;
    _isPointing = true;
    _byKey = false;
    widget.list.active == index ? setState(() {}) : widget.list.active = index;
    _isPointing = false;
  }

  static final Set<LogicalKeyboardKey> _chooses = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.gameButtonA,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final isTab = event.logicalKey == LogicalKeyboardKey.tab;
    if (event is KeyDownEvent && !_byKey && !isTab) setState(() => _byKey = true);
    if (widget.list.onKey(event, typeahead: true) == KeyEventResult.handled) return KeyEventResult.handled;
    if (_chooses.contains(event.logicalKey)) {
      final active = widget.list.active;
      if (event is KeyDownEvent && active != null) widget.onChosen(active);
      return KeyEventResult.handled;
    }
    final onTab = widget.onTab;
    if (!isTab || onTab == null || event is KeyUpEvent) return KeyEventResult.ignored;
    if (event is KeyDownEvent) onTab(forward: !HardwareKeyboard.instance.isShiftPressed);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    role: SemanticsRole.list,
    label: widget.label,
    child: Focus(
      focusNode: widget.focusNode,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [for (final (index, option) in widget.options.indexed) _row(context, index, option)],
      ),
    ),
  );

  Widget _row(BuildContext context, int index, SelectItem option) {
    final mono = context.mono;
    final geometry = SelectGeometry(mono);
    final isActive = widget.list.active == index;
    final SelectItem(:name, :locale, :detail, :enabled, :isSelected) = option;
    return OptionRow(
      key: _rows.putIfAbsent(option.id, GlobalKey.new),
      source: 'select',
      label: voiced(joinSpoken(context, [name, if (enabled) detail])!, part: name, locale: locale),
      hint: enabled ? null : detail,
      isActive: isActive,
      hasFocus: isActive,
      showsRing: isActive && _byKey,
      isSelected: isSelected,
      onPressed: enabled ? () => widget.onChosen(index) : null,
      onPointed: () => _point(index),
      onFocus: () => widget.list.active = index,
      radius: mono.radius.sm,
      minHeight: mono.size.controlMd,
      padding: EdgeInsets.symmetric(horizontal: geometry.optionPadding, vertical: geometry.optionPaddingBlock),
      child: _OptionText(
        name: name,
        locale: locale,
        detail: detail,
        enabled: enabled,
        isSelected: isSelected,
        isActive: isActive,
      ),
    );
  }
}

class _OptionText extends StatelessWidget {
  const _OptionText({
    required this.name,
    required this.locale,
    required this.detail,
    required this.enabled,
    required this.isSelected,
    required this.isActive,
  });

  final String name;
  final Locale? locale;
  final String? detail;
  final bool enabled;
  final bool isSelected;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    // The cause of a disabled option stays readable.
    Widget faded(Widget child) => enabled ? child : Opacity(opacity: mono.opacity.disabled, child: child);
    return Row(
      spacing: SelectGeometry(mono).optionGap,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              faded(
                DirectedText(
                  name,
                  locale: locale,
                  style: textStyleOf(
                    context,
                    MonoTextSize.body,
                    color: isSelected ? mono.color.fgStrong : null,
                    weight: isSelected ? mono.fontWeight.strong : null,
                    locale: locale,
                  ),
                ),
              ),
              if (detail case final detail?)
                DirectedText(
                  detail,
                  // On the selected fill, the muted text color has a contrast of less than 4.5 to 1.
                  style: textStyleOf(
                    context,
                    MonoTextSize.small,
                    color: isActive ? mono.color.fg2 : mono.color.fgMuted,
                  ),
                ),
            ],
          ),
        ),
        if (isSelected) faded(MonoIcon(MonoIcons.check, color: mono.color.accent)),
      ],
    );
  }
}
