import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'motion.dart';

/// Fades from the old content to the new content when [id] changes. Nothing slides. The fade also plays with reduced motion.
///
/// The box has the size of the new content at once. The old content keeps its state while it fades out.
class CrossFade extends StatefulWidget {
  /// Shows [child], which [id] identifies.
  const CrossFade({
    super.key,
    required this.id,
    this.duration,
    this.exitDuration,
    this.exitCurve,
    this.alignment = Alignment.center,
    this.fromScale = 1,
    this.spring,
    this.fit = StackFit.loose,
    required this.child,
  });

  /// The identity of the content. A change starts the fade.
  final Object? id;

  /// The time. The default is `duration.fast`.
  final Duration? duration;

  /// The time in which this content goes out later. The default is [duration].
  final Duration? exitDuration;

  /// The curve with which this content goes out later. The default is `easing.standard`.
  final Curve? exitCurve;

  /// The place of the two contents.
  final AlignmentGeometry alignment;

  /// The scale of the new content at the start of the fade. With reduced motion, it is always 1.
  final double fromScale;

  /// The spring of the scale. Null: the scale has the time of the fade.
  final SpringDescription? spring;

  /// How the content gets the size of the box. With [StackFit.passthrough], it is as large as with no fade.
  final StackFit fit;

  /// The content.
  final Widget child;

  @override
  State<CrossFade> createState() => _CrossFadeState();
}

class _CrossFadeState extends State<CrossFade> with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final AnimationController _exit =
      AnimationController(vsync: this, value: 1, animationBehavior: AnimationBehavior.preserve)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && _old != null) setState(() => _old = null);
        });
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final Listenable _motion = Listenable.merge([_enter, _exit, _scale]);

  // The content that goes out, with its limits, its opacity, and its scale at the change.
  CrossFade? _old;
  BoxConstraints _oldLimits = const BoxConstraints();
  double _oldOpacity = 1;
  double _oldScale = 1;
  double _from = 1;
  double _fromOpacity = 0;

  double get _progress => context.mono.easing.standard.transform(_enter.value);

  double get _opacity => _fromOpacity + (1 - _fromOpacity) * _progress;

  double _scaleOf(CrossFade content) => content.spring == null ? _from + (1 - _from) * _progress : _scale.value;

  double _exitOpacityOf(CrossFade old) =>
      _oldOpacity * (1 - (old.exitCurve ?? context.mono.easing.standard).transform(_exit.value));

  @override
  void didUpdateWidget(CrossFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    if (!timeRunsAt(context)) {
      _old = null;
      _enter.value = _exit.value = _scale.value = 1;
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    // A content that had no layout until now was never on the screen, for example in a page below a different page.
    if (!box.hasSize) return;
    _oldLimits = oldWidget.fit == StackFit.loose ? box.constraints.loosen() : box.constraints;
    final duration = widget.duration ?? context.mono.duration.fast;
    // A change in the middle of a fade continues from what the user sees, also when the old content comes back.
    final (opacity, scale) = switch (_old) {
      final old? when old.id == widget.id => (_exitOpacityOf(old), _oldScale),
      _ => (0.0, widget.fromScale),
    };
    _oldOpacity = _opacity;
    _oldScale = _scaleOf(oldWidget);
    _old = oldWidget;
    _fromOpacity = opacity;
    _from = reducedMotionOf(context) ? 1 : scale;
    _enter
      ..duration = duration
      ..forward(from: 0);
    _exit
      ..duration = oldWidget.exitDuration ?? duration
      ..forward(from: 0);
    _scale.value = 1;
    if (widget.spring case final spring? when _from != 1) {
      _scale.value = _from;
      springTo(_scale, 1, spring, velocity: 0);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _exit.dispose();
    _scale.dispose();
    super.dispose();
  }

  // The two layers have the same widgets, thus a content keeps its state when it becomes the old one. The old one also
  // keeps its size, because it can be larger than the new one.
  Widget _layer(CrossFade content, {required bool isOld, required double opacity, required double scale}) => Positioned(
    key: ValueKey(content.id),
    left: isOld ? 0 : null,
    top: isOld ? 0 : null,
    right: isOld ? 0 : null,
    bottom: isOld ? 0 : null,
    child: IgnorePointer(
      ignoring: isOld,
      child: ExcludeSemantics(
        excluding: isOld,
        child: ExcludeFocus(
          excluding: isOld,
          child: HeroMode(
            enabled: !isOld,
            child: OverflowBox(
              alignment: widget.alignment,
              fit: isOld ? OverflowBoxFit.max : OverflowBoxFit.deferToChild,
              minWidth: isOld ? _oldLimits.minWidth : null,
              maxWidth: isOld ? _oldLimits.maxWidth : null,
              minHeight: isOld ? _oldLimits.minHeight : null,
              maxHeight: isOld ? _oldLimits.maxHeight : null,
              child: Opacity(
                opacity: opacity.clamp(0, 1),
                child: Transform.scale(scale: scale, child: content.child),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _motion,
    builder: (context, _) => Stack(
      alignment: widget.alignment,
      fit: widget.fit,
      children: [
        if (_old case final old?) _layer(old, isOld: true, opacity: _exitOpacityOf(old), scale: _oldScale),
        _layer(widget, isOld: false, opacity: _opacity, scale: _scaleOf(widget)),
      ],
    ),
  );
}

/// Changes a view with a fade of 150 ms, for example the view below a `MonoSegmentedControl`. Nothing slides.
///
/// The fade starts when [id] changes. The new view has its place and its height immediately. The old view fades out below
/// it, gets no press, and is not there for a screen reader.
///
/// ```dart
/// MonoCrossFade(id: period, child: SalesView(period))
/// ```
///
/// The two views are there at the same time during the fade, thus do not use the same [GlobalKey] in them.
class MonoCrossFade extends StatelessWidget {
  /// Shows [child], which [id] identifies.
  const MonoCrossFade({super.key, required this.id, required this.child});

  /// The identity of the view, for example the selected period. A change starts the fade.
  final Object id;

  /// The view.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CrossFade(id: id, alignment: AlignmentDirectional.topStart, fit: StackFit.passthrough, child: child);
}

/// The icon of a control that has more than one state, for example Play and Pause. The old icon fades out. The new icon
/// fades in and grows from 0.8. With reduced motion, the icons only fade.
class IconSwap extends StatelessWidget {
  /// Shows [icon] for the state [id].
  const IconSwap({super.key, required this.id, this.pop = false, required this.icon});

  /// The state.
  final Object? id;

  /// True only for the filled icon of Save, which grows from 0 with a spring, and goes out in a shorter time.
  final bool pop;

  /// The icon of the state.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return CrossFade(
      id: id,
      duration: reducedMotionOf(context) ? mono.duration.press : mono.duration.fast,
      exitDuration: pop ? mono.duration.press : null,
      exitCurve: pop ? mono.easing.easeIn : null,
      fromScale: pop ? 0 : mono.scale.iconIn,
      spring: pop ? mono.spring.pop : null,
      child: icon,
    );
  }
}
