import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import 'anchored_surface.dart';
import 'controlled_route.dart';
import 'modal_surface.dart';

/// Opens a surface that fills the window, for a control on a phone, for example a list or a search.
///
/// - The surface fades in for 150 ms and out for 100 ms. It has no other motion.
/// - Back, Escape, and the controller close it. The surface has its own close button, because a phone can have no Back.
/// - The content is in the safe area on each side. The fill goes to the edges of the window.
/// - The focus goes into the surface, and back to the control that had it.
/// - A press that starts in the first 300 ms does nothing. Thus the second press of a quick double press on the control does not
///   select the item that is at the same place.
class ControlledScreen extends StatefulWidget {
  /// Opens a surface for [child].
  const ControlledScreen({
    super.key,
    required this.controller,
    required this.source,
    required this.label,
    required this.builder,
    this.initialFocusNode,
    this.surfaceFocusNode,
    required this.child,
  });

  /// Opens and closes the surface. The surface also closes the controller.
  final MonoOverlayController controller;

  /// The id of the contract, for the moments.
  final String source;

  /// The name of the surface for a screen reader.
  final String label;

  /// Builds the content. It follows a change of the widget while the surface is open.
  final WidgetBuilder builder;

  /// The control that gets the focus at the open.
  final FocusNode? initialFocusNode;

  /// The focus of the surface itself, if no control gets it at the open.
  final FocusNode? surfaceFocusNode;

  /// The control.
  final Widget child;

  @override
  State<ControlledScreen> createState() => _ControlledScreenState();
}

class _ControlledScreenState extends State<ControlledScreen> {
  @override
  Widget build(BuildContext context) => ControlledRoute(
    controller: widget.controller,
    route: (context, navigator, changes) {
      final mono = context.mono;
      return modalSurfaceRoute<void>(
        context: context,
        navigator: navigator,
        source: widget.source,
        hasScrim: false,
        initialFocusNode: widget.initialFocusNode ?? widget.surfaceFocusNode,
        motion: ModalMotion(
          enter: mono.duration.fast,
          exit: mono.duration.press,
          enterCurve: mono.easing.easeOut,
          exitCurve: mono.easing.easeIn,
        ),
        builder: (context, animation) => FadeTransition(
          opacity: animation,
          child: _PressRest(
            child: Builder(
              builder: (context) => ColoredBox(
                color: context.mono.color.bg,
                child: SafeArea(
                  child: ListenableBuilder(
                    listenable: changes,
                    builder: (context, _) => SpokenDialog(
                      label: widget.label,
                      focusNode: widget.surfaceFocusNode,
                      child: Builder(builder: widget.builder),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    child: widget.child,
  );
}

/// The semantics of a surface: a dialog with a name.
class SpokenDialog extends StatelessWidget {
  /// Gives the name [label] to the surface with [child].
  const SpokenDialog({super.key, required this.label, this.focusNode, required this.child});

  /// The name of the surface.
  final String label;

  /// The focus of the surface itself, if no control gets it at the open. A screen reader then reads the name. Without it, no node
  /// of the semantics has the focus, and Flutter on the web then gives the focus to the first control.
  final FocusNode? focusNode;

  /// The content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final node = focusNode;
    if (node == null) return _dialog(child);
    return Focus(
      focusNode: node,
      includeSemantics: false,
      child: ListenableBuilder(listenable: node, builder: (context, child) => _dialog(child!), child: child),
    );
  }

  Widget _dialog(Widget child) => Semantics(
    container: true,
    explicitChildNodes: true,
    scopesRoute: true,
    namesRoute: true,
    role: SemanticsRole.dialog,
    label: label,
    focusable: focusNode == null ? null : true,
    focused: focusNode?.hasPrimaryFocus,
    onFocus: defaultTargetPlatform == TargetPlatform.iOS ? null : focusNode?.requestFocus,
    child: child,
  );
}

/// Takes each press that starts in the time of a double press after the start. A press that started before it goes on.
class _PressRest extends StatefulWidget {
  const _PressRest({required this.child});

  final Widget child;

  @override
  State<_PressRest> createState() => _PressRestState();
}

class _PressRestState extends State<_PressRest> with SingleTickerProviderStateMixin {
  // An animation and not a timer: a test that waits for the end of the motion then also waits for the end of this time.
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: kDoubleTapTimeout,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _time
      ..addStatusListener((_) => setState(() {}))
      ..forward();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(absorbing: !_time.isCompleted, child: widget.child);
}
