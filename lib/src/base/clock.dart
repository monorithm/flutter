import 'dart:async';

import 'package:flutter/widgets.dart';

/// The clock of the device. A test can replace it.
@visibleForTesting
DateTime Function() deviceClock = DateTime.now;

/// The current time of the device.
DateTime deviceNow() => deviceClock();

/// Gives the current time to [builder], and again at each full minute and when the app shows again.
///
/// A timer stops while the device sleeps. Thus the time also changes when the app comes back.
class NowBuilder extends StatefulWidget {
  /// Builds with the current time of [clock], or always with [now] when the app gives it.
  const NowBuilder({super.key, this.now, this.clock, required this.builder});

  /// The time of the app, for example the time of a picture. Null reads the clock.
  final DateTime? now;

  /// Gives the current time, for example the time of a server. Null is the clock of the device.
  final DateTime Function()? clock;

  /// Builds the widget for this time.
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> {
  late final AppLifecycleListener _app = AppLifecycleListener(onShow: _again);
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _app;
    _read();
  }

  @override
  void didUpdateWidget(NowBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new list has new times. With the old clock, an event of this second is in the future.
    _read();
  }

  void _again() => setState(_read);

  void _read() {
    _timer?.cancel();
    _timer = null;
    _now = widget.now ?? (widget.clock ?? deviceNow)();
    if (widget.now != null) return;
    const minute = Duration(minutes: 1);
    final gone = Duration(seconds: _now.second, milliseconds: _now.millisecond); // ignore-rule: a time of the clock
    _timer = Timer(minute - gone, _again);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _app.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}
