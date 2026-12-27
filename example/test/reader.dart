import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show CheckedState, SemanticsActionEvent, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/sheet_focus.dart';

import 'walk.dart';

/// With `--dart-define=ALL=true`, each page has the two sizes on Android and on iOS.
const bool _isComplete = bool.fromEnvironment('ALL');

/// The test of one page for each size: `screen_reader_walk_test.dart` and `screen_reader_walk_phone_test.dart`. With
/// `--dart-define=TELL=true`, the test prints the texts that a screen reader reads.
void testReads(Size size, TargetPlatform system) {
  setUpAll(loadWalkFonts);

  for (final page in pages) {
    testWidgets(
      'A screen reader reads ${page.title} at ${size.width.round()} px',
      variant: TargetPlatformVariant({
        system,
        if (_isComplete) ...{TargetPlatform.android, TargetPlatform.iOS},
      }),
      (tester) async {
        addTearDown(tester.view.reset);
        final reader = Reader(tester, page, size);
        await reader.open();
        if (Reader.tells) reader.tell(page.title, reader.read());
        reader.examineAll(reader.read());
        await reader.tapAll(except: {'Back to Gallery', if (page != pages.first) 'Settings'});
        await reader.close();
        if (Reader.tells) debugPrintSynchronously('DEFECTS ${jsonEncode(reader.defects)}');
        expect(reader.newDefects, isEmpty, reason: 'pressed ${reader.presses}, only feedback ${reader.onlyFeedback}');
      },
    );
  }
}

/// The texts that stay as they are, and the defects whose correction is open: the page and a part of the text. Remove a line
/// with its correction.
const List<(String, String)> openReads = [
  // The sample gives two parts the same text: a feed and its tab, and two pictures.
  ('Feed video', 'is also in the name of the group around it'),
  ('Image frame', 'the group has the name of the stop before it: Hills'),
  // meter/only-bar: the card shows the value, and the meter tells the same value.
  ('Meter', '8,420 of 10,000 steps'),
  // A menu has the name of its button.
  ('Rich text editor', 'the menu has the name of the stop before it: More'),
  // A link in a sentence is a stop of its own.
  ('Text', '"delivery rules" is also in the name of the group around it'),
  // Open: the sequence of these parts.
  ('Address field', 'order: '),
  ('Date range picker', 'order: '),
  ('Phone field', 'order: '),
  ('Rich text editor', 'order: '),
];

/// The rules of the walk with a screen reader.
enum Rule {
  name('a control has a name, and no word two times'),
  state('a control tells its state'),
  once('a screen reader reads each text one time'),
  empty('each stop tells something'),
  order('the sequence follows the screen'),
  kind('a picture has a name, and a heading has a level'),
  action('each action does something'),
  surface('a surface takes the focus and gives it back'),
  message('a message comes one time');

  const Rule(this.text);

  final String text;
}

/// The samples of the gallery that do nothing at a press: the title of the page, and the start of the name.
const List<(String, String)> noEffect = [('Motion', 'Play '), ('Chip', 'Size'), ('Data table', 'INV-')];

/// A stop of a screen reader.
class Heard {
  Heard(this.node) : data = node.getSemanticsData(), rect = _rectOf(node);

  final SemanticsNode node;
  final SemanticsData data;

  /// The place in the window.
  final Rect rect;

  static const int _scrolls =
      1 << 2 | 1 << 3 | 1 << 4 | 1 << 5; // Left, right, up, and down: no control has them alone.

  static Rect _rectOf(SemanticsNode node) {
    var rect = node.rect;
    for (SemanticsNode? place = node; place != null; place = place.parent) {
      if (place.transform case final transform?) rect = MatrixUtils.transformRect(transform, rect);
    }
    return rect;
  }

  bool has(SemanticsAction action) => data.hasAction(action);

  bool get isDisabled => data.flagsCollection.isEnabled == Tristate.isFalse;

  /// The user can do something here.
  bool get isControl => [
    SemanticsAction.tap,
    SemanticsAction.longPress,
    SemanticsAction.increase,
    SemanticsAction.decrease,
    SemanticsAction.customAction,
  ].any(has);

  /// A field, a button, or a group of options. It can be disabled.
  bool get isField =>
      data.role == SemanticsRole.radioGroup ||
      data.flagsCollection.isButton ||
      data.flagsCollection.isTextField ||
      data.flagsCollection.isSlider ||
      data.flagsCollection.isChecked != CheckedState.none;

  /// The name, and for a field with no name its hint.
  String get name => [
    data.label,
    data.tooltip,
    if (data.flagsCollection.isTextField) data.hint,
  ].map((text) => text.trim()).firstWhere((text) => text.isNotEmpty, orElse: () => '');

  /// What a screen reader says, in one line.
  String get spoken {
    final flags = data.flagsCollection;
    String state(Tristate value, String yes, String no) => switch (value) {
      Tristate.isTrue => yes,
      Tristate.isFalse => no,
      Tristate.none => '',
    };
    return [
      data.label,
      if (data.tooltip != data.label) data.tooltip,
      data.value,
      if (flags.isHeader) 'heading ${data.headingLevel}',
      if (flags.isLink) 'link',
      if (flags.isButton) 'button',
      if (flags.isTextField) flags.isReadOnly ? 'read-only field' : 'field',
      if (flags.isSlider) 'slider',
      if (flags.isImage) 'image',
      if (data.role != SemanticsRole.none) data.role.name,
      switch (flags.isChecked) {
        CheckedState.isTrue => 'checked',
        CheckedState.isFalse => 'not checked',
        CheckedState.mixed => 'partly checked',
        CheckedState.none => '',
      },
      state(flags.isToggled, 'on', 'off'),
      state(flags.isSelected, 'selected', ''),
      state(flags.isExpanded, 'expanded', 'collapsed'),
      state(flags.isFocused, 'has the focus', ''),
      state(flags.isRequired, 'required', ''),
      if (isDisabled) 'disabled',
      if (data.validationResult == SemanticsValidationResult.invalid) 'invalid',
      if (flags.isLiveRegion) 'live',
      data.hint,
      if (has(SemanticsAction.longPress)) '(long press)',
      for (final id in data.customSemanticsActionIds ?? const <int>[])
        '(action: ${CustomSemanticsAction.getAction(id)?.label ?? CustomSemanticsAction.getAction(id)?.hint})',
    ].where((text) => text.isNotEmpty).join(' | ').replaceAll('\n', ' / ');
  }

  bool get hasText => [data.label, data.value, data.hint, data.tooltip].any((text) => text.trim().isNotEmpty);

  bool get onlyScrolls => data.actions & ~_scrolls == 0;

  @override
  String toString() {
    final text = name.isEmpty ? spoken : name.replaceAll('\n', ' / ');
    return text.isEmpty ? '(nothing, ${rect.left.round()}, ${rect.top.round()})' : text;
  }
}

/// Goes through a page as a screen reader does: it reads the tree, and it sends the actions as the platform does.
class Reader extends Walk {
  Reader(super.tester, super.page, super.size) {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (message) async {
      messages.add((message as Map<Object?, Object?>).cast<String, Object?>());
      return null;
    });
    addTearDown(() => messenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null));
  }

  /// The messages to the platform: the texts to read, and the moves of the focus.
  final List<Map<String, Object?>> messages = [];

  /// The controls whose press gives only a haptic and a sound. The sample of the page has no effect for them.
  final List<String> onlyFeedback = [];

  /// Prints each page and each surface.
  static const bool tells = bool.fromEnvironment('TELL');

  /// The controls that the walk pressed.
  int presses = 0;
  int _moments = 0;

  @override
  MonoMomentHandler get onMoment =>
      (event) => _moments++;

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

  /// Prints what a screen reader says, stop by stop.
  void tell(String title, List<Heard> stops) {
    debugPrintSynchronously('== $title');
    for (final stop in stops) {
      debugPrintSynchronously('${stop.data.flagsCollection.isHidden ? '  (hidden) ' : ''}${stop.spoken}');
    }
  }

  final Set<String> _told = {};

  @override
  Iterable<String> get newDefects =>
      defects.where((defect) => !openReads.any((open) => open.$1 == page.title && defect.contains(open.$2)));

  /// Adds a defect. The same text in a different place of the page, or with different numbers, is the same defect.
  void report(Rule rule, String text, {String where = ''}) {
    if (_told.add('${rule.name}: $text'.replaceAll(RegExp(r'-?\p{N}[\p{N}.,:]*', unicode: true), '#'))) {
      defects.add('${rule.name}: $where$text');
    }
  }

  /// The stops in the sequence of a screen reader, without the region for the messages, which has one pixel.
  List<Heard> read() => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (!(node.flagsCollection.isLiveRegion && node.rect.size == const Size(1, 1))) Heard(node),
  ];

  /// The texts to read since the last call.
  List<String> takeTexts() {
    final texts = [
      for (final message in messages)
        if (message['type'] == 'announce') '${(message['data']! as Map)['message']}',
    ];
    messages.removeWhere((message) => message['type'] == 'announce');
    texts.addAll(_liveTexts);
    _liveTexts.clear();
    return texts;
  }

  bool _focusWentTo(bool Function(int id) test) =>
      messages.any((message) => message['type'] == 'focus' && test(message['nodeId']! as int));

  final Map<int, String> _live = {};
  final List<String> _liveTexts = [];

  /// Each change of a live region is a message.
  void _hear() {
    final seen = <int>{};
    _any((node) {
      if (!node.flagsCollection.isLiveRegion || node.isMergedIntoParent) return false;
      final text = node.getSemanticsData().label.trim();
      seen.add(node.id);
      if (text != (_live[node.id] ?? '')) {
        _live[node.id] = text;
        if (text.isNotEmpty) _liveTexts.add(text);
      }
      return false;
    });
    _live.removeWhere((id, _) => !seen.contains(id));
  }

  @override
  Future<void> settle() async {
    await tester.pump();
    _hear();
    for (final time in const [100, 300, 400]) {
      await tester.pump(Duration(milliseconds: time));
      _hear();
    }
  }

  @override
  Future<void> open() async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(supportsAnnounce: _isIos);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    _live.clear();
    await super.open();
    _hear();
    _liveTexts.clear();
  }

  Future<void> send(SemanticsAction action, int id) async {
    tester.binding.performSemanticsAction(SemanticsActionEvent(type: action, viewId: tester.view.viewId, nodeId: id));
    await settle();
  }

  /// Examines the texts, the roles, and the sequence of [stops]. [where] is the surface, or an empty text for the page.
  void examineAll(List<Heard> stops, {String where = ''}) {
    void add(Rule rule, String text) => report(rule, text, where: where);
    final titles = {
      for (final section in tester.widgetList<GallerySection>(find.byType(GallerySection, skipOffstage: false)))
        section.title,
    };
    for (final (index, stop) in stops.indexed) {
      final flags = stop.data.flagsCollection;
      if (stop.isControl && stop.name.isEmpty) add(Rule.name, 'no name: $stop at ${stop.rect.topLeft}');
      if (_repeated(stop) case final text? when stop.isControl) {
        add(Rule.name, '"$text" two times in "${stop.spoken}"');
      }
      if (stop.has(SemanticsAction.longPress) && !flags.isTextField && !_tellsLongPress(stop)) {
        add(Rule.name, 'a long press with no text that tells what it does: ${_kindOf(stop)}');
      }
      if (_toldNear(stops, index) != null) {
        add(Rule.once, 'a text is a stop, and it is the description of the group next to it: $stop');
      }
      if (flags.isSlider && stop.data.value.isEmpty) add(Rule.state, 'a slider with no value: $stop');
      if (flags.isInMutuallyExclusiveGroup && flags.isChecked == CheckedState.none) {
        add(Rule.state, 'a choice with no state: $stop');
      }
      if (stop.data.role == SemanticsRole.tab && flags.isSelected == Tristate.none) {
        add(Rule.state, 'a tab with no state: $stop');
      }
      if (!stop.hasText && !stop.isControl) {
        add(Rule.empty, 'at ${stop.rect.topLeft}, ${stop.rect.size}: "${stop.spoken}"');
      }
      if (flags.isImage && stop.name.isEmpty) add(Rule.kind, 'a picture with no name at ${stop.rect.topLeft}');
      if (flags.isHeader && stop.data.headingLevel == 0) {
        add(Rule.kind, 'a heading with no level: ${titles.contains(stop.name) ? '(a title of the gallery)' : stop}');
      }
      for (var parent = stop.node.parent; parent != null; parent = parent.parent) {
        // The name of a route is no stop.
        final label = parent.isMergedIntoParent || parent.flagsCollection.scopesRoute ? '' : parent.label;
        if (_has(label, stop.data.label)) {
          add(Rule.once, '"${stop.data.label}" is also in the name of the group around it');
        }
      }
      if (index == 0) continue;
      final before = stops[index - 1];
      if (stop.name.isNotEmpty && stop.name == before.name && !titles.contains(stop.name)) {
        if ((stop.rect.topLeft - before.rect.topLeft).distance < 2 && stop.rect.size == before.rect.size) {
          add(Rule.once, 'two stops for one control: $stop');
        } else if (!stop.isControl && !stop.isField && stop.node.hasChildren) {
          // On a phone, a group with a name is a stop. On the web it is not.
          add(Rule.once, 'the ${_groupOf(stop)} has the name of the stop before it: $stop');
        }
      }
      _examineOrder(before, stop, add);
    }
  }

  static bool _tellsLongPress(Heard stop) => (stop.data.customSemanticsActionIds ?? const <int>[]).any(
    (id) => CustomSemanticsAction.getAction(id)?.action == SemanticsAction.longPress,
  );

  /// The name without its numbers and its details, thus a row of a list gives one line.
  static String _kindOf(Heard stop) => stop.name.split(RegExp('[,\n]')).first.replaceAll(RegExp('[0-9]+'), '#');

  /// A group near [index] that has the full text of it as its value or its description.
  ///
  /// A field also has its help text and its error as a description. They stay a stop, because the user sees them.
  static Heard? _toldNear(List<Heard> stops, int index) {
    final stop = stops[index];
    final text = stop.data.label.trim();
    if (stop.isControl || stop.data.headingLevel > 0 || text.length < 4 || stop.node.hasChildren) return null;
    for (final other in stops.sublist(math.max(0, index - 6), math.min(stops.length, index + 7))) {
      if (identical(other, stop) || other.isControl || other.isField) continue;
      if (other.data.value.trim() == text || other.data.hint.trim() == text) return other;
    }
    return null;
  }

  static String _groupOf(Heard stop) => stop.data.role == SemanticsRole.none ? 'group' : stop.data.role.name;

  void _examineOrder(Heard before, Heard stop, void Function(Rule rule, String text) add) {
    final (a, b) = (before.rect, stop.rect);
    // A row of a long list has its place below the window.
    if (before.data.flagsCollection.isHidden || stop.data.flagsCollection.isHidden) return;
    if (a.isEmpty || b.isEmpty || _isAround(before.node, stop.node)) return;
    if (_isInBar(before) && _isInBar(stop)) return;
    // A part that is always from left to right, for example a waveform, can be in a line from right to left.
    final isRtl = [
      before.data.textDirection,
      stop.data.textDirection,
      _around(before.node, stop.node)?.textDirection,
    ].contains(TextDirection.rtl);
    // A new column starts at the top.
    final isNewColumn = isRtl ? b.center.dx < a.center.dx - 4 : b.center.dx > a.center.dx + 4;
    final isBefore = isRtl ? b.left >= a.right - 1 : b.right <= a.left + 1;
    if (b.bottom <= a.top + 1) {
      if (!isNewColumn) add(Rule.order, '$stop is above $before');
    } else if (isBefore && b.top < a.bottom - 4 && a.top < b.bottom - 4 && b.center.dy <= a.center.dy + 4) {
      add(Rule.order, '$stop is before $before in the line');
    }
  }

  /// action-bar/order: the secondary actions, then the primary action, also when it is at the top.
  bool _isInBar(Heard stop) => tester
      .renderObjectList<RenderBox>(find.byType(MonoActionBar))
      .any((bar) => (bar.localToGlobal(Offset.zero) & bar.size).inflate(1).contains(stop.rect.center));

  static SemanticsNode? _around(SemanticsNode a, SemanticsNode b) {
    for (var place = a.parent; place != null; place = place.parent) {
      if (_isAround(place, b)) return place;
    }
    return null;
  }

  static bool _isAround(SemanticsNode parent, SemanticsNode child) {
    for (SemanticsNode? place = child.parent; place != null; place = place.parent) {
      if (place == parent) return true;
    }
    return false;
  }

  static final RegExp _parts = RegExp(r'(?:[\n;:|\u00b7]|[.,](?!\d))+');
  static final RegExp _letters = RegExp(r'\p{L}{2}', unicode: true);

  /// [label] has the full [text] as one of its parts.
  static bool _has(String label, String text) {
    final part = text.trim().toLowerCase();
    if (!_letters.hasMatch(part)) return false;
    final all = label.trim().toLowerCase();
    return all == part || all.split(_parts).map((text) => text.trim()).contains(part);
  }

  /// A part of the text that comes two times.
  static String? _repeated(Heard stop) {
    final data = stop.data;
    final seen = <String>{};
    for (final text in {data.label, data.tooltip, data.value, data.hint}) {
      for (final part in text.split(_parts)) {
        final words = part.trim().toLowerCase();
        if (_letters.hasMatch(words) && !seen.add(words)) return words;
      }
    }
    return RegExp(
      r'(?<![\p{L}\p{N}])(\p{L}{3,})\s+\1(?![\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).firstMatch([data.label, data.value, data.hint].join(' '))?[1];
  }

  /// All that a screen reader gets from the page, thus a change is visible.
  Map<int, String> _state() => {
    for (final stop in read())
      stop.node.id:
          '${stop.spoken} ${stop.rect.left.round()} ${stop.rect.top.round()} ${stop.data.flagsCollection.isFocused}',
  };

  /// Presses each kind of control two times at most, and examines the surfaces that open.
  Future<void> tapAll({required Set<String> except, int most = 60}) async {
    final done = <int>{};
    final kinds = <String, int>{};
    while (presses < most) {
      if (!routes.all.contains(pageRoute)) {
        await open();
        done.clear();
      }
      Heard? next;
      for (final stop in read()) {
        if (!stop.has(SemanticsAction.tap) || stop.isDisabled || done.contains(stop.node.id)) continue;
        done.add(stop.node.id);
        if (except.contains(stop.name)) continue;
        final kind =
            '${stop.name.split(',').first.replaceAll(RegExp('[0-9]+'), '')} ${stop.data.role} ${stop.data.flagsCollection.isTextField}';
        final count = kinds[kind] = (kinds[kind] ?? 0) + 1;
        if (count > 2) continue;
        next = stop;
        break;
      }
      if (next == null) return;
      presses++;
      await _tap(next);
    }
  }

  Future<void> _tap(Heard stop) async {
    final id = stop.node.id;
    // A screen reader first moves its focus to the control, and it scrolls the control into view.
    if (stop.has(SemanticsAction.showOnScreen) && !(Offset.zero & size).contains(stop.rect.center)) {
      await send(SemanticsAction.showOnScreen, id);
    }
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.accessibility.name,
      SystemChannels.accessibility.codec.encodeMessage({'type': 'didGainFocus', 'nodeId': id}),
      (_) {},
    );
    await send(SemanticsAction.didGainAccessibilityFocus, id);
    keepException('the focus on $stop');
    if (!stop.node.attached) return;
    final hadFocus = stop.node.getSemanticsData().flagsCollection.isFocused == Tristate.isTrue;
    final before = _state();
    final page = before.keys.toSet();
    _known = _allIds();
    final popups = routes.popups;
    final portals = _portals;
    final count = routes.all.length;
    messages.clear();
    _liveTexts.clear();
    _moments = 0;
    if (!stop.node.attached) return;
    await send(SemanticsAction.tap, id);
    final error = tester.takeException();
    if (error != null) return report(Rule.action, '$stop: a press gives an exception: ${'$error'.split('\n').first}');
    final after = _state();
    final hasFocusMove = _focusWentTo((_) => true);
    // A message holds its place for one second, then the next one comes.
    for (var i = 0; i < 3 && _liveTexts.length > i; i++) {
      await tester.pump(const Duration(seconds: 1));
      _hear();
    }
    final texts = takeTexts();
    final hasChange = !mapEquals(before, after) || routes.all.length != count;
    if (!hasChange && texts.isEmpty && !hasFocusMove) {
      final isCurrent =
          hadFocus && stop.data.flagsCollection.isTextField ||
          stop.data.flagsCollection.isSelected == Tristate.isTrue ||
          stop.data.flagsCollection.isInMutuallyExclusiveGroup &&
              stop.data.flagsCollection.isChecked == CheckedState.isTrue;
      if (_moments > 0) {
        onlyFeedback.add('$stop');
      } else if (!isCurrent &&
          !noEffect.any((sample) => sample.$1 == this.page.title && stop.name.startsWith(sample.$2))) {
        report(Rule.action, '$stop: a press has no effect');
      }
    }
    for (final (index, text) in texts.indexed) {
      if (texts.indexOf(text) != index) report(Rule.message, '$stop: "$text" comes two times after one press');
    }
    if (routes.popups > popups || _portals > portals && _opensSurface(stop, page)) {
      await _examineSurface(stop, page, isRoute: routes.popups > popups, popups: popups, portals: portals);
      return;
    }
    if (routes.all.contains(pageRoute) && routes.all.length > count) {
      routes.navigator!.pop();
      await settle();
      return;
    }
    if (hasChange && routes.all.contains(pageRoute)) examineAll(read(), where: 'after ${_kindOf(stop)}, ');
    if (texts.isNotEmpty) await _rebuild(stop, texts);
  }

  int get _portals =>
      find.byWidgetPredicate((widget) => widget is OverlayPortal && widget.controller.isShowing).evaluate().length;

  /// The portal has a control or is a dialog. A tooltip and a message are no surface.
  bool _opensSurface(Heard stop, Set<int> page) =>
      read().any((heard) => heard.isControl && !page.contains(heard.node.id)) ||
      _any((node) => node.flagsCollection.scopesRoute && !_known.contains(node.id));

  /// The page builds again, and no message comes again.
  Future<void> _rebuild(Heard stop, List<String> before) async {
    void visit(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildElements(visit);
    }

    visit(tester.binding.rootElement!);
    await settle();
    for (final text in takeTexts().where(before.contains)) {
      report(Rule.message, '$stop: "$text" comes again when the page builds again');
    }
  }

  Future<void> _examineSurface(
    Heard stop,
    Set<int> page, {
    required bool isRoute,
    required int popups,
    required int portals,
  }) async {
    opened.add('$stop');
    final now = read();
    final own = now.where((heard) => !page.contains(heard.node.id)).toList();
    final behind = now.where((heard) => page.contains(heard.node.id) && heard.node.id != stop.node.id).toList();
    if (tells) tell('the surface of $stop', own);
    if (own.isEmpty) return report(Rule.surface, '$stop: its surface has nothing for a screen reader');
    // popover/role: a surface next to its control is not modal, and the page stays. A side sheet is beside the page.
    final top = routes.all.last;
    final isBeside = top is FocusSurface && (top as FocusSurface).pageBeside != null;
    if (isRoute && !isBeside && behind.isNotEmpty) {
      report(
        Rule.surface,
        '$stop: behind its surface, ${behind.length} stops of the page stay, for example ${behind.first}',
      );
    }
    if (!isRoute && stop.node.attached && stop.node.getSemanticsData().flagsCollection.isExpanded == Tristate.none) {
      report(Rule.state, '$stop: it opens a surface next to it, and it does not tell that it is open');
    }
    // A new route node, or a focus event. TalkBack also follows the focus of the keyboard.
    final hasRoute = _any((node) => node.flagsCollection.scopesRoute && !_known.contains(node.id));
    final hasFocus = _focusWentTo((id) => own.any((heard) => heard.node.id == id));
    final hasInput = own.any((heard) => heard.data.flagsCollection.isFocused == Tristate.isTrue);
    // The focus stays in a field with a list below it, as the user types there.
    final hasField = now.any(_isFocusedField);
    if (!hasRoute && !hasFocus && !hasField && !(hasInput && !_isIos)) {
      report(Rule.surface, '$stop: the focus of the screen reader does not go into its surface');
    }
    examineAll(own, where: 'in the surface of $stop, ');
    messages.clear();
    await _close(own);
    keepException('the close of the surface of $stop');
    if (routes.popups > popups || _portals > portals) {
      report(Rule.surface, '$stop: a screen reader cannot close its surface');
      routes.navigator!.popUntil((route) => route is! PopupRoute);
      await tester.binding.handlePopRoute();
      await settle();
      return;
    }
    // The platform gets the focus some time after the end of the motion.
    await tester.pump(const Duration(seconds: 1));
    if (!stop.node.attached) return;
    final isBack =
        _focusWentTo((id) => id == stop.node.id) ||
        !_isIos && stop.node.getSemanticsData().flagsCollection.isFocused == Tristate.isTrue ||
        // The button of a list goes back to its field.
        read().any((heard) => _isFocusedField(heard) && (!_isIos || _focusWentTo((id) => id == heard.node.id)));
    if (!isBack) report(Rule.surface, '$stop: after the close, the focus of the screen reader is not on it');
  }

  /// The nodes before the press, also the ones that are no stop.
  Set<int> _known = {};

  Set<int> _allIds() {
    final ids = <int>{};
    _any((node) {
      ids.add(node.id);
      return false;
    });
    return ids;
  }

  static bool _isFocusedField(Heard heard) =>
      heard.data.flagsCollection.isTextField && heard.data.flagsCollection.isFocused == Tristate.isTrue;

  bool _any(bool Function(SemanticsNode node) test) {
    var isFound = false;
    bool visit(SemanticsNode node) {
      isFound = isFound || test(node);
      if (!isFound) node.visitChildren(visit);
      return !isFound;
    }

    visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
    return isFound;
  }

  /// TalkBack has Back. VoiceOver has a gesture with two fingers: it does the action dismiss of the stop that has the focus,
  /// and the engine sends Back when the stop has no such action.
  Future<void> _close(List<Heard> own) async {
    final stop = own.where((heard) => heard.node.attached && heard.has(SemanticsAction.dismiss)).firstOrNull;
    if (_isIos && stop != null) return send(SemanticsAction.dismiss, stop.node.id);
    await tester.binding.handlePopRoute();
    await settle();
  }
}
