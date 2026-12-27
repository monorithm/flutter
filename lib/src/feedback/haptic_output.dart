import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'feedback.g.dart';

/// The time from a fixed start. It never goes back, also when the user changes the clock of the device.
typedef FeedbackClock = Duration Function();

/// Starts the haptics of the moments. A haptic that a rule stops does not start later.
///
/// Only the app of a phone or of a tablet has haptics. A page in a browser has none. The option of the device always wins: the
/// system then drops each call.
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

  /// False while the app is not in front, for example below a question of the system. No haptic starts, and a ring goes on when
  /// the app is in front again.
  bool isInFront = true;

  /// False stops the ring, and each haptic after it.
  bool get isOn => _isOn;
  set isOn(bool value) {
    _isOn = value;
    if (!value) stopRing();
  }

  /// Starts [pattern], or drops it: after a time that is too short, or while the ring plays.
  void play(HapticPattern pattern) {
    final call = _callOf(pattern);
    if (!_isOn || call == null || (!isInFront && pattern != HapticPattern.ring)) return;
    final time = now();
    if (_rings && pattern.priority <= HapticPattern.ring.priority) return;
    if (_last case (final at, final last)) {
      if (time - at < hapticMinGap && pattern.priority <= last.priority) return;
    }
    if (_lastOf[pattern] case final at? when time - at < pattern.gap) return;
    _last = (time, pattern);
    if (pattern == HapticPattern.ring) return _startRing(call, time);
    _lastOf[pattern] = time;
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
        if (isInFront) _start(call);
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

/// True when this device has a haptic for [pattern].
bool hasHaptic(HapticPattern pattern) => _callOf(pattern) != null;

/// The call for [pattern]: the first haptic of the design that Flutter has. It is null for no haptic.
_Call? _callOf(HapticPattern pattern) => kIsWeb
    ? null
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => pattern.ios.map(_onIOS).nonNulls.firstOrNull,
        TargetPlatform.android => pattern.android.map(_onAndroid).nonNulls.firstOrNull,
        _ => null,
      };

_Call? _onIOS(IosHaptic haptic) => switch (haptic) {
  IosHaptic.selection => _Call.selectionClick,
  IosHaptic.impactLight => _Call.lightImpact,
  IosHaptic.impactMedium => _Call.mediumImpact,
  IosHaptic.impactHeavy => _Call.heavyImpact,
  IosHaptic.notificationSuccess => _Call.successNotification,
  IosHaptic.notificationWarning => _Call.warningNotification,
  IosHaptic.notificationError => _Call.errorNotification,
  IosHaptic.impactRigid || IosHaptic.impactSoft => null,
};

/// On Android, the calls of Flutter start a different constant than their name tells. Before Android 11, the system has no
/// answer to `confirm` and `reject`, and Flutter does not tell the version.
_Call? _onAndroid(AndroidHaptic haptic) => switch (haptic) {
  AndroidHaptic.contextClick => _Call.heavyImpact,
  AndroidHaptic.clockTick => _Call.selectionClick,
  AndroidHaptic.longPress => _Call.vibrate,
  AndroidHaptic.virtualKey => _Call.lightImpact,
  AndroidHaptic.confirm => _Call.successNotification,
  AndroidHaptic.reject => _Call.errorNotification,
  AndroidHaptic.segmentTick ||
  AndroidHaptic.toggleOn ||
  AndroidHaptic.toggleOff ||
  AndroidHaptic.dragStart ||
  AndroidHaptic.gestureThresholdActivate ||
  AndroidHaptic.gestureThresholdDeactivate => null,
};
