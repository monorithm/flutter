import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Tells [message] to the screen reader one time, with no move of the focus.
///
/// The nearest [AnnouncerHost] tells it: the app, or the modal surface that is open. [assertive] stops the message that the
/// screen reader reads now. Use it only for an error that stops the task of the user.
///
/// A component can call it while it builds, for example in `didUpdateWidget`. A [context] that is not in the tree does
/// nothing.
void announce(BuildContext context, String message, {bool assertive = false}) {
  if (message.isEmpty || !context.mounted) return;
  context.findAncestorStateOfType<AnnouncerHostState>()?.say(message, assertive: assertive);
}

/// The live region of a part of the screen. `MonoApp` has one, and each modal surface has its own one.
class AnnouncerHost extends StatefulWidget {
  /// Adds a live region to [child].
  const AnnouncerHost({super.key, required this.child});

  /// The content.
  final Widget child;

  @override
  State<AnnouncerHost> createState() => AnnouncerHostState();
}

/// The state of an [AnnouncerHost]. It keeps a queue of three messages.
class AnnouncerHostState extends State<AnnouncerHost> {
  static const int _limit = 3;
  static const Duration _hold = Duration(milliseconds: 1000); // ignore-rule: a time for a screen reader, not a motion

  final List<String> _queue = [];
  String _message = '';
  Timer? _timer;

  /// Adds a message to the queue. A message that is in the queue, or that the region tells now, does not come again.
  void say(String message, {bool assertive = false}) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      // The region cannot change during a build.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) say(message, assertive: assertive);
      });
      return;
    }
    if (assertive && MediaQuery.supportsAnnounceOf(context)) {
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          message,
          Directionality.of(context),
          assertiveness: Assertiveness.assertive,
        ),
      );
      return;
    }
    if (message == _message || _queue.contains(message)) return;
    if (assertive) _queue.clear();
    _queue.add(message);
    if (_queue.length > _limit) _queue.removeAt(0);
    if (_timer == null || assertive) _next();
  }

  void _next() {
    _timer?.cancel();
    _timer = null;
    if (!mounted) return;
    // A live region speaks when its label changes. Thus it becomes empty after each message.
    setState(() => _message = _queue.isEmpty ? '' : _queue.removeAt(0));
    if (_message.isNotEmpty) _timer = Timer(_hold, _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      // A node with no size is not in the semantics tree, thus the region has one pixel.
      Positioned(
        width: 1,
        height: 1,
        child: IgnorePointer(
          child: Semantics(container: true, liveRegion: true, label: _message, child: const SizedBox.expand()),
        ),
      ),
    ],
  );
}
