import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/tip_layer.dart';
import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/key_sign.dart';
import '../../base/lazy_rows.dart';
import '../../base/press_keys.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/spoken.dart';
import '../../base/text_entry.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'command.dart';
import 'command_row.dart';
import 'command_search.dart';

/// The content of the command menu: the input, the commands, and the footer.
class CommandPanel extends StatefulWidget {
  /// Shows [groups].
  const CommandPanel({
    super.key,
    required this.groups,
    this.onSearch,
    this.placeholder,
    required this.focusNode,
    required this.fills,
    required this.onRun,
    required this.onClose,
  });

  /// The commands.
  final List<MonoCommandGroup> groups;

  /// Gets the commands from a server.
  final MonoCommandSearch? onSearch;

  /// The name of the input, and the text in the empty input.
  final String? placeholder;

  /// The focus of the input.
  final FocusNode focusNode;

  /// True: the menu fills the window.
  final bool fills;

  /// Does a command.
  final ValueChanged<MonoCommand> onRun;

  /// Closes the menu.
  final VoidCallback onClose;

  @override
  State<CommandPanel> createState() => _CommandPanelState();
}

class _CommandPanelState extends State<CommandPanel> {
  final TextEditingController _text = TextEditingController();
  final LazyRows _rows = LazyRows();
  late final CommandSearch _search = CommandSearch(context.mono.duration);
  bool _isPointing = false;
  bool _isKey = false;

  /// True: the list keeps the active command in view. False after the user scrolled it, or pointed at a command.
  bool _follows = true;
  Timer? _settled;

  /// The facts of the last message, or of the next one while [_settled] waits.
  Object? _told;
  String _shownQuery = '';
  late List<String> _shownIds;

  bool _hasStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasStarted) return;
    _hasStarted = true;
    _search
      ..setSource(widget.groups, widget.onSearch)
      ..addListener(_onSearch)
      ..list.addListener(_onActive);
    _shownIds = _search.ids;
  }

  @override
  void didUpdateWidget(CommandPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _search.setSource(widget.groups, widget.onSearch);
      // The height can be different, for example above an on-screen keyboard.
      if (_follows) _showActive();
    });
  }

  @override
  void dispose() {
    _settled?.cancel();
    _search.dispose();
    _rows.dispose();
    _text.dispose();
    super.dispose();
  }

  void _onSearch() {
    setState(() {});
    final CommandSearch(:query, :ids) = _search;
    final isNewQuery = query != _shownQuery;
    if (isNewQuery && _rows.scroll.hasClients) _rows.scroll.jumpTo(0);
    if (isNewQuery || !listEquals(ids, _shownIds)) _showActive();
    _shownQuery = query;
    _shownIds = ids;
    _tell();
  }

  void _onActive() {
    if (!mounted) return;
    setState(() {});
    // The list does not move below a mouse.
    if (!_isPointing) _showActive();
    final active = _search.active;
    // The focus is in the input, thus a screen reader does not read the command by itself.
    if (_isKey && active != null) announce(context, spokenCommand(context, active));
    // The user knows the command after a move, thus no other message tells it.
    if (_isKey || _isPointing) _told = _facts;
  }

  void _showActive() {
    _follows = true;
    final active = _search.list.active;
    if (active == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rows.show(active, margin: CommandMenuGeometry(context.mono).listPadding);
    });
  }

  /// The facts that a message tells. While the search is slow, a new query does not change them.
  Object get _facts => _search.isSlow
      ? 'slow'
      : (_search.query, _search.isPending, _search.hasFailed, _search.commands.length, _search.active?.id);

  /// Tells the number of results and the active command after the user stops typing. A new build of the app with the same
  /// facts tells nothing, and it does not start the wait again.
  void _tell() {
    final facts = _facts;
    if (facts == _told) return;
    _told = facts;
    _settled?.cancel();
    _settled = Timer(_search.times.searchWait, () {
      if (!mounted) return;
      final words = MonoLocalizations.of(context);
      final count = _search.commands.length;
      final active = _search.active;
      final state = _search.hasFailed
          ? words.commandMenuError
          : _search.isSlow
          ? words.commandMenuLoading
          : _search.isPending || _search.query.isEmpty
          ? null
          : _search.isEmpty
          ? words.commandMenuEmpty(_search.query)
          : joinSpoken(context, [
              words.commandMenuCount(MonoFormats.of(context).number(count), count),
              if (active != null) spokenCommand(context, active),
            ]);
      if (state != null) announce(context, state);
    });
  }

  /// The keys that an input method uses for a composition, and that have a different use in the menu.
  static final Set<LogicalKeyboardKey> _keysOfMethod = {
    ...pressKeysInText,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.pageUp,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final composing = _text.value.composing;
    if (composing.isValid && !composing.isCollapsed) {
      // The key is for the input method. The route of the menu does not get it, else Escape closes the menu, and the text is
      // lost. This was not tried on a real computer with an input method.
      return _keysOfMethod.contains(event.logicalKey) ? KeyEventResult.skipRemainingHandlers : KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        if (event is KeyDownEvent) widget.onClose();
        return KeyEventResult.handled;
      case final key when pressKeysInText.contains(key):
        if (event is KeyDownEvent) _runActive();
        return KeyEventResult.handled;
      default:
        _isKey = true;
        final result = _search.list.onKey(event, homeAndEnd: false);
        _isKey = false;
        return result;
    }
  }

  void _runActive() {
    if (_search.hasFailed) return _search.retry();
    final active = _search.active;
    if (active != null && !_search.isStale) widget.onRun(active);
  }

  void _point(int index) {
    _follows = false;
    _isPointing = true;
    _search.list.active = index;
    _isPointing = false;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: RendererBinding.instance.mouseTracker,
    builder: (context, _) {
      // A mouse can come and go while the menu is open.
      final hasHints = !widget.fills && (TipLayer.maybeOf(context)?.hasHover ?? false) && _isWide(context);
      return TextFieldTapRegion(
        child: Column(
          mainAxisSize: widget.fills ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, hasHints: hasHints),
            ..._content(context),
            if (hasHints) const _Footer(),
          ],
        ),
      );
    },
  );

  static bool _isWide(BuildContext context) => MonoWindow.of(context).layout != MonoLayout.phone;

  Widget _header(BuildContext context, {required bool hasHints}) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final name = widget.placeholder ?? MonoLocalizations.of(context).commandMenuSearch;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: mono.color.lineSubtle)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: geometry.inputHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: geometry.inputPadding),
          child: Row(
            spacing: geometry.inputGap,
            children: [
              SizedBox.square(
                dimension: geometry.inputIcon,
                child: Center(
                  child: _search.isSlow
                      ? Spinner(
                          size: mono.size.icon,
                          stroke: geometry.spinnerStroke,
                          color: mono.color.fgStrong,
                          delayed: false,
                        )
                      : ExcludeSemantics(
                          child: MonoIcon(MonoIcons.search, size: geometry.inputIcon, color: mono.color.fgMuted),
                        ),
                ),
              ),
              Expanded(
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  includeSemantics: false,
                  onKeyEvent: _onKey,
                  child: SpokenEntry(
                    label: name,
                    enabled: true,
                    onTap: widget.focusNode.requestFocus,
                    onFocus: widget.focusNode.requestFocus,
                    child: TextEntry(
                      controller: _text,
                      focusNode: widget.focusNode,
                      placeholder: name,
                      style: textStyleOf(context, MonoTextSize.commandInput),
                      inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.go,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: _search.type,
                      onEditingComplete: _runActive,
                    ),
                  ),
                ),
              ),
              _CloseButton(showsKey: hasHints, onPressed: widget.onClose),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final words = MonoLocalizations.of(context);
    final text = textStyleOf(context, MonoTextSize.body, color: mono.color.fg2);
    Widget message(String value, {Widget? action}) => Flexible(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(geometry.emptyPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: mono.space.x3,
          children: [
            DirectedText(value, style: text, align: TextAlign.center),
            ?action,
          ],
        ),
      ),
    );
    if (_search.hasFailed) {
      return [
        message(
          words.commandMenuError,
          // Enter in the input does the same, thus Tab does not stop here.
          action: ExcludeFocus(
            child: MonoButton(
              size: MonoButtonSize.sm,
              variant: MonoButtonVariant.secondary,
              onPressed: _search.retry,
              child: Text(words.commandMenuRetry),
            ),
          ),
        ),
      ];
    }
    if (_search.isEmpty) return [message(words.commandMenuEmpty(_search.query))];
    if (_search.commands.isEmpty) return [if (_search.isSlow) message(words.commandMenuLoading)];
    return [Flexible(fit: widget.fills ? FlexFit.tight : FlexFit.loose, child: _list(context))];
  }

  Widget _list(BuildContext context) {
    final geometry = CommandMenuGeometry(context.mono);
    final items = <WidgetBuilder>[];
    var count = 0;
    for (final (index, group) in _search.found.indexed) {
      items.add((context) => CommandGroupName(group.label, isFirst: index == 0));
      for (final (:command, :marks) in group.commands) {
        final at = count++;
        items.add(
          (context) => CommandRow(
            key: _rows.keyOf(at),
            command: command,
            marks: marks,
            isActive: _search.list.active == at,
            showsKeyWithDetail: _isWide(context),
            onPressed: () => widget.onRun(command),
            onPointed: () => _point(at),
          ),
        );
      }
    }
    _rows.setCount(count);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      label: MonoLocalizations.of(context).commandMenuLabel,
      child: NotificationListener<UserScrollNotification>(
        onNotification: (notification) {
          if (notification.direction != ScrollDirection.idle) _follows = false;
          return false;
        },
        child: ListView.builder(
          controller: _rows.scroll,
          shrinkWrap: !widget.fills,
          padding: EdgeInsets.all(geometry.listPadding)
              .copyWith(bottom: geometry.listPadding + (widget.fills ? MediaQuery.paddingOf(context).bottom : 0)),
          itemCount: items.length,
          itemBuilder: (context, index) => items[index](context),
        ),
      ),
    );
  }
}

/// The button that closes the menu: the key cap of Escape with a mouse, else an icon.
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.showsKey, required this.onPressed});

  final bool showsKey;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final words = MonoLocalizations.of(context);
    final side = mono.size.controlMd;
    final button = Pressable(
      source: 'command-menu',
      // The name also has the text that shows, thus a user of speech input can say it.
      label: showsKey
          ? joinSpoken(context, [words.commandMenuClose, words.commandMenuEscapeKey])
          : words.commandMenuClose,
      tip: showsKey ? null : words.commandMenuClose,
      moment: null,
      focusOnPress: false,
      onPressed: onPressed,
      builder: (context, state) => FocusRing(
        show: state.focused,
        radius: geometry.keyRadius,
        child: showsKey
            ? KeySign([words.commandMenuEscapeKey])
            : SizedBox.square(
                dimension: side,
                child: Center(
                  child: MonoIcon(
                    MonoIcons.close,
                    color: state.hovered || state.pressed ? mono.color.fgStrong : mono.color.fg2,
                  ),
                ),
              ),
      ),
    );
    if (showsKey) return button;
    // The icon, and not the edge of its target, aligns with the padding of the row.
    final inset = (side - mono.size.icon) / 2;
    return Transform.translate(
      offset: Offset(Directionality.of(context) == TextDirection.ltr ? inset : -inset, 0),
      child: button,
    );
  }
}

/// The keys of the menu. It is for the eyes: a screen reader has its own keys for a list.
class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = CommandMenuGeometry(mono);
    final words = MonoLocalizations.of(context);
    final style = textStyleOf(context, MonoTextSize.caption, color: mono.color.fgMuted);
    Widget hint(List<String> keys, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: geometry.keyGap,
      children: [
        for (final key in keys) KeySign([key]),
        Flexible(child: Text(text, style: style)),
      ],
    );
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: mono.color.lineSubtle)),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: geometry.footerPaddingInline,
            vertical: geometry.footerPaddingBlock,
          ),
          child: Wrap(
            spacing: geometry.footerGap,
            runSpacing: geometry.keyGap,
            children: [
              hint(const ['\u2191', '\u2193'], words.commandMenuMove),
              hint([words.commandMenuEnterKey], words.commandMenuOpen),
            ],
          ),
        ),
      ),
    );
  }
}
