import 'package:flutter/foundation.dart';

import '../tokens/tokens.g.dart';

/// The density of [platform]: touch on Android, iOS, and Fuchsia, and pointer on the desktop platforms.
MonoDensity platformDensity(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => MonoDensity.touch,
  TargetPlatform.linux || TargetPlatform.macOS || TargetPlatform.windows => MonoDensity.pointer,
};
