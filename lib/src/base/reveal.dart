import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// A height that opens and closes. With reduced motion, the height changes at once and the content fades.
///
/// The closed content is not in the tree, unless [keepsContent] is true. Then it keeps its state, but it has no focus, no
/// semantics, and no tickers.
class Reveal extends StatefulWidget {
  /// Shows [child] while [open] is true.
  const Reveal({
    super.key,
    required this.open,
    this.keepsContent = false,
    this.duration,
    this.onMove,
    this.onOpen,
    required this.child,
  });

  /// The state.
  final bool open;

  /// True keeps the state of the content while it is closed.
  final bool keepsContent;

  /// The time of the motion. Null takes the time from the height of the content. Zero changes at once, with no fade.
  final Duration? duration;

  /// Tells how much the height changes in the next layout. The call comes before this layout, thus the parent can scroll the
  /// page in the same frame. With [Duration.zero] it comes during a build.
  final ValueChanged<double>? onMove;

  /// Opens the part. [openAround] calls it, for example when a form goes to a field in the closed content.
  final VoidCallback? onOpen;

  /// The content.
  final Widget child;

  /// Opens each closed part around [context], also a [ClosedPart]. True when there was one: its content can get the focus after
  /// the next frame.
  static bool openAround(BuildContext context) {
    var wasClosed = false;
    context.visitAncestorElements((element) {
      if (element.widget case Reveal(open: false, :final onOpen?) || ClosedPart(:final onOpen?)) {
        wasClosed = true;
        onOpen();
      }
      return true;
    });
    return wasClosed;
  }

  @override
  State<Reveal> createState() => _RevealState();
}

/// A part of the page that a different part hides, for example the panel of a tab. [Reveal.openAround] opens it.
class ClosedPart extends StatelessWidget {
  /// Makes the part.
  const ClosedPart({super.key, required this.onOpen, required this.child});

  /// Shows the part. Null while it shows.
  final VoidCallback? onOpen;

  /// The content.
  final Widget child;

  /// True in a part that closes or that is closed, also in a [Reveal]. A `Visibility` tells it only after the motion.
  static bool isAround(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ClosedScope>()?.isClosed ?? false;

  @override
  Widget build(BuildContext context) => _ClosedScope(isClosed: onOpen != null || isAround(context), child: child);
}

/// The content of an open surface above the page, for example of a popover. The page can hide the trigger, and the content shows:
/// it is visible, and its time runs.
class SurfaceContent extends StatelessWidget {
  /// Goes around the content.
  const SurfaceContent({super.key, required this.child});

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) => _ClosedScope(
    isClosed: false,
    child: _Visible(child: _Time(child: child)),
  );
}

/// The content is visible, also when a `Visibility` around the trigger hides it.
class _Visible extends Visibility {
  const _Visible({required super.child});

  @override
  StatelessElement createElement() => _VisibleElement(this);
}

class _VisibleElement extends StatelessElement {
  _VisibleElement(super.widget);

  /// `Visibility.of` looks for the next `Visibility` around this one, and it finds none.
  @override
  InheritedElement? getElementForInheritedWidgetOfExactType<T extends InheritedWidget>() => null;
}

/// The time of the content runs, also when a `TickerMode` around the trigger stops it.
class _Time extends TickerMode {
  const _Time({required super.child}) : super(enabled: true);

  @override
  StatefulElement createElement() => _TimeElement(this);
}

class _TimeElement extends StatefulElement {
  _TimeElement(super.widget);

  /// A `TickerMode` looks for the next one around it, and it finds none.
  @override
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>({Object? aspect}) => null;
}

/// True when a part of the page hides the widget of [context], also from the start of the motion of a part that closes.
bool isInHiddenPart(BuildContext context) => ClosedPart.isAround(context) || !Visibility.of(context);

class _ClosedScope extends InheritedWidget {
  const _ClosedScope({required this.isClosed, required super.child});

  final bool isClosed;

  @override
  bool updateShouldNotify(_ClosedScope oldWidget) => isClosed != oldWidget.isClosed;
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    animationBehavior: AnimationBehavior.preserve,
  );
  final GlobalKey _content = GlobalKey();

  /// The part of the height in the last layout.
  double _part = 0;

  double get _height {
    final box = _content.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0;
  }

  @override
  void initState() {
    super.initState();
    _part = _controller.value;
    _controller
      ..addListener(_tell)
      ..addStatusListener((_) => setState(() {}));
  }

  void _tell() {
    final part = context.mono.easing.easeInOut.transform(_controller.value);
    widget.onMove?.call((part - _part) * _height);
    _part = part;
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    if (_content.currentContext != null) return _start();
    // The time comes from the height, and the content gets its height in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  void _start() {
    final mono = context.mono;
    final time = widget.duration == Duration.zero
        ? Duration.zero
        : reducedMotionOf(context)
        ? (widget.open ? mono.timing.reducedIn : mono.timing.reducedOut)
        : widget.duration ?? travelTime(mono, _height);
    _controller
      ..duration = time
      ..reverseDuration = time;
    widget.open ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.open;
    final closed = !open && _controller.isDismissed;
    if (closed && !widget.keepsContent) return const SizedBox.shrink();
    final content = ExcludeFocus(
      excluding: !open,
      child: ExcludeSemantics(
        excluding: !open,
        child: IgnorePointer(
          ignoring: !open,
          child: _ClosedScope(
            isClosed: !open || ClosedPart.isAround(context),
            child: KeyedSubtree(key: _content, child: widget.child),
          ),
        ),
      ),
    );
    return Visibility(
      visible: !closed,
      maintainState: true,
      child: reducedMotionOf(context)
          ? FadeTransition(
              opacity: _controller,
              child: _PartOfHeight(part: 1, child: content),
            )
          : ClipRect(
              // At the end, the focus ring of a control at the edge shows fully.
              clipBehavior: _controller.isCompleted ? Clip.none : Clip.hardEdge,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) =>
                    _PartOfHeight(part: context.mono.easing.easeInOut.transform(_controller.value), child: child),
                child: content,
              ),
            ),
    );
  }
}

/// Shows the top part of the content. The content has the width that it also has without this widget: a column that stretches
/// its children also stretches it.
class _PartOfHeight extends Align {
  const _PartOfHeight({required double part, super.child})
    : super(alignment: AlignmentDirectional.topStart, heightFactor: part);

  @override
  RenderPositionedBox createRenderObject(BuildContext context) => _RenderPartOfHeight(
    alignment: alignment,
    heightFactor: heightFactor,
    textDirection: Directionality.maybeOf(context),
  );
}

class _RenderPartOfHeight extends RenderPositionedBox {
  _RenderPartOfHeight({super.alignment, super.heightFactor, super.textDirection});

  BoxConstraints _inner(BoxConstraints outer) => outer.copyWith(minHeight: 0);

  Size _sizeFor(BoxConstraints outer, Size content) => outer.constrain(
    Size(outer.hasBoundedWidth ? outer.maxWidth : content.width, content.height * (heightFactor ?? 1)),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeFor(constraints, child?.getDryLayout(_inner(constraints)) ?? Size.zero);

  @override
  void performLayout() {
    child?.layout(_inner(constraints), parentUsesSize: true);
    size = _sizeFor(constraints, child?.size ?? Size.zero);
    if (child != null) alignChild();
  }
}
