import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/tab_order.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import 'accordion_section.dart';
import 'header_in_view.dart';

/// One section of a [MonoAccordion].
@immutable
class MonoAccordionSection<T extends Object> {
  /// Makes a section.
  const MonoAccordionSection({required this.value, required this.title, this.summary, required this.content});

  /// The id of the section. Two sections never have the same one.
  final T value;

  /// The title of the header, for example "Delivery".
  final String title;

  /// One line below the title that tells what is in the section, for example "Two to four days".
  final String? summary;

  /// The content. It shows only while the section is open, and it keeps its state while the section is closed. In a `MonoForm`,
  /// the fields in a closed section are part of the form, and the summary of the errors opens the section. A field with
  /// `autofocus` then does not get the focus when the user opens the section.
  ///
  /// Never put an amount, a total, a warning, or a necessary action in it: show them outside the accordion.
  final Widget content;
}

/// Sections with a title that open and close, for long secondary content.
///
/// ```dart
/// MonoAccordion(
///   sections: [
///     MonoAccordionSection(
///       value: 'delivery',
///       title: 'Delivery',
///       summary: 'Two to four days',
///       content: Text('We send each package on the next work day.'),
///     ),
///     MonoAccordionSection(value: 'returns', title: 'Returns', content: Text('You can send an item back in 30 days.')),
///   ],
/// )
/// ```
///
/// - One section is open at a time. With [multiple], more than one can be open. The user can always close each section.
/// - The accordion keeps the open sections, from [initialValue]. Give [value] and [onChanged] to keep them in the app.
/// - The header of a press stays in the window while a section above it closes. When the app closes the section that the user
///   sees, its header comes into the window.
/// - When a section closes with the focus in its content, its header gets the focus.
class MonoAccordion<T extends Object> extends StatefulWidget {
  /// Makes an accordion.
  const MonoAccordion({
    super.key,
    required this.sections,
    this.multiple = false,
    this.value,
    this.initialValue = const {},
    this.onChanged,
    this.headingLevel = 3,
  }) : assert(headingLevel >= 2 && headingLevel <= 6, 'The level of the headers is from 2 to 6.');

  /// The sections, from the top.
  final List<MonoAccordionSection<T>> sections;

  /// True when more than one section can be open.
  final bool multiple;

  /// The open sections, when the app keeps the state. With one section at a time, only the first value counts.
  final Set<T>? value;

  /// The sections that are open at the start, when the accordion keeps the state.
  final Set<T> initialValue;

  /// Called when the user opens or closes a section, also from the summary of a form, with the open sections.
  final ValueChanged<Set<T>>? onChanged;

  /// The level of the headers: the level after the heading above the accordion.
  final int headingLevel;

  @override
  State<MonoAccordion<T>> createState() => _MonoAccordionState<T>();
}

class _MonoAccordionState<T extends Object> extends State<MonoAccordion<T>> {
  final Map<T, _Nodes> _nodes = {};
  final HeaderInView _inView = HeaderInView();
  final FocusTraversalPolicy _order = ReadingOrderTraversalPolicy(requestFocusCallback: showFocused);
  late Set<T> _own = widget.initialValue;
  late Set<T> _open = _nextOpen();

  /// The section of the last press on a header, until it changes.
  T? _pressed;

  /// True when the last change came from a press on a header that the user sees. That header stays in its place.
  bool _isPress = false;

  /// The section that the header follows during the motion.
  T? _followed;

  /// The section with the focus or with the last touch, also while a sheet from its content has the focus.
  ({T value, bool inContent})? _within;

  /// The place of a section that closed or went away while it had the focus. A header gets the focus when it is free.
  ({T value, int place})? _lost;

  FocusScopeNode? _scope;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
    assert(_hasDifferentValues());
  }

  bool _hasDifferentValues() {
    final values = <T>{};
    for (final section in widget.sections) {
      assert(values.add(section.value), 'Two sections of the accordion have the value "${section.value}".');
    }
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = FocusScope.of(context);
  }

  @override
  void didUpdateWidget(MonoAccordion<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(_hasDifferentValues());
    _update(oldWidget.sections);
  }

  Set<T> _nextOpen() {
    final values = {for (final section in widget.sections) section.value};
    final open = (widget.value ?? _own).where(values.contains);
    return widget.multiple ? open.toSet() : open.take(1).toSet();
  }

  void _press(T value) {
    _pressed = value;
    // A press with a finger does not move the focus. It is the last touch.
    if (!_nodes.values.any((nodes) => nodes.area.hasFocus)) _within = (value: value, inContent: false);
    final opens = !_open.contains(value);
    _change(widget.multiple ? {..._open.where((open) => open != value), if (opens) value} : {if (opens) value});
  }

  void _change(Set<T> next) {
    if (widget.value == null) {
      setState(() {
        _own = next;
        _update(widget.sections);
      });
    }
    widget.onChanged?.call(next);
  }

  /// Compares the sections with the ones before. The layout is still the one from before the change.
  void _update(List<MonoAccordionSection<T>> before) {
    final was = _open;
    final now = _open = _nextOpen();
    final values = [for (final section in widget.sections) section.value];
    if (before != widget.sections || was.length != now.length || !was.containsAll(now)) {
      _follow(values, was, now);
      _keepFocus([for (final section in before) section.value], values, was, now);
    }
    // The nodes of a section that went away stay until its widgets are gone.
    final gone = _nodes.keys.toSet().difference(values.toSet());
    if (gone.isEmpty) return;
    final nodes = [for (final value in gone) _nodes.remove(value)!];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in nodes) {
        node.dispose();
      }
    });
  }

  void _follow(List<T> values, Set<T> was, Set<T> now) {
    bool changed(T value) => was.contains(value) != now.contains(value);
    final closed = values.where((value) => was.contains(value) && changed(value)).toList();
    final pressed = _pressed;
    T? follows;
    final header = _nodes[pressed]?.header.context;
    if (pressed != null && changed(pressed)) _pressed = null;
    _isPress = pressed != null && changed(pressed) && header != null && isSeen(header);
    if (_isPress) {
      // Only a section above the header moves it.
      final place = values.indexOf(pressed as T);
      if (closed.any((value) => values.indexOf(value) < place)) follows = pressed;
    } else {
      follows = closed.where((value) {
        final section = _nodes[value]?.area.context;
        return section != null && isSeen(section);
      }).firstOrNull;
    }
    if (closed.isEmpty && !now.any(changed)) return;
    _followed = follows;
    _inView.follow(_nodes[follows]?.header.context);
  }

  void _onMove(T value, double change) {
    final followed = _followed;
    if (followed == null) return;
    final values = [for (final section in widget.sections) section.value];
    _inView.move(values.indexOf(value) < values.indexOf(followed) ? change : 0);
  }

  void _keepFocus(List<T> before, List<T> values, Set<T> was, Set<T> now) {
    final within = _within;
    if (within == null) return;
    final value = within.value;
    final isGone = !values.contains(value);
    final isShut = within.inContent && was.contains(value) && !now.contains(value);
    if (!isGone && !isShut) return;
    final focused = FocusManager.instance.primaryFocus;
    final isFree = focused == null || _isAround(focused) || (_nodes[value]?.area.hasFocus ?? false);
    // The focus is at a different place of the page, and it stays there.
    if (!isFree && (_scope?.hasFocus ?? false)) return;
    // While a sheet has the focus, the header waits.
    _lost = (value: value, place: before.indexOf(value));
    if (isFree) _focusHeader(scrolls: !_isPress);
  }

  /// Gives the focus to the header of the section, or to the header in its place. With [scrolls] false, the page stays at its
  /// place.
  void _focusHeader({bool scrolls = true}) {
    final lost = _lost;
    if (lost == null || widget.sections.isEmpty) return;
    final place = widget.sections.indexWhere((section) => section.value == lost.value);
    final next = widget.sections[place >= 0 ? place : math.min(math.max(lost.place, 0), widget.sections.length - 1)];
    void focus() {
      final header = _nodes[next.value]?.header;
      final context = header?.context;
      if (!mounted || header == null || context == null) return;
      header.requestFocus();
      if (scrolls && _followed == null) _inView.show(context);
    }

    _nodes[next.value]?.header.context == null ? WidgetsBinding.instance.addPostFrameCallback((_) => focus()) : focus();
  }

  void _onFocus() {
    final focused = FocusManager.instance.primaryFocus;
    for (final MapEntry(key: value, value: nodes) in _nodes.entries) {
      if (!nodes.area.hasFocus) continue;
      _within = (value: value, inContent: !nodes.header.hasFocus);
      if (nodes.header.hasFocus) _lost = null;
      return;
    }
    if (focused == null || _isAround(focused)) {
      // No control has the focus: only a part of the page around the accordion.
      if (_lost == null) return;
      _focusHeader();
      _lost = null;
    } else if (focused.ancestors.contains(_scope)) {
      // A different control of the page. A sheet is not in this scope.
      _within = null;
      _lost = null;
    }
  }

  bool _isAround(FocusNode focused) => _nodes.values.firstOrNull?.area.ancestors.contains(focused) ?? false;

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final sections = widget.sections;
    if (sections.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: mono.color.surface,
        border: Border.all(color: mono.color.line, width: AccordionGeometry(mono).containerRing),
        borderRadius: BorderRadius.circular(mono.radius.lg),
      ),
      // Tab goes from an open header into its content, also with a different control next to the accordion.
      child: FocusTraversalGroup(
        policy: _order,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, section) in sections.indexed)
              AccordionSectionView(
                key: ValueKey(section.value),
                title: section.title,
                summary: section.summary,
                content: section.content,
                open: _open.contains(section.value),
                isFirst: index == 0,
                isLast: index == sections.length - 1,
                headingLevel: widget.headingLevel,
                header: (_nodes[section.value] ??= _Nodes()).header,
                area: _nodes[section.value]!.area,
                onPressed: () => _press(section.value),
                onOpen: () => _change({if (widget.multiple) ..._open, section.value}),
                onTouched: () => _within = (value: section.value, inContent: true),
                onMove: (change) => _onMove(section.value, change),
              ),
          ],
        ),
      ),
    );
  }
}

class _Nodes {
  final FocusNode header = FocusNode(debugLabel: 'accordion header');
  final FocusNode area = FocusNode(debugLabel: 'accordion section', canRequestFocus: false, skipTraversal: true);

  void dispose() {
    header.dispose();
    area.dispose();
  }
}
