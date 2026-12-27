import 'package:flutter/widgets.dart';

import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import 'tab_panels.dart';
import 'tab_strip.dart';

/// One view of [MonoTabs].
@immutable
class MonoTab<T extends Object> {
  /// Makes a view with its name and its content.
  const MonoTab({
    required this.value,
    required this.label,
    this.count,
    this.enabled = true,
    this.disabledReason,
    required this.panel,
  });

  /// The identity of the view. Each view has a different value.
  final T value;

  /// The name, for example Products. Keep it short.
  final String label;

  /// The number of items in the view. It shows after the label.
  final int? count;

  /// False disables the tab. The arrow keys still go to it.
  final bool enabled;

  /// The cause of the disabled state, for a screen reader. Also show the cause near the tabs.
  final String? disabledReason;

  /// The content. It starts directly below the line of the tabs, thus give it its own space at the top.
  ///
  /// It comes into the tree when the user selects the tab for the first time. In a `MonoForm`, it is there from the start, unless
  /// the tab is disabled: thus its fields are part of the form, and the summary of the errors opens the tab. A field with
  /// `autofocus` then does not get the focus when the user opens the tab.
  final Widget panel;
}

/// Changes the view in one page. A line moves to the tab that the user selects, and its panel shows.
///
/// Use two to six tabs. For the main places of an app, use a `MonoTabBar`.
///
/// A panel that does not show keeps its state, for example a text or a scroll position. It has no focus, and its animations
/// stop.
///
/// ```dart
/// MonoTabs(
///   label: 'Storefront',
///   tabs: [
///     MonoTab(value: 'products', label: 'Products', count: 24, panel: Products()),
///     MonoTab(value: 'about', label: 'About', panel: About()),
///   ],
/// )
/// ```
class MonoTabs<T extends Object> extends StatefulWidget {
  /// Makes the tabs. With a null [value], they keep their own selection.
  const MonoTabs({
    super.key,
    required this.label,
    required this.tabs,
    this.value,
    this.initialValue,
    this.onChanged,
    this.swipeable = false,
    this.expands = false,
  });

  /// The name of the list of the tabs for a screen reader, for example Storefront.
  final String label;

  /// The views.
  final List<MonoTab<T>> tabs;

  /// The selected view, when the app keeps the selection. A value that is not in [tabs] shows no panel.
  final T? value;

  /// The selected view at the start. The default is the first view that is not disabled.
  final T? initialValue;

  /// Called when the user selects a different view, also from the summary of a form.
  final ValueChanged<T>? onChanged;

  /// True: on a touch device, a swipe on the panel also goes to the next view or to the previous one. Do not use it when a
  /// panel has a large part that scrolls to the side.
  final bool swipeable;

  /// True gives the panel all of the remaining height, for example for a panel that scrolls. The tabs then need a parent
  /// with a limited height. False gives the panel its own height.
  final bool expands;

  @override
  State<MonoTabs<T>> createState() => _MonoTabsState<T>();
}

class _MonoTabsState<T extends Object> extends State<MonoTabs<T>> {
  final GlobalKey<TabStripState> _strip = GlobalKey();
  late T? _own = _isThere(widget.initialValue) ? widget.initialValue : _first;

  T? get _first => (widget.tabs.where((tab) => tab.enabled).firstOrNull ?? widget.tabs.firstOrNull)?.value;

  bool _isThere(T? value) => widget.tabs.any((tab) => tab.value == value);

  T? get _current => widget.value ?? _own;

  bool _hasCorrectValues() {
    final values = <T>{};
    for (final tab in widget.tabs) {
      assert(values.add(tab.value), 'Two tabs of "${widget.label}" have the value "${tab.value}".');
    }
    final value = widget.value;
    assert(
      value == null || values.isEmpty || values.contains(value),
      'The value "$value" is not in the tabs of "${widget.label}".',
    );
    return true;
  }

  @override
  void didUpdateWidget(MonoTabs<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value case final value?) _own = value;
    if (!_isThere(_own)) _own = _first;
  }

  void _select(int index) {
    final tab = widget.tabs[index];
    if (!tab.enabled || tab.value == _current) return;
    emitMoment(context, MonoMoment.select, source: 'tabs');
    _show(tab.value);
  }

  void _show(T value) {
    if (widget.value == null) setState(() => _own = value);
    widget.onChanged?.call(value);
  }

  void _swipe(int step) {
    final selected = widget.tabs.indexWhere((tab) => tab.value == _current);
    if (selected < 0) return;
    for (var index = selected + step; index >= 0 && index < widget.tabs.length; index += step) {
      if (widget.tabs[index].enabled) return _select(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    assert(_hasCorrectValues());
    final formats = MonoFormats.of(context);
    final current = _current;
    final index = widget.tabs.indexWhere((tab) => tab.value == current);
    final selected = index < 0 ? null : index;
    final panels = TabPanels(
      panels: [
        for (final tab in widget.tabs) (id: tab.value, label: tab.label, enabled: tab.enabled, child: tab.panel),
      ],
      selected: selected,
      onOpen: (index) => _show(widget.tabs[index].value),
      onSwipe: widget.swipeable ? _swipe : null,
      onFocusLost: () => _strip.currentState?.focusSelected(),
    );
    return Column(
      mainAxisSize: widget.expands ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabStrip(
          key: _strip,
          label: widget.label,
          tabs: [
            for (final tab in widget.tabs)
              (
                id: tab.value,
                label: tab.label,
                count: tab.count == null ? null : formats.number(tab.count!),
                enabled: tab.enabled,
                disabledReason: tab.disabledReason,
              ),
          ],
          selected: selected,
          onSelected: _select,
        ),
        // The same widget in the two cases, thus the panels keep their state when [MonoTabs.expands] changes.
        Flexible(flex: widget.expands ? 1 : 0, fit: widget.expands ? FlexFit.tight : FlexFit.loose, child: panels),
      ],
    );
  }
}
