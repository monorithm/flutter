import 'package:flutter/foundation.dart';

/// True on a phone and on a tablet. A screen reader there stops at each part with a name, also at a group, a list, and a region.
/// In a browser and on a computer, it tells the name of a group when the user goes into the group, and it does not stop there.
bool get stopsAtGroups =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// The name of a group for a screen reader, when the same text shows directly before the content as a heading or a label.
///
/// On a phone, the result is null: the screen reader reads the text one time, at its place on the screen. The same is true for the
/// description of a group, when it is a text on the screen.
String? shownBefore(String? text) => stopsAtGroups ? null : text;
