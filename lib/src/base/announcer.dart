import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import 'spoken.dart';

/// Tells [message] to the screen reader one time, with no move of the focus.
///
/// The nearest [AnnouncerHost] tells it: the app, or the modal surface that is open. [assertive] stops the message that the
/// screen reader reads now. Where an app cannot do that, for example on Android, the message comes before the polite ones.
/// Use it only for an error that stops the task of the user.
///
/// Messages wait in a queue, which never loses the message of a different [source]. The default source is the component of
/// [context]. When more than three messages of one source wait, for example because the user holds an arrow key, the oldest
/// one of them goes away. A component that tells about many things, for example about each file of a list, gives the thing as
/// the source.
///
/// The first place of [part] has the voice of [locale], for example the name of an option in its own language (see [voiced]).
/// Android reads it. On iOS and on the web, Flutter gives only the text to the screen reader.
///
/// A component can call it while it builds, for example in `didUpdateWidget`. A [context] that is not in the tree does
/// nothing.
void announce(
  BuildContext context,
  String message, {
  String? part,
  Locale? locale,
  bool assertive = false,
  Object? source,
}) {
  if (message.isEmpty || !context.mounted) return;
  context.findAncestorStateOfType<AnnouncerHostState>()?.say(
    voiced(message, part: part, locale: locale),
    assertive: assertive,
    source: source ?? context,
  );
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

/// A message that waits.
typedef _Waiting = ({AttributedString message, bool assertive, Object source});

/// The state of an [AnnouncerHost]. It keeps the queue: the assertive messages, and then the polite ones.
class AnnouncerHostState extends State<AnnouncerHost> {
  /// The largest number of polite messages of one source that wait.
  static const int _limit = 3;
  static const Duration _hold = Duration(milliseconds: 1000); // ignore-rule: a time for a screen reader, not a motion

  final List<_Waiting> _queue = [];
  AttributedString _message = AttributedString('');
  Timer? _timer;

  /// Adds a message to the queue. A message that is in the queue, or that the region tells now, does not come again.
  void say(AttributedString message, {required Object source, bool assertive = false}) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      // The region cannot change during a build.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) say(message, source: source, assertive: assertive);
      });
      return;
    }
    if (assertive && MediaQuery.supportsAnnounceOf(context)) {
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          message.string,
          Directionality.of(context),
          assertiveness: Assertiveness.assertive,
        ),
      );
      return;
    }
    final text = message.string;
    bool isOwn(_Waiting waiting) => waiting.source == source;
    bool isSame(_Waiting waiting) => waiting.message.string == text;
    // The last message of a component is its state now. Thus "On" comes again after an "Off" that waits.
    _queue.removeWhere((waiting) => isOwn(waiting) && isSame(waiting) && (assertive || !waiting.assertive));
    if (text == _message.string && !_queue.any(isOwn)) return;
    if (_queue.where(isSame).firstOrNull case final same?) {
      if (same.assertive || !assertive) return;
      _queue.remove(same);
    }
    final firstPolite = _queue.indexWhere((waiting) => !waiting.assertive);
    _queue.insert(assertive && firstPolite >= 0 ? firstPolite : _queue.length, (
      message: message,
      assertive: assertive,
      source: source,
    ));
    final polite = _queue.where((waiting) => isOwn(waiting) && !waiting.assertive);
    if (polite.length > _limit) _queue.remove(polite.first);
    if (_timer == null) _next();
  }

  void _next() {
    _timer?.cancel();
    _timer = null;
    if (!mounted) return;
    // A live region speaks when its label changes. Thus it becomes empty after each message.
    setState(() => _message = _queue.isEmpty ? AttributedString('') : _queue.removeAt(0).message);
    if (_message.string.isNotEmpty) _timer = Timer(_hold, _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AttributedString(:string, :attributes) = _message;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        // A node with no size is not in the semantics tree, thus the region has one pixel.
        Positioned(
          width: 1,
          height: 1,
          child: IgnorePointer(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: attributes.isEmpty ? string : null,
              attributedLabel: attributes.isEmpty ? null : _message,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }
}
