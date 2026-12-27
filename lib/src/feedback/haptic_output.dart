import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'feedback.g.dart';

/// The time from a fixed start. It never goes back, also when the user changes the clock of the device.
typedef FeedbackClock = Duration Function();

/// Starts the haptics of the moments. A haptic that a rule stops does not start later.
///
/// Only a phone or a tablet has haptics. The option of the device always wins: the system then drops each call.
class HapticOutput {
  /// Uses [now] for the times between two haptics.
  HapticOutput(this.now);

  /// The time.
  final FeedbackClock now;

  bool _isOn = true;
  (Duration, HapticPattern)? _last;
  final Map<HapticPattern, Duration> _lastOf = {};
  Timer? _ring;
  bool _rings = false;

  /// False stops the ring, and each haptic after it.
  bool get isOn => _isOn;
  set isOn(bool value) {
    _isOn = value;
    if (!value) stopRing();
  }

  /// Starts [pattern], or drops it: after a time that is too short, or while the ring plays.
  void play(HapticPattern pattern) {
    final call = _callOf(pattern);
    if (!_isOn || call == null) return;
    final time = now();
    if (_rings && pattern.priority <= HapticPattern.ring.priority) return;
    if (_last case (final at, final last)) {
      if (time - at < hapticMinGap && pattern.priority <= last.priority) return;
    }
    if (_lastOf[pattern] case final at? when time - at < pattern.gap) return;
    _last = (time, pattern);
    _lastOf[pattern] = time;
    if (pattern == HapticPattern.ring) return _startRing(call, time);
    _start(call);
  }

  /// Stops the ring. The other haptics have no end to stop.
  void stopRing() {
    _ring?.cancel();
    _ring = null;
    _rings = false;
  }

  /// One haptic at each accent of each cycle, until the limit. The sound of the ring has the same start.
  void _startRing(_Call call, Duration from) {
    stopRing();
    _rings = true;
    final start = from + RingTimes.lead;
    void next(int index) {
      final at =
          RingTimes.cycle * (index ~/ RingTimes.accents.length) + RingTimes.accents[index % RingTimes.accents.length];
      if (at >= RingTimes.limit) {
        _ring = Timer(_atLeastZero(start + RingTimes.limit - now()), stopRing);
        return;
      }
      _ring = Timer(_atLeastZero(start + at - now()), () {
        _start(call);
        next(index + 1);
      });
    }

    next(0);
  }

  void _start(_Call call) => unawaited(
    // A device with no motor, or a window with no plugin, has no answer. The app does not wait for one.
    call.start().catchError(
      (Object _) {},
      test: (error) => error is PlatformException || error is MissingPluginException,
    ),
  );
}

Duration _atLeastZero(Duration time) => time.isNegative ? Duration.zero : time;

/// The haptics of Flutter. This file is the only way from a moment to them. The names are the ones of iOS.
enum _Call {
  selectionClick(HapticFeedback.selectionClick) /*ignore-rule: the output of the moments*/,
  lightImpact(HapticFeedback.lightImpact) /*ignore-rule: the output of the moments*/,
  mediumImpact(HapticFeedback.mediumImpact) /*ignore-rule: the output of the moments*/,
  heavyImpact(HapticFeedback.heavyImpact) /*ignore-rule: the output of the moments*/,
  successNotification(HapticFeedback.successNotification) /*ignore-rule: the output of the moments*/,
  warningNotification(HapticFeedback.warningNotification) /*ignore-rule: the output of the moments*/,
  errorNotification(HapticFeedback.errorNotification) /*ignore-rule: the output of the moments*/,
  vibrate(HapticFeedback.vibrate) /*ignore-rule: the output of the moments*/;

  const _Call(this.start);

  /// Starts the haptic.
  final AsyncCallback start;
}

/// The call of the system for [pattern], or null for no haptic.
_Call? _callOf(HapticPattern pattern) => kIsWeb
    ? null
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => switch (pattern) {
          HapticPattern.tick => _Call.selectionClick,
          HapticPattern.toggleOn || HapticPattern.toggleOff || HapticPattern.disarm => _Call.lightImpact,
          HapticPattern.lift || HapticPattern.arm => _Call.mediumImpact,
          HapticPattern.success => _Call.successNotification,
          HapticPattern.warning => _Call.warningNotification,
          HapticPattern.error => _Call.errorNotification,
          HapticPattern.ring => _Call.heavyImpact,
        },
        // On Android, heavyImpact is CONTEXT_CLICK, selectionClick is CLOCK_TICK,
        // and vibrate is LONG_PRESS. The system has no haptic for a warning. The notification channel of the app makes the ring.
        TargetPlatform.android => switch (pattern) {
          HapticPattern.tick || HapticPattern.toggleOn || HapticPattern.arm => _Call.heavyImpact,
          HapticPattern.toggleOff || HapticPattern.disarm => _Call.selectionClick,
          HapticPattern.lift => _Call.vibrate,
          HapticPattern.success => _Call.successNotification,
          HapticPattern.error => _Call.errorNotification,
          HapticPattern.warning || HapticPattern.ring => null,
        },
        _ => null,
      };
