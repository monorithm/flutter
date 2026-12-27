import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// True on a phone and on a tablet. A screen reader there stops at each part with a name, also at a group, a list, and a region.
/// In a browser and on a computer, it tells the name of a group when the user goes into the group, and it does not stop there.
bool get stopsAtGroups =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// The name of a group for a screen reader, when the same text shows directly before the content as a heading or a label.
///
/// On a phone, the result is null: the screen reader reads the text one time, at its place on the screen. The same is true for the
/// description of a group, when it is a text on the screen.
String? shownBefore(String? text) => stopsAtGroups ? null : text;

/// The name of a list that the app gives. On a phone, the result is null when a heading of the same page has the same text: a
/// screen reader reads the heading, and it does not read the text a second time at the list.
String? listName(BuildContext context, String name) =>
    stopsAtGroups && _HeadingNameState._shown.containsKey(_placeOf(context, name)) ? null : name;

/// A heading with its page. Each route has a storage of its own, and the lookup makes no dependency.
typedef _Place = (PageStorageBucket?, String);

_Place _placeOf(BuildContext context, String text) => (PageStorage.maybeOf(context), text);

/// A heading with its [text], thus a list of the same page does not tell the same name again (see [listName]).
class HeadingName extends StatefulWidget {
  /// Tells that [child] shows [text] as a heading.
  const HeadingName(this.text, {super.key, required this.child});

  /// The text of the heading.
  final String text;

  /// The heading.
  final Widget child;

  @override
  State<HeadingName> createState() => _HeadingNameState();
}

class _HeadingNameState extends State<HeadingName> {
  /// The headings on all pages, and the number of each one.
  static final Map<_Place, int> _shown = {};

  late _Place _place;

  void _add() {
    _place = _placeOf(context, widget.text);
    _shown.update(_place, (count) => count + 1, ifAbsent: () => 1);
  }

  void _remove() {
    final count = _shown[_place]! - 1;
    count > 0 ? _shown[_place] = count : _shown.remove(_place);
  }

  @override
  void initState() {
    super.initState();
    _add();
  }

  @override
  void didUpdateWidget(HeadingName oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    _remove();
    _add();
  }

  // The list of the same frame must not find a heading that goes away.
  @override
  void deactivate() {
    _remove();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _add();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
