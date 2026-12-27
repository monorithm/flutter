import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/focus_ring.dart';
import '../../base/motion.dart';
import '../../base/press_scale.dart';
import '../../base/pressable.dart';
import '../../base/skeleton.dart';
import '../../base/spoken.dart';
import '../../base/tab_order.dart';
import '../../base/text_style.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../chart/chart.dart' show MonoChart;
import 'card_parts.dart';
import 'card_scope.dart';

export 'card_grid.dart';
export 'card_parts.dart' hide titleOf;

/// The padding of a card.
enum MonoCardSize {
  /// 16 px.
  md,

  /// 20 px.
  lg,
}

enum _CardAction { none, link, button }

/// A surface with the content of one item.
///
/// The parts are [MonoCardMedia], [MonoCardHeader], [MonoCardStat], [MonoCardBody], [MonoCardChart], and [MonoCardFooter].
/// Give them directly as the [children].
///
/// ```dart
/// MonoCard.link(
///   onPressed: () => openItem(item),
///   children: [
///     MonoCardMedia(counter: 'Photo 1 of 4', child: Image(image: item.photo)),
///     MonoCardHeader(title: item.name, headingLevel: 3),
///     MonoCardBody(child: MonoText(item.price, tabular: true)),
///   ],
/// )
/// ```
///
/// A `MonoChart` goes directly into a card. It has its own title, its info icon, and its legend, thus the card has no
/// [MonoCardHeader]. As the last part of a card, a chart gets the free height, for example next to a higher card in a
/// [MonoCardGrid].
///
/// Give `flush: true` to a `MonoList` or a `MonoDocumentList` in a card. The content of its rows is then in line with the
/// [MonoCardHeader].
class MonoCard extends StatefulWidget {
  /// A card that is not a control.
  const MonoCard({
    super.key,
    this.size = MonoCardSize.md,
    this.loading = false,
    this.loadingLabel,
    required this.children,
  }) : _action = _CardAction.none,
       onPressed = null,
       disabledReason = null,
       semanticLabel = null,
       focusNode = null,
       autofocus = false;

  /// A card that opens a page. The full card is one link, and its name is its title. A null [onPressed] disables it.
  const MonoCard.link({
    super.key,
    required this.onPressed,
    this.size = MonoCardSize.md,
    this.disabledReason,
    this.loading = false,
    this.loadingLabel,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    required this.children,
  }) : _action = _CardAction.link;

  /// A card that starts an action on the same screen. The full card is one button, and its name is its title. A null
  /// [onPressed] disables it.
  const MonoCard.button({
    super.key,
    required this.onPressed,
    this.size = MonoCardSize.md,
    this.disabledReason,
    this.loading = false,
    this.loadingLabel,
    this.semanticLabel,
    this.focusNode,
    this.autofocus = false,
    required this.children,
  }) : _action = _CardAction.button;

  final _CardAction _action;

  /// The action. The moment press comes first. A press on a control in the card starts only the action of that control.
  final VoidCallback? onPressed;

  /// The padding.
  final MonoCardSize size;

  /// The cause of the disabled state, for a screen reader. Also show the cause on the screen.
  final String? disabledReason;

  /// True shows a skeleton with the layout of the parts. The size of the card does not change.
  final bool loading;

  /// The status of a load of more than 5 seconds. Null gives the default "Loading", and an empty text gives no status.
  ///
  /// For more than one card, put one skeleton around the group. The skeleton has the status, and the cards show none.
  final String? loadingLabel;

  /// The name for a screen reader. The default is the title of the [MonoCardHeader] or the label of the [MonoCardStat].
  final String? semanticLabel;

  /// The focus of the card.
  final FocusNode? focusNode;

  /// True gives the focus to the card when it comes on the page.
  final bool autofocus;

  /// The parts, from the top to the bottom. Put a [MonoCardMedia] first.
  final List<Widget> children;

  @override
  State<MonoCard> createState() => _MonoCardState();
}

class _MonoCardState extends State<MonoCard> with SingleTickerProviderStateMixin {
  final GlobalKey _content = GlobalKey();

  /// Tab goes through the controls of this card, and then to the next card on the same line.
  final PageTabOrder _tabOrder = PageTabOrder();

  /// The time of a load. It stops on a page that does not show, thus the user does not hear about it on a different page.
  AnimationController? _clock;
  bool _isInGroup = false;

  bool get _isLong => _clock?.isCompleted ?? false;

  String get _status => widget.loadingLabel ?? MonoLocalizations.of(context).cardLoading;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isInGroup = context.findAncestorWidgetOfExactType<SkeletonRegion>() != null;
    _watch();
  }

  @override
  void didUpdateWidget(MonoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watch();
  }

  /// Starts the limit with a load, and stops it at the end of the load.
  void _watch() {
    if (!widget.loading || _isInGroup) {
      _clock?.reset();
      return;
    }
    final clock = _clock ??= AnimationController(
      vsync: this,
      duration: context.mono.duration.shimmerLimit,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_onLimit);
    if (clock.isDismissed) clock.forward();
  }

  void _onLimit(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {});
    announce(context, _status);
  }

  @override
  void dispose() {
    _clock?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isInteractive = widget._action != _CardAction.none;
    final name = widget.semanticLabel ?? widget.children.map(titleOf).nonNulls.firstOrNull;
    assert(
      !isInteractive || name != null,
      'A card with an action needs a MonoCardHeader or a MonoCardStat as a direct child, or a semanticLabel',
    );
    final content = FocusTraversalGroup(
      key: _content,
      policy: _tabOrder,
      child: CardScope(
        interactive: isInteractive,
        loading: widget.loading,
        // A `Text` that the app puts directly into the card has the same style as in a MonoCardBody.
        child: DefaultTextStyle(
          style: textStyleOf(context, MonoTextSize.body),
          child: _Sections(size: widget.size, children: widget.children),
        ),
      ),
    );
    final card = isInteractive
        ? _pressable(content, name!)
        // A screen reader reads all of this card before the next card on the same line.
        : Semantics(container: true, explicitChildNodes: true, child: _surface(content));
    return ExcludeSemantics(excluding: widget.loading, child: card);
  }

  Widget _pressable(Widget content, String name) => Pressable(
    source: 'card',
    role: widget._action == _CardAction.link ? PressRole.link : PressRole.button,
    onPressed: widget.onPressed,
    busy: widget.loading,
    target: false,
    focusNode: widget.focusNode,
    autofocus: widget.autofocus,
    hint: widget.onPressed == null ? joinSpoken(context, [widget.disabledReason]) : null,
    builder: (context, state) {
      final mono = context.mono;
      return PressScale(
        pressed: state.pressed,
        child: SmoothOpacity(
          opacity: state.enabled ? 1 : mono.opacity.disabled,
          child: FocusRing(
            show: state.ring,
            radius: mono.radius.lg,
            // The name of the card is only its title. The other texts are their own parts after it.
            child: Semantics(
              label: name,
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                child: _surface(content, strong: state.hovered || state.pressed),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _surface(Widget content, {bool strong = false}) {
    final mono = context.mono;
    final corners = BorderRadius.circular(mono.radius.lg);
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.surface, borderRadius: corners),
      child: SmoothBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: corners,
          border: Border.all(color: strong ? mono.color.lineStrong : mono.color.line, width: CardGeometry(mono).ring),
        ),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            // One card has its own shimmer. The cards of a group have the shimmer of the group.
            if (widget.loading && !_isInGroup) SkeletonRegion(label: '', child: content) else content,
            if (_isLong && _status.isNotEmpty) Positioned.fill(child: _Status(_status, size: widget.size)),
          ],
        ),
      ),
    );
  }
}

double _paddingOf(MonoTokens mono, MonoCardSize size) => switch (size) {
  MonoCardSize.md => mono.space.x4,
  MonoCardSize.lg => mono.space.x5,
};

class _Sections extends StatelessWidget {
  const _Sections({required this.size, required this.children});

  final MonoCardSize size;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final padding = _paddingOf(mono, size);
    final radius = Radius.circular(mono.radius.lg);
    final last = children.length - 1;
    return _Parts(
      lastFills: children.isNotEmpty && (children.last is MonoCardChart || children.last is MonoChart),
      children: [
        for (final (index, child) in children.indexed)
          if (child is MonoCardMedia)
            Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : mono.space.x6),
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? radius : Radius.zero,
                  bottom: index == last ? radius : Radius.zero,
                ),
                child: child,
              ),
            )
          else
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                padding,
                index == 0 ? padding : mono.space.x6,
                padding,
                index == last ? padding : 0,
              ),
              child: child,
            ),
      ],
    );
  }
}

/// A column whose last part gets the free height, when [lastFills] is true.
class _Parts extends Column {
  const _Parts({required this.lastFills, required super.children})
    : super(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch);

  final bool lastFills;

  @override
  _RenderParts createRenderObject(BuildContext context) =>
      _RenderParts(textDirection: getEffectiveTextDirection(context), lastFills: lastFills);

  @override
  void updateRenderObject(BuildContext context, _RenderParts renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.lastFills = lastFills;
  }
}

class _RenderParts extends RenderFlex {
  _RenderParts({required super.textDirection, required this._lastFills})
    : super(direction: Axis.vertical, mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch);

  bool _lastFills;

  set lastFills(bool value) {
    if (value == _lastFills) return;
    _lastFills = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    final last = lastChild;
    if (!_lastFills || last == null) return;
    final top = (last.parentData! as FlexParentData).offset.dy;
    if (size.height <= top + last.size.height) return;
    last.layout(
      BoxConstraints.tightFor(width: size.width).copyWith(minHeight: size.height - top),
      parentUsesSize: true,
    );
    size = constraints.constrain(Size(size.width, top + last.size.height));
  }
}

/// The status of a long load, above the shapes.
class _Status extends StatelessWidget {
  const _Status(this.text, {required this.size});

  final String text;
  final MonoCardSize size;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return IgnorePointer(
      child: Padding(
        padding: EdgeInsets.all(_paddingOf(mono, size)),
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(color: mono.color.surface, borderRadius: BorderRadius.circular(mono.radius.sm)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: mono.space.x2, vertical: mono.space.x1),
              child: DirectedText(
                text,
                align: TextAlign.center,
                style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
