import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'reveal.dart';

/// True on a phone and on a tablet. A screen reader there stops at each part with a name, also at a group, a list, and a region.
/// In a browser and on a computer, it tells the name of a group when the user goes into the group, and it does not stop there.
bool get stopsAtGroups =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// The name of a group for a screen reader, when the same text shows directly before the content as a heading or a label.
///
/// On a phone, the result is null: the screen reader reads the text one time, at its place on the screen. The same is true for the
/// description of a group, when it is a text on the screen.
String? shownBefore(String? text) => stopsAtGroups ? null : text;

/// Gives a list the name that the app gives. On a phone, the name is null while a heading of the same page shows the same text:
/// a screen reader reads the heading, and it does not read the text a second time at the list.
class ListName extends StatefulWidget {
  /// Builds the list with [builder].
  const ListName(this.name, {super.key, required this.builder});

  /// The name from the app.
  final String name;

  /// Builds the list with the name for a screen reader.
  final Widget Function(BuildContext context, String? name) builder;

  @override
  State<ListName> createState() => _ListNameState();
}

class _ListNameState extends State<ListName> {
  bool _isShown = false;
  bool _waits = false;

  bool _look() => stopsAtGroups && _headings.has(_placeOf(context, widget.name));

  @override
  void initState() {
    super.initState();
    _headings.addListener(_onHeadings);
  }

  @override
  void dispose() {
    _headings.removeListener(_onHeadings);
    super.dispose();
  }

  /// A heading comes and goes during a build, for example when the user opens a different tab.
  void _onHeadings() {
    if (_waits) return;
    _waits = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waits = false;
      if (mounted && _look() != _isShown) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    _isShown = _look();
    // The same frame can hide or show a heading that builds after the list.
    _onHeadings();
    return widget.builder(context, _isShown ? null : widget.name);
  }
}

/// A heading with its page. Each route has a storage of its own, and the lookup makes no dependency.
typedef _Place = (PageStorageBucket?, String);

_Place _placeOf(BuildContext context, String text) => (PageStorage.maybeOf(context), text);

/// The headings that show on all pages.
final _Headings _headings = _Headings();

class _Headings extends ChangeNotifier {
  final Map<_Place, Set<_HeadingNameState>> _shown = {};

  bool has(_Place place) => _shown[place]?.any((heading) => heading.isRead) ?? false;

  void add(_Place place, _HeadingNameState heading) {
    (_shown[place] ??= {}).add(heading);
    notifyListeners();
  }

  void remove(_Place place, _HeadingNameState heading) {
    final headings = _shown[place]!..remove(heading);
    if (headings.isEmpty) _shown.remove(place);
    notifyListeners();
  }
}

/// A heading with its [text], thus a list of the same page does not tell the same name again (see [ListName]). A heading in a
/// hidden part of the page, for example in the panel of a different tab, does not count.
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
  /// Null while the heading does not show.
  _Place? _place;

  void _set(_Place? place) {
    final old = _place;
    if (place == old) return;
    _place = place;
    if (old != null) _headings.remove(old, this);
    if (place != null) _headings.add(place, this);
  }

  /// False when the app hides the heading from a screen reader. No dependency tells it, thus each list looks here. The route has
  /// parts of its own around the storage of its page.
  bool get isRead {
    var isRead = true;
    context.visitAncestorElements((element) {
      isRead = switch (element.widget) {
        Offstage(:final offstage) => !offstage,
        ExcludeSemantics(:final excluding) => !excluding,
        _ => true,
      };
      return isRead && element.widget is! PageStorage;
    });
    return isRead;
  }

  void _look() => _set(Visibility.of(context) && !ClosedPart.isAround(context) ? _placeOf(context, widget.text) : null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(HeadingName oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _look();
  }

  // The list of the same frame must not find a heading that goes away.
  @override
  void deactivate() {
    _set(null);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
