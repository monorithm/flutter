import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/bottom_edge.dart';
import '../../base/directed_text.dart';
import '../../base/fit_row.dart';
import '../../base/in_view.dart';
import '../../base/option_row.dart';
import '../../base/spinner.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'combobox_messages.dart';
import 'combobox_option.dart';
import 'option_search.dart';

/// The content of a search list: the number of results, the activity, the problem, and the options. The focus stays in the
/// text field of the search, thus no part of the panel takes it.
class SearchPanel<T extends Object> extends StatefulWidget {
  /// Shows [search].
  const SearchPanel({
    super.key,
    required this.search,
    required this.source,
    required this.label,
    required this.isSelected,
    required this.onChosen,
    this.markOf,
    this.heading,
    this.countText,
    this.emptyText,
    this.messages = const MonoComboboxMessages(),
    this.fills = false,
    this.isInPage = false,
    this.enabled = true,
  });

  /// The query, the options, and the active option.
  final OptionSearch<T> search;

  /// The id of the contract.
  final String source;

  /// The name of the list for a screen reader. Null: the text directly before the list has it.
  final String? label;

  /// Tells if a value is selected.
  final bool Function(T value) isSelected;

  /// Called for a press on an option that is available.
  final ValueChanged<MonoComboboxOption<T>> onChosen;

  /// A mark at the start side of an option, for example a checkbox. It replaces the check at the end side.
  final Widget Function(MonoComboboxOption<T> option)? markOf;

  /// A different text above the options, for example "2 of 14 selected". It shows in each state of the list, also with no result.
  /// A screen reader still gets the number of the results.
  final String? heading;

  /// The text with the number of results. The default is the text of the combobox.
  final String Function(String count, int amount)? countText;

  /// The text when no option matches the query. The default is the text of the combobox.
  final String Function(String query)? emptyText;

  /// The texts of the app for this field.
  final MonoComboboxMessages messages;

  /// True: the list takes the full height, as in the full-screen search.
  final bool fills;

  /// True for a list that is always in view, and not on a surface. The parent gives the height, the selected option is in view
  /// at the start, and a screen reader hears the number of results only after the user types.
  final bool isInPage;

  /// False: the user cannot select an option.
  final bool enabled;

  @override
  State<SearchPanel<T>> createState() => SearchPanelState<T>();
}

/// The state of a [SearchPanel].
class SearchPanelState<T extends Object> extends State<SearchPanel<T>> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _rows = {};

  /// The item at the start of the view when a list that fills the screen opens. The list builds its items from there to the two sides,
  /// thus a selected option near the end of a long list does not build all options before it. Null: the list did not open.
  int? _start;
  final GlobalKey _startKey = GlobalKey();
  bool _isPointing = false;

  /// True: the active option comes from the mouse, and not from a key or from the query.
  bool _isPointed = false;
  Timer? _settled;
  String? _told;

  /// What the last message was for.
  Object? _state;
  String _shownQuery = '';
  int? _shownSelected;

  /// The height that the keyboard covered at the last build.
  double _covered = 0;

  OptionSearch<T> get _search => widget.search;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearch);
    _search.list.addListener(_onActive);
    _shownQuery = _search.query;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.isInPage ? _showSelected() : _showActive();
      _tellState();
    });
  }

  @override
  void didUpdateWidget(SearchPanel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _followSelected();
  }

  @override
  void dispose() {
    _settled?.cancel();
    _search.removeListener(_onSearch);
    _search.list.removeListener(_onActive);
    _scroll.dispose();
    super.dispose();
  }

  void _onSearch() {
    if (!mounted) return;
    setState(() {});
    if (_shownQuery != _search.query) {
      _shownQuery = _search.query;
      _start = 0;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _shownSelected = null;
    }
    // Also the app can give different options, for example after it loaded them.
    _followSelected();
    _tellState();
  }

  void _onActive() {
    if (!mounted) return;
    _isPointed = _isPointing;
    setState(() {});
    // The list does not move below a mouse.
    if (!_isPointing) _showActive();
    final active = _search.active;
    if (_search.isMovedByKey && active != null) _tell(active, isSelected: widget.isSelected(active.value));
  }

  void _point(int index) {
    _isPointing = true;
    _search.list.active = index;
    _isPointing = false;
  }

  /// The mouse went out of a list that is always in view. Its option is not active any more, because Enter would select an option
  /// that the user only went over. The first result is active again, but the list does not move for it.
  void _leave() {
    if (!_isPointed) return;
    final isAtStart = !_scroll.hasClients || _scroll.offset <= _scroll.position.minScrollExtent;
    _search.query.isNotEmpty && isAtStart ? _search.list.first() : _search.list.active = null;
  }

  // The state of the list for a screen reader.

  /// The text in place of the options.
  String? _advice(MonoLocalizations words) {
    if (_search.needsQuery) return widget.messages.start ?? words.comboboxStart;
    final query = _search.emptyQuery;
    return query == null ? null : (widget.messages.empty ?? widget.emptyText ?? words.comboboxEmpty)(query);
  }

  String _count(MonoLocalizations words) {
    final count = _search.found.length;
    final write = widget.messages.count ?? widget.countText ?? words.comboboxCount;
    return write(MonoFormats.of(context).number(count), count);
  }

  String _error(MonoLocalizations words) => widget.messages.error ?? words.comboboxError;

  String _loading(MonoLocalizations words) => widget.messages.loading ?? words.comboboxLoading;

  /// Tells the number of results after the user stops typing.
  void _tellState() {
    // The app can build the page again before the time ends. Then the time goes on.
    final state = (_search.query, _search.isPending, _search.isSlow, _search.hasFailed, _search.found.length);
    if (state == _state) return;
    _state = state;
    _settled?.cancel();
    if (widget.isInPage && _search.query.isEmpty) {
      _told = null;
      return;
    }
    _settled = Timer(context.mono.duration.searchWait, () {
      if (!mounted) return;
      final words = MonoLocalizations.of(context);
      final state = _search.hasFailed
          ? _error(words)
          : _search.isSlow
          ? _loading(words)
          : _search.isPending
          ? null
          : _advice(words) ?? _count(words);
      if (state == null || state == _told) return;
      _told = state;
      announce(context, state);
    });
  }

  String _spoken(MonoComboboxOption<T> option, [Iterable<String?> state = const []]) =>
      joinSpoken(context, [option.label, if (option.path != option.label) option.path, option.detail, ...state])!;

  /// The focus is in the text, thus a screen reader does not read an option by itself.
  void _tell(MonoComboboxOption<T> option, {required bool isSelected}) {
    final state = [
      if (isSelected) MonoLocalizations.of(context).commonSelected,
      if (!option.enabled) option.disabledReason,
    ];
    announce(context, _spoken(option, state), part: option.label, locale: option.locale);
  }

  /// Tells a screen reader that a key selected [option] in a list that stays open.
  void tellSelected(MonoComboboxOption<T> option) => _tell(option, isSelected: true);

  // The scroll to an option.

  int _selectedIndex() => _search.found.indexWhere((one) => widget.isSelected(one.option.value));

  /// Shows the selected option of a list that is always in view when it has a different place.
  void _followSelected() {
    if (widget.isInPage && _search.query.isEmpty && _selectedIndex() != _shownSelected) showSelected();
  }

  /// Brings the selected option into view, for example after a reset of the form.
  void showSelected() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => _showSelected())
    ..ensureVisualUpdate();

  void _showSelected() {
    if (!mounted) return;
    final index = _shownSelected = _selectedIndex();
    if (index >= 0) _show(() => index);
  }

  void _showActive() => _show(() => _search.list.active);

  /// The keyboard opens after the list. An active option that shows stays above it, and a list that the user scrolled stays at
  /// its place.
  void _keepActive() {
    if (!mounted || !_scroll.hasClients) return;
    final row = _rows[_search.list.active]?.currentContext?.findRenderObject();
    final view = _scroll.position.context.storageContext.findRenderObject();
    if (row is! RenderBox || view is! RenderBox || !row.hasSize) return;
    final top = row.localToGlobal(Offset.zero, ancestor: view).dy;
    if (top < view.size.height && top + row.size.height > 0) _showActive();
  }

  void _show(int? Function() indexOf, [int tries = 6]) {
    if (!mounted || !_scroll.hasClients) return;
    final active = indexOf();
    if (active == null) return;
    final position = _scroll.position;
    // The name of the first group comes into view too.
    if (active == 0) return position.jumpTo(position.minScrollExtent);
    final row = _rows[active]?.currentContext;
    if (row != null) {
      final margin = ComboboxGeometry(context.mono).listPadding;
      unawaited(bringIntoView(row, margin: margin, animate: false, onlyNearest: true));
      return;
    }
    // The list builds only the rows near its view. The next frame shows the rows at the estimated place.
    final built = [
      for (final MapEntry(:key, :value) in _rows.entries)
        if (value.currentContext?.findRenderObject() case final RenderBox box when box.hasSize) (key, box),
    ];
    if (built.isEmpty || tries == 0) return;
    final (near, box) = built.reduce((a, b) => (a.$1 - active).abs() <= (b.$1 - active).abs() ? a : b);
    final height = built.fold<double>(0, (sum, one) => sum + one.$2.size.height) / built.length;
    final view = _scroll.position.context.storageContext.findRenderObject()! as RenderBox;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy + position.pixels + (active - near) * height;
    position.jumpTo((top - view.size.height / 2).clamp(position.minScrollExtent, position.maxScrollExtent));
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _show(indexOf, tries - 1))
      ..ensureVisualUpdate();
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    final words = MonoLocalizations.of(context);
    final advice = _advice(words);
    final muted = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, tabular: true);
    final text = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2);
    Widget message(List<Widget> children) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: geometry.listPadding + geometry.optionPaddingInline,
        vertical: geometry.messagePaddingBlock,
      ),
      child: Row(spacing: geometry.messageGap, children: children),
    );
    final hasList = _search.found.isNotEmpty;
    // Before the server gave its answer, the number of the results is not known.
    final isKnown = hasList || !_search.isPending;
    final hasCount = !_search.isSuggested && advice == null && !_search.hasFailed && isKnown;
    final rows = [
      if (hasCount || widget.heading != null)
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            geometry.listPadding + geometry.headerPaddingInline,
            geometry.listPadding + geometry.headerPaddingTop,
            geometry.listPadding + geometry.headerPaddingInline,
            0,
          ),
          child: DirectedText(widget.heading ?? _count(words), style: muted),
        ),
      if (_search.isSlow)
        message([
          Spinner(
            size: geometry.spinnerSize,
            stroke: geometry.spinnerStroke,
            color: mono.color.fgStrong,
            delayed: false,
          ),
          Expanded(child: DirectedText(_loading(words), style: text)),
        ]),
      if (_search.hasFailed)
        message([
          Expanded(
            child: DirectedText(_error(words), style: text.copyWith(color: mono.color.dangerText)),
          ),
          // Enter in the text does the same, thus Tab does not stop here.
          ExcludeFocus(
            child: MonoButton(
              size: MonoButtonSize.sm,
              onPressed: _search.retry,
              child: Text(widget.messages.retry ?? words.comboboxRetry),
            ),
          ),
        ]),
      if (advice != null) message([Expanded(child: DirectedText(advice, style: text))]),
    ];
    // The keyboard is above the panel of a full-screen search.
    final covered = widget.fills ? BottomEdge.of(context) : 0.0;
    if (covered > _covered) WidgetsBinding.instance.addPostFrameCallback((_) => _keepActive());
    _covered = covered;
    // A press on the panel is not a press out of the text.
    return TextFieldTapRegion(
      child: LayoutBuilder(
        builder: (context, space) => Column(
          mainAxisSize: widget.fills ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // In a low window with a large text, the rows scroll, and the list keeps half of the height.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: hasList ? math.max(0, space.maxHeight - covered) / 2 : space.maxHeight,
              ),
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.only(bottom: hasList ? 0 : covered),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
              ),
            ),
            if (hasList)
              Flexible(fit: widget.fills ? FlexFit.tight : FlexFit.loose, child: _list(context, space.maxHeight)),
          ],
        ),
      ),
    );
  }

  /// The item at which the list starts, so that the item [active] is near the center of a view of [height].
  int _startFor(int? active, int count, double height) {
    // No item is lower than a row, thus a view has at most this number of items.
    final row = math.max(ComboboxGeometry(context.mono).optionMinHeight, context.mono.size.targetMin);
    // After the start, the items fill the view, also when the phone turns.
    final last = math.max(0, count - (MediaQuery.sizeOf(context).longestSide / row).ceil() - 1);
    return math.min(_start ?? math.max(0, (active ?? 0) - height ~/ row ~/ 2), last);
  }

  Widget _list(BuildContext context, double height) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    final groups = _search.groups;
    final hasPath = _search.found.any((one) => one.option.path != null);
    final items = <Widget Function(BuildContext context)>[];
    int? activeItem;
    var index = 0;
    for (final (:label, :options) in groups) {
      if (label != null && options.isNotEmpty) items.add((context) => _groupName(context, label));
      for (final one in options) {
        final at = index++;
        if (at == _search.list.active) activeItem = items.length;
        items.add((context) => _row(context, at, one));
      }
    }
    _rows.removeWhere((key, _) => key >= index);
    final rows = hasPath ? geometry.listPathOptionsHeight : geometry.listOptionsHeight;
    final start = _start = widget.fills ? _startFor(activeItem, items.length, height) : 0;
    final padding = EdgeInsets.all(geometry.listPadding)
        .copyWith(bottom: geometry.listPadding + (widget.fills ? BottomEdge.of(context) : 0));
    final list = Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      label: widget.label,
      child: CustomScrollView(
        controller: _scroll,
        shrinkWrap: !widget.fills,
        keyboardDismissBehavior: widget.fills
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : ScrollViewKeyboardDismissBehavior.manual,
        semanticChildCount: items.length,
        center: start > 0 ? _startKey : null,
        slivers: [
          // The items before the start, from the nearest one.
          if (start > 0)
            SliverPadding(
              padding: padding.copyWith(bottom: 0),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => items[start - 1 - index](context),
                  childCount: start,
                  semanticIndexCallback: (_, index) => start - 1 - index,
                ),
              ),
            ),
          SliverPadding(
            key: _startKey,
            padding: start > 0 ? padding.copyWith(top: 0) : padding,
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => items[start + index](context),
                childCount: items.length - start,
                semanticIndexOffset: start,
              ),
            ),
          ),
        ],
      ),
    );
    if (widget.isInPage) return MouseRegion(onExit: (_) => _leave(), child: list);
    if (widget.fills) return list;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(rows, geometry.listTargetHeight) + 2 * geometry.listPadding),
      child: list,
    );
  }

  Widget _groupName(BuildContext context, String label) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        geometry.headerPaddingInline,
        geometry.headerPaddingTop,
        geometry.headerPaddingInline,
        geometry.headerPaddingBottom,
      ),
      child: Semantics(
        header: true,
        // The title of a surface has the level 2.
        headingLevel: 3,
        child: DirectedText(
          label,
          style: textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted, tabular: true),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int index, FoundOption<T> one) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    final option = one.option;
    final isActive = _search.list.active == index;
    final isSelected = widget.isSelected(option.value);
    final mark = widget.markOf?.call(option);
    return OptionRow(
      key: _rows.putIfAbsent(index, GlobalKey.new),
      source: widget.source,
      label: voiced(_spoken(option), part: option.label, locale: option.locale),
      hint: option.enabled ? null : option.disabledReason,
      isActive: isActive,
      isSelected: isSelected,
      onPressed: option.enabled && widget.enabled ? () => widget.onChosen(option) : null,
      onPointed: widget.enabled ? () => _point(index) : null,
      radius: mono.radius.md,
      border: Border.all(color: mono.color.lineStrong),
      minHeight: math.max(
        option.path == null ? geometry.optionMinHeight : geometry.optionPathMinHeight,
        mono.size.targetMin,
      ),
      padding: EdgeInsets.symmetric(horizontal: geometry.optionPaddingInline, vertical: geometry.optionPaddingBlock),
      child: Row(
        spacing: geometry.optionGap,
        children: [
          ?mark,
          Expanded(
            child: _OptionText(option: option, marks: one.marks, isActive: isActive),
          ),
          if (isSelected && mark == null) MonoIcon(MonoIcons.check, color: mono.color.accentText),
        ],
      ),
    );
  }
}

class _OptionText extends StatelessWidget {
  const _OptionText({required this.option, required this.marks, required this.isActive});

  final MonoComboboxOption<Object> option;
  final List<TextRange> marks;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = ComboboxGeometry(mono);
    // On the selected fill, the muted text color has a contrast of less than 4.5 to 1.
    final muted = isActive ? mono.color.fg2 : mono.color.fgMuted;
    final MonoComboboxOption(:label, :locale, :path, :detail, :enabled, :disabledReason) = option;
    final style = textStyleOf(context, MonoTextSize.body, color: enabled ? null : mono.color.fg2, locale: locale);
    final layout = Directionality.of(context);
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(children: _parts(context, style)),
          style: style,
          locale: locale,
          textDirection: directionOf(label, layout),
          textAlign: sideOf(TextAlign.start, layout),
        ),
        if (path != null) DirectedText(path, style: textStyleOf(context, MonoTextSize.caption, color: muted)),
      ],
    );
    final end = [
      if (detail != null)
        DirectedText(detail, style: textStyleOf(context, MonoTextSize.small, color: muted, tabular: true)),
      if (!enabled)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: geometry.lockGap,
          children: [
            MonoIcon(MonoIcons.lock, size: geometry.lockIcon, color: mono.color.warningText),
            if (disabledReason != null)
              Flexible(
                child: DirectedText(
                  disabledReason,
                  style: textStyleOf(context, MonoTextSize.caption, color: mono.color.warningText),
                ),
              ),
          ],
        ),
    ];
    if (end.isEmpty) return text;
    return FitRow(
      text: text,
      gap: geometry.optionGap,
      minTextWidth: 6 * style.fontSize!,
      end: Wrap(spacing: geometry.optionGap, crossAxisAlignment: WrapCrossAlignment.center, children: end),
    );
  }

  /// The parts of the name. The parts that match have the bold weight and the strong color, and no other color.
  List<TextSpan> _parts(BuildContext context, TextStyle style) {
    final mono = context.mono;
    final name = option.label;
    final hit = partStyleOf(context, TextStyle(fontWeight: mono.fontWeight.bold, color: mono.color.fgStrong));
    var from = 0;
    return [
      for (final TextRange(:start, :end) in marks) ...[
        if (start > from) TextSpan(text: name.substring(from, start)),
        TextSpan(text: name.substring(start, from = end), style: hit),
      ],
      if (from < name.length) TextSpan(text: name.substring(from)),
    ];
  }
}
