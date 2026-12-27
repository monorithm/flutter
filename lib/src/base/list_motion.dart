import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/mono_theme.dart';
import '../tokens/tokens.g.dart';
import 'group_name.dart';
import 'motion.dart';
import 'visible_part.dart';

// The rules of the motion of a list:
// - The room of a new item opens over T(h), then the item moves up and fades in. An item that goes away fades out, then its
//   room closes over T(h). The items that change together are one motion with one time, and they come in one after the other.
// - A change out of the visible part shows no motion. When the list scrolls, the items that the user reads keep their place at
//   a change above them. A change never scrolls the page around the list.
// - The motion delays nothing: an item that goes away gets no press, no focus, and no reading, and an item whose room opens
//   gets no press.
// - No motion: the first items, a list that has no item of the list before, older items at the end, an item that goes to a
//   different group, and a change while nobody sees the list.
// - Reduced motion: the room opens and closes in one step, and the fade stays.

/// One item of a [ListMotion], or the name of a group.
@immutable
final class MotionItem {
  /// Makes an item.
  const MotionItem({required this.id, required this.group, required this.child}) : isName = false;

  /// Makes the name of [group], above its items. It comes with the first item of the group, and it goes away with the last one.
  const MotionItem.name({required this.group, required this.child}) : id = null, isName = true;

  /// The id of the item. It is different for each item.
  final Object? id;

  /// The name of the group. A screen reader finds the items of a group as a list with this name.
  final String group;

  /// True for the name of a group.
  final bool isName;

  /// The widget.
  final Widget child;

  Object get _key => isName ? (group,) : id!;
}

/// The scroll view that moves a list: its position, and the height of the content above the list in it.
typedef ListScroll = ({ScrollPosition position, double above});

/// A column of items with the motion of an item that arrives and of one that goes away.
///
/// Give it a new key for a different list, for example for a different filter: the new list then shows with no motion.
class ListMotion extends StatefulWidget {
  /// Shows [items].
  const ListMotion({super.key, required this.items, this.scroll, required this.distance});

  /// The items in their sequence.
  final List<MotionItem> items;

  /// Gives the scroll view that moves this list and no other one, also during a layout. Null: the list does not scroll by
  /// itself.
  final ListScroll? Function()? scroll;

  /// The distance that a new item moves up.
  final double distance;

  @override
  State<ListMotion> createState() => _ListMotionState();
}

class _ListMotionState extends State<ListMotion> with SingleTickerProviderStateMixin {
  late List<_Place> _places = [for (final item in widget.items) _Place(item)];
  final _Clock _clock = _Clock();
  late final Ticker _ticker = createTicker(_tick);
  late final AppLifecycleListener _app = AppLifecycleListener(onHide: () => _isHidden = true, onShow: _onShow);
  final Map<String, SemanticsTag> _tags = {};

  /// The time of the clock at the last start of the ticker.
  Duration _start = Duration.zero;
  bool _isHidden = false;

  /// The list changed, and the next layout keeps the place of the items that the user reads.
  _Hold? _hold;

  @override
  void initState() {
    super.initState();
    _app;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The user turns on reduced motion in the middle of a motion.
    if (reducedMotionOf(context)) _end((change) => !change.batch.reduced);
  }

  @override
  void didUpdateWidget(ListMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = [
      for (final place in _places)
        if (!place.isLeaving) place.item._key,
    ];
    if (listEquals(now, [for (final item in widget.items) item._key])) {
      final items = widget.items.iterator;
      for (final place in _places) {
        if (!place.isLeaving && items.moveNext()) place.item = items.current;
      }
    } else {
      _change();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    _app.dispose();
    super.dispose();
  }

  // The first frame after the window shows again still has no motion.
  void _onShow() => WidgetsBinding.instance.addPostFrameCallback((_) => _isHidden = false);

  void _tick(Duration elapsed) {
    _clock.now = _start + elapsed;
    _end((change) => _clock.now >= change.end(context.mono));
  }

  /// Ends the changes that [isOver] selects.
  void _end(bool Function(_Change change) isOver) {
    var ends = false;
    for (final place in _places) {
      final change = place.change;
      if (change == null || !isOver(change)) continue;
      ends = true;
      change.isOver = true;
    }
    if (ends) {
      setState(() {
        final stays = [
          for (final place in _places)
            if (!(place.isLeaving && place.change!.isOver)) place,
        ];
        // The items below a room that closed move up. The list does not scroll with them.
        if (stays.length < _places.length) _hold = _Hold(const {});
        _places = stays;
        for (final place in _places) {
          if (place.change?.isOver ?? false) place.change = null;
        }
      });
    }
    if (_ticker.isActive && _places.every((place) => place.change == null)) _ticker.stop();
  }

  void _change() {
    final old = _places;
    final groups = {for (final place in old) place: place.item.group};
    final before = {for (final place in old) place.item._key: place};
    final box = context.findRenderObject();
    final next = widget.items;
    final nextKeys = {for (final item in next) item._key};
    bool stayed(_Place? place) => place != null && !place.isLeaving;

    // The groups that have an item of the two lists: their name comes and goes with no motion.
    final keptGroups = <String>{};
    for (final item in next) {
      final place = before[item._key];
      if (!item.isName && stayed(place)) keptGroups.addAll([item.group, place!.item.group]);
    }
    if (keptGroups.isEmpty || box is! _RenderRooms || !box.hasSize) {
      _places = [for (final item in next) (before[item._key] ?? _Place(item))..reset(item)];
      _hold = null;
      return;
    }

    final view = visiblePartOf(box);
    final isSeen = !view.isEmpty && !_isHidden && TickerMode.valuesOf(context).enabled;
    final scroll = widget.scroll?.call();
    // The part of the list that scrolled out at the top. The list can go back by this height.
    var room = scroll == null ? 0.0 : math.max(0.0, scroll.position.pixels - scroll.above);
    final (top, bottom) = view.isEmpty ? (room, room) : (view.top, view.bottom);
    var changedAbove = false;

    // The items that stay, in the new sequence, and the highest old place of each one and the ones after it. When an item goes
    // to a different place, an item that was above a different one is now after it.
    final kept = <int, ({double top, double first})>{};
    var first = double.infinity;
    for (final (index, item) in next.indexed.toList().reversed) {
      final place = before[item._key];
      if (!stayed(place)) continue;
      // A name counts only with its first item: on a new day, the group "Yesterday" gets other ones.
      if (item.isName) {
        final follower = old.indexOf(place!) + 1;
        if (follower >= old.length || !nextKeys.contains(old[follower].item._key)) continue;
      }
      first = math.min(first, place!.top);
      if (first < top && first < place.top) changedAbove = true;
      kept[index] = (top: place.top, first: first);
    }

    // The items that the user reads.
    final read = <_Place, double>{};
    for (final index in kept.keys) {
      final place = before[next[index]._key]!;
      final isRead = place.top >= top && place.top < bottom;
      if (!next[index].isName && isRead && next[index].group == place.item.group) read[place] = place.top;
    }

    final mono = context.mono;
    final batch = _Batch(start: _clock.now, reduced: reducedMotionOf(context));

    // The items that go away.
    final leaving = <_Place>[];
    for (final place in old) {
      if (place.isLeaving || nextKeys.contains(place.item._key)) continue;
      if (place.item.isName && keptGroups.contains(place.item.group)) continue;
      final above = math.min(math.max(0.0, top - place.top), place.height);
      if (above > 0) changedAbove = true;
      final cut = read.isEmpty ? 0.0 : math.min(above, room);
      room -= cut;
      if (!isSeen || place.height - above < 1 || place.top >= bottom) continue;
      place.change = _Change(
        batch,
        leaves: true,
        room: place.height,
        opacity: place.opacityAt(_clock.now, mono),
        cut: cut,
      );
      leaving.add(place);
    }
    if (leaving.isNotEmpty) batch.wait = mono.duration.press;

    // The items that arrive. A group that is new comes with its name as one item.
    final places = <_Place>[];
    var number = 0;
    var follows = double.infinity;
    final tops = List<double>.filled(next.length, double.infinity);
    for (var index = next.length - 1; index >= 0; index--) {
      follows = kept[index]?.first ?? follows;
      tops[index] = follows;
    }
    String? openGroup;
    for (final (index, item) in next.indexed) {
      final known = before[item._key];
      if (stayed(known)) {
        places.add(known!..item = item);
        openGroup = null;
        continue;
      }
      // An item that comes back while it goes away starts from the height and the opacity that show.
      final from = (known?.height ?? 0, known?.opacityAt(_clock.now, mono) ?? 0);
      final place = (known ?? _Place(item))..reset(item);
      places.add(place);
      if (item.isName && keptGroups.contains(item.group)) continue;
      final at = tops[index];
      // With no item after it, it is an older one at the end: it moves no other item, and a motion only delays it.
      if (at.isInfinite) continue;
      if (at < top) changedAbove = true;
      if (!isSeen || at < top || at >= bottom) continue;
      final joins = openGroup == item.group;
      if (!joins) number++;
      openGroup = item.isName || joins ? item.group : null;
      place.change = _Change(batch, leaves: false, number: number - 1, at: at, room: from.$1, opacity: from.$2);
    }

    // An item that goes away stays before the item that was after it, or after the one that was before it.
    bool isAtItsPlace(_Place place) => places.contains(place) && place.item.group == groups[place];
    for (final (index, place) in old.indexed.toList().reversed) {
      if (!place.isLeaving || places.contains(place)) continue;
      final after = old.skip(index + 1).take(1).where(isAtItsPlace).firstOrNull;
      final previous = old.take(index).where((other) => !other.isLeaving && isAtItsPlace(other)).lastOrNull;
      places.insert(
        after != null ? places.indexOf(after) : (previous == null ? 0 : places.indexOf(previous) + 1),
        place,
      );
    }

    _places = places;
    _hold = _Hold(changedAbove && widget.scroll != null ? read : const {});
    if (_places.any((place) => place.change != null) && !_ticker.isActive) {
      _start = _clock.now;
      _ticker.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hold = _hold;
    _hold = null;
    return _Rooms(
      places: _places,
      clock: _clock,
      mono: context.mono,
      direction: Directionality.of(context),
      scroll: widget.scroll,
      hold: hold,
      tags: {
        for (final place in _places)
          if (!place.item.isName) _tags[place.item.group] ??= SemanticsTag(place.item.group): place.item.group,
      },
      children: [
        for (final place in _places)
          ListenableBuilder(
            key: ValueKey(place.item._key),
            listenable: place.change == null ? _still : _clock,
            builder: (context, child) {
              final opacity = place.opacityAt(_clock.now, context.mono);
              final moves = !(place.change?.batch.reduced ?? true) && !place.isLeaving;
              return Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: Transform.translate(
                  offset: Offset(0, moves ? widget.distance * (1 - opacity) : 0),
                  child: child,
                ),
              );
            },
            child: ExcludeFocus(
              excluding: place.isLeaving,
              child: place.item.isName
                  ? place.item.child
                  : Semantics(
                      // The tag goes to the node of the item.
                      tagForChildren: _tags[place.item.group],
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        role: SemanticsRole.listItem,
                        child: place.item.child,
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

final Listenable _still = ChangeNotifier();

/// The time of the motions of one list.
class _Clock extends ChangeNotifier {
  Duration _now = Duration.zero;

  Duration get now => _now;
  set now(Duration value) {
    _now = value;
    notifyListeners();
  }
}

/// The items that change at the same time.
class _Batch {
  _Batch({required this.start, required this.reduced});

  final Duration start;
  final bool reduced;

  /// The time before the rooms move: the items that go away fade out first.
  Duration wait = Duration.zero;

  /// The time of the rooms. The first layout tells the heights, thus it is null before it.
  Duration? time;
}

/// The motion of one item.
class _Change {
  _Change(
    this.batch, {
    required this.leaves,
    this.number = 0,
    this.at = 0,
    this.room = 0,
    this.opacity = 0,
    this.cut = 0,
  });

  final _Batch batch;
  final bool leaves;

  /// The place in the sequence of the entrances.
  final int number;

  /// For an item that arrives, the place where its room opens.
  final double at;

  /// The height and the opacity at the start.
  final double room;
  final double opacity;

  /// For an item that goes away, the height above the visible part. It goes away at once.
  final double cut;

  bool isOver = false;

  Duration _entrance(MonoTokens mono) {
    final stagger = mono.timing.stagger * number;
    final limit = mono.timing.staggerMax;
    return batch.start + batch.wait + (batch.time ?? Duration.zero) + (stagger < limit ? stagger : limit);
  }

  Duration end(MonoTokens mono) {
    if (batch.time == null) return const Duration(days: 1); // ignore-rule: before the first layout, there is no end
    if (batch.reduced) return batch.start + (leaves ? mono.timing.reducedOut : mono.timing.reducedIn);
    return leaves ? batch.start + batch.wait + batch.time! : _entrance(mono) + mono.duration.base;
  }

  /// The height of the room of an item that is [height] high.
  double heightAt(Duration now, double height, MonoTokens mono) {
    if (batch.reduced) return leaves ? room - cut : height;
    final time = batch.time;
    final part = time == null ? 0.0 : mono.easing.easeInOut.transform(_part(now - batch.start - batch.wait, time));
    return leaves ? (room - cut) * (1 - part) : room + (height - room) * part;
  }

  double opacityAt(Duration now, MonoTokens mono) {
    if (leaves) {
      final time = batch.reduced ? mono.timing.reducedOut : mono.duration.press;
      return opacity * (1 - mono.easing.easeIn.transform(_part(now - batch.start, time)));
    }
    if (batch.time == null && !batch.reduced) return opacity;
    final part = batch.reduced
        ? _part(now - batch.start, mono.timing.reducedIn)
        : _part(now - _entrance(mono), mono.duration.base);
    return opacity + (1 - opacity) * mono.easing.easeOut.transform(part);
  }

  /// True after the room is open. Before it, the user does not see the item.
  bool isOpenAt(Duration now) => batch.reduced || (batch.time != null && now >= batch.start + batch.wait + batch.time!);
}

double _part(Duration gone, Duration time) =>
    time <= Duration.zero ? 1 : (gone.inMicroseconds / time.inMicroseconds).clamp(0.0, 1.0);

/// One item in the layout.
class _Place {
  _Place(this.item);

  MotionItem item;
  _Change? change;

  /// The top edge and the height of the room in the last layout.
  double top = 0;
  double height = 0;

  bool get isLeaving => change?.leaves ?? false;

  double opacityAt(Duration now, MonoTokens mono) => change?.opacityAt(now, mono) ?? 1;

  void reset(MotionItem next) {
    item = next;
    change = null;
  }
}

/// The items that keep their place in the next layout, with their old place. It is empty when they move with the list.
class _Hold {
  _Hold(this.read);

  final Map<_Place, double> read;
}

class _Rooms extends MultiChildRenderObjectWidget {
  const _Rooms({
    required this.places,
    required this.clock,
    required this.mono,
    required this.direction,
    required this.scroll,
    required this.hold,
    required this.tags,
    required super.children,
  });

  final List<_Place> places;
  final _Clock clock;
  final MonoTokens mono;
  final TextDirection direction;
  final ListScroll? Function()? scroll;
  final _Hold? hold;
  final Map<SemanticsTag, String> tags;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRooms(this);

  @override
  void updateRenderObject(BuildContext context, _RenderRooms renderObject) => renderObject.values = this;
}

class _RoomData extends ContainerBoxParentData<RenderBox> {}

/// A column with a room for each item. A room can be lower than its item, and it then cuts the item.
class _RenderRooms extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _RoomData>, RenderBoxContainerDefaultsMixin<RenderBox, _RoomData> {
  _RenderRooms(this._values) : _hold = _values.hold;

  _Rooms _values;
  _Hold? _hold;
  bool _isCut = false;
  final Map<SemanticsTag, SemanticsNode> _lists = {};
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  set values(_Rooms value) {
    _values = value;
    _hold = value.hold ?? _hold;
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _values.clock.addListener(_tick);
  }

  @override
  void detach() {
    _values.clock.removeListener(_tick);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // The content of a room also moves in it, thus the paint is necessary with an open room.
  void _tick() => markNeedsLayout();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RoomData) child.parentData = _RoomData();
  }

  Iterable<(_Place, RenderBox)> get _rooms sync* {
    var child = firstChild;
    for (final place in _values.places) {
      if (child == null) return;
      yield (place, child);
      child = childAfter(child);
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => _widest((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _widest((child) => child.getMaxIntrinsicWidth(double.infinity));

  double _widest(double Function(RenderBox child) width) =>
      _rooms.fold(0, (widest, room) => math.max(widest, width(room.$2)));

  @override
  double computeMinIntrinsicHeight(double width) => _height((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _height((child) => child.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    return constraints.constrain(Size(constraints.maxWidth, _height((child) => child.getDryLayout(inner).height)));
  }

  double _height(double Function(RenderBox child) height) =>
      _rooms.fold(0, (sum, room) => sum + _roomOf(room.$1, height(room.$2)));

  double _roomOf(_Place place, double height) =>
      place.change?.heightAt(_values.clock.now, height, _values.mono) ?? height;

  @override
  void performLayout() {
    final inner = BoxConstraints.tightFor(width: constraints.maxWidth);
    final fresh = <_Batch, ({double opens, double closes})>{};
    for (final (place, child) in _rooms) {
      child.layout(inner, parentUsesSize: true);
      final change = place.change;
      if (change == null || change.batch.time != null) continue;
      final sum = fresh[change.batch] ?? (opens: 0, closes: 0);
      fresh[change.batch] = change.leaves
          ? (opens: sum.opens, closes: sum.closes + change.room - change.cut)
          : (opens: sum.opens + child.size.height, closes: sum.closes);
    }
    // The items that change together are one motion: each room has the same time.
    for (final MapEntry(key: batch, value: sum) in fresh.entries) {
      batch.time = travelTime(_values.mono, math.max(sum.opens, sum.closes));
    }

    final hold = _hold;
    _hold = null;
    final scroll = _values.scroll?.call();
    final pixels = scroll == null ? 0.0 : scroll.position.pixels - scroll.above;
    // The first item that shows keeps its place when an item above it gets a different height.
    var anchored = hold != null || pixels <= 0;
    var correction = 0.0;
    var top = 0.0;
    _isCut = false;
    final opened = <(double, double)>[];
    for (final (place, child) in _rooms) {
      final height = _roomOf(place, child.size.height);
      if (!anchored && place.top + place.height > pixels) {
        anchored = true;
        correction = top - place.top;
      }
      final change = place.change;
      if (hold != null && change != null && !change.leaves && change.batch.reduced) opened.add((change.at, height));
      (child.parentData! as _RoomData).offset = Offset(0, top - (change?.cut ?? 0));
      place
        ..top = top
        ..height = height;
      if (height < child.size.height) _isCut = true;
      top += height;
    }
    if (hold != null && hold.read.isNotEmpty) {
      // Only a room that opened in the visible part moves the items below it.
      double openedAbove(double at) => opened.fold(0, (sum, room) => room.$1 <= at ? sum + room.$2 : sum);
      final moves = [
        for (final MapEntry(key: place, value: old) in hold.read.entries) place.top - old - openedAbove(old),
      ]..sort((a, b) => a.abs().compareTo(b.abs()));
      // The middle one: an item that goes to a different place in the list does not change it.
      correction = moves[(moves.length - 1) ~/ 2];
    }
    if (scroll != null && correction.abs() >= 0.01) scroll.position.correctBy(correction);
    size = constraints.constrain(Size(constraints.maxWidth, top));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_isCut) {
      _clip.layer = null;
      return defaultPaint(context, offset);
    }
    for (final (place, child) in _rooms) {
      final at = (child.parentData! as _RoomData).offset;
      if (place.height <= 0) continue;
      if (place.height >= child.size.height && at.dy == place.top) {
        context.paintChild(child, offset + at);
      } else {
        context.pushClipRect(
          needsCompositing,
          offset,
          Rect.fromLTWH(0, place.top, size.width, place.height),
          (context, offset) => context.paintChild(child, offset + at),
        );
      }
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderBox child) {
    if (!_isCut) return null;
    for (final (place, other) in _rooms) {
      if (other == child) return Rect.fromLTWH(0, place.top, size.width, place.height);
    }
    return null;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (place, child) in _rooms) {
      if (position.dy < place.top || position.dy >= place.top + place.height) continue;
      final change = place.change;
      if (change != null && (change.leaves || !change.isOpenAt(_values.clock.now))) return false;
      return result.addWithPaintOffset(
        offset: (child.parentData! as _RoomData).offset,
        position: position,
        hitTest: (result, local) => child.hitTest(result, position: local),
      );
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (place, child) in _rooms) {
      if (!place.isLeaving) visitor(child);
    }
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }

  /// Puts the items of each group in a list that has the name of the group.
  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    final parts = <SemanticsNode>[];
    final items = <SemanticsTag, List<SemanticsNode>>{};
    for (final child in children) {
      final tag = child.tags?.where(_values.tags.containsKey).firstOrNull;
      if (tag == null) {
        parts.add(child);
      } else if (items[tag] case final list?) {
        list.add(child);
      } else {
        items[tag] = [child];
        parts.add(_lists[tag] ??= SemanticsNode(showOnScreen: showOnScreen));
      }
    }
    for (final MapEntry(key: tag, value: list) in items.entries) {
      _lists[tag]!
        ..rect = list
            .map((item) => MatrixUtils.transformRect(item.transform ?? Matrix4.identity(), item.rect))
            .reduce((a, b) => a.expandToInclude(b))
        ..updateWith(
          config: SemanticsConfiguration()
            ..role = SemanticsRole.list
            // The name of the group is the text directly before its list.
            ..label = shownBefore(_values.tags[tag]) ?? ''
            ..textDirection = _values.direction
            ..isHidden = list.every((item) => item.flagsCollection.isHidden),
          childrenInInversePaintOrder: list,
        );
    }
    node.updateWith(config: config, childrenInInversePaintOrder: parts);
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _lists.clear();
  }
}
