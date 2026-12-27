import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/command_menu/command_panel.dart';
import 'package:monorithm_ui/src/components/file_upload/upload_tile.dart';

/// A window with a mouse, and a phone with a keyboard.
const List<Size> walkSizes = [Size(1280, 800), Size(390, 844)];

/// The pages with a list of many rows, and the number of the stops to examine. A user goes past such a list with the links and
/// the headings of a screen reader, or with a search.
const Map<String, int> longLists = {'List row': 60};

/// The defects of a component whose correction is open: the page and a part of the text. Remove a line with its correction.
const List<(String, String)> openDefects = [
  ('Text field', 'Show the password: no focus ring'),
  ('Feed video', '(post information): no name'),
  ('Chart', 'in the surface of About this chart'),
  ('Notification list', 'a screen reader does not know'),
  ('Phone dashboard', 'a screen reader does not know'),
  ('Popover', 'a screen reader does not know'),
];

/// The test of one page for each size: `keyboard_walk_test.dart` and `keyboard_walk_phone_test.dart`.
void testWalks(Size size) {
  setUpAll(loadWalkFonts);

  for (final page in pages) {
    testWidgets('Tab goes through ${page.title} at ${size.width.round()} px, and Shift and Tab go back', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      final walk = Walk(tester, page, size);
      await walk.open();
      final limit = longLists[page.title];
      final stops = await walk.round(limit: limit);
      final back = await walk.round(back: true, limit: limit == null ? null : limit - 1);
      final missed = stops.where((stop) => back.every((other) => other.node != stop.node));
      if (limit == null && missed.isNotEmpty) walk.add('Shift and Tab go past $missed');
      await walk.close();
      expect(walk.newDefects, isEmpty, reason: 'The stops: $stops');
    });
  }
}

/// The test of the surfaces of one page for each size: `keyboard_surfaces_test.dart` and `keyboard_surfaces_phone_test.dart`.
void testSurfaces(Size size) {
  setUpAll(loadWalkFonts);

  for (final page in pages) {
    testWidgets('Escape closes each surface of ${page.title} at ${size.width.round()} px', (tester) async {
      addTearDown(tester.view.reset);
      final walk = Walk(tester, page, size);
      await walk.open();
      await walk.pressAll(except: {'Back to Gallery', if (page != pages.first) 'Settings'});
      await walk.close();
      expect(walk.newDefects, isEmpty, reason: 'The controls that opened a surface: ${walk.opened}');
    });
  }
}

/// The routes that are open.
class WalkRoutes extends NavigatorObserver {
  final List<Route<Object?>> all = [];

  int get popups => all.whereType<PopupRoute<Object?>>().length;

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) => all.add(route);

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) => all.remove(route);

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) => all.remove(route);

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) {
    all.remove(oldRoute);
    if (newRoute != null) all.add(newRoute);
  }
}

/// Loads the fonts, because the width of a text changes the lines of a page.
Future<void> loadWalkFonts() async {
  for (final (family, files) in [
    ('Inter', ['Inter.ttf', 'Inter-Italic.ttf']),
    ('JetBrains Mono', ['JetBrainsMono.ttf', 'JetBrainsMono-Italic.ttf']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(File('../lib/fonts/$file').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }
}

/// A place where Tab stops.
class Stop {
  Stop(this.node, this.semantics, {String? shown})
    : name = _nameOf(semantics) ?? shown ?? '',
      _label = '(${node.debugLabel ?? node.context?.widget.runtimeType})';

  final FocusNode node;
  final SemanticsNode? semantics;

  /// The name for a screen reader, or an empty text.
  final String name;
  final String _label;

  bool? get expanded => semantics?.getSemanticsData().flagsCollection.isExpanded.toBoolOrNull();

  static String? _nameOf(SemanticsNode? node) {
    final data = node?.getSemanticsData();
    if (data == null) return null;
    return [data.label, data.tooltip, data.value, data.hint].where((text) => text.trim().isNotEmpty).firstOrNull;
  }

  @override
  String toString() => name.isEmpty ? _label : name.split('\n').first;
}

/// Goes through a page with the keyboard, and keeps what is not correct.
class Walk {
  Walk(this.tester, this.page, this.size);

  final WidgetTester tester;
  final GalleryPage page;
  final Size size;

  late MonoColor _colors;

  /// The defects of the page. One line for each.
  final List<String> defects = [];

  Iterable<String> get newDefects =>
      defects.where((defect) => !openDefects.any((open) => open.$1 == page.title && defect.contains(open.$2)));

  /// The names of the controls that opened a surface.
  final List<String> opened = [];
  final WalkRoutes routes = WalkRoutes();

  /// Gets each moment of the page.
  MonoMomentHandler? get onMoment => null;
  late Route<void> pageRoute;

  Future<void> open() async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    final settings = GallerySettings();
    addTearDown(settings.dispose);
    await tester.pumpWidget(const SizedBox());
    routes.all.clear();
    await tester.pumpWidget(
      MonoApp(
        debugShowCheckedModeBanner: false,
        navigatorObservers: [routes],
        onMoment: onMoment,
        density: size.width < 1024 ? MonoDensity.touch : MonoDensity.pointer,
        builder: (context, child) => GallerySettingsScope(settings: settings, child: child!),
        home: const SizedBox(),
      ),
    );
    unawaited(routes.navigator!.push(pageRoute = MonoPageRoute<void>(builder: (context) => PageScreen(page))));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    keepException('open');
  }

  /// Ends the timers of the page.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Stop? get current {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode || node.context == null) return null;
    final semantics = focusedSemantics();
    return Stop(node, semantics, shown: semantics == null ? _nameAt(node.rect) : null);
  }

  /// [isQuick] only goes on, and it does not wait for the end of the motion.
  Future<Stop?> tab({bool back = false, bool isQuick = false}) async {
    if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    isQuick ? await tester.pump() : await settle();
    return current;
  }

  Future<void> press(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settle();
  }

  /// A page can have a motion with no end, thus this does not wait for the end.
  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
  }

  void add(String defect) => defects.add(defect);

  void keepException(String step) {
    final error = tester.takeException();
    if (error != null) add('exception at $step: ${'$error'.split('\n').first}');
  }

  /// Walks until the focus comes back to its first stop, or for [limit] stops in a page with a very long list.
  Future<List<Stop>> round({bool back = false, int? limit}) async {
    final stops = <Stop>[];
    while (true) {
      final before = stops.lastOrNull;
      // The way back examines the first frame, and it waits for the end of the motion only when a rule fails there.
      final stop = await tab(back: back, isQuick: back);
      keepException('Tab after $before');
      if (stop == null) {
        add('Tab after $before: no control has the focus');
        return stops;
      }
      if (stops.isNotEmpty && stop.node == stops.first.node) return stops;
      if (stops.any((other) => other.node == stop.node)) {
        add('a trap: Tab after $before goes back to $stop');
        return stops;
      }
      stops.add(stop);
      final count = defects.length;
      examine(stop);
      if (back && defects.length > count) {
        defects.length = count;
        await settle();
        examine(current ?? stop);
      }
      if (before != null) _examineOrder(before, stop, back: back);
      if (stops.length == limit) return stops;
      if (stops.length == 500) {
        add('more than 500 stops');
        return stops;
      }
    }
  }

  /// Presses each kind of button with Enter. A surface that opens must close with Escape, and then the button has the focus again.
  Future<void> pressAll({required Set<String> except}) async {
    final seen = <FocusNode>{};
    final kinds = <String, int>{};
    var presses = 0;
    // After a press, the focus can be a small distance before the button.
    for (var again = 0; again < 12 && presses < 60 && seen.length < (longLists[page.title] ?? 500);) {
      final stop = await tab(isQuick: true);
      if (!routes.all.contains(pageRoute)) {
        // A press on Save closes the page after some time.
        await open();
        continue;
      }
      if (stop == null) return add('Tab: no control has the focus');
      if (!seen.add(stop.node)) {
        again++;
        continue;
      }
      again = 0;
      final flags = stop.semantics?.getSemanticsData().flagsCollection;
      if (flags == null || flags.isEnabled == Tristate.isFalse || except.contains(stop.name)) continue;
      if (!flags.isButton && stop.expanded == null) continue;
      // The rows of a list have the same controls.
      final kind = stop.name.replaceAll(RegExp('[0-9]+'), '');
      final count = kinds[kind] = (kinds[kind] ?? 0) + 1;
      if (count > 2) continue;
      presses++;
      if (!await _press(stop, flags.isTextField ? LogicalKeyboardKey.arrowDown : LogicalKeyboardKey.enter)) return;
    }
  }

  /// False when the test cannot continue on this page.
  Future<bool> _press(Stop stop, LogicalKeyboardKey key) async {
    final popups = routes.popups;
    final pages = routes.all.length - popups;
    final wasOpen = stop.expanded ?? false;
    await settle();
    bool isOpen() => routes.popups > popups || !wasOpen && _isExpanded(stop) && hasPortal();
    await press(key);
    keepException('a press on $stop');
    if (!isOpen()) {
      if (!routes.all.contains(pageRoute)) {
        await open();
        return true;
      }
      if (routes.all.length - routes.popups > pages) {
        routes.navigator!.pop();
        await settle();
      }
      if (current == null) add('$stop: after a press, no control has the focus');
      return true;
    }
    opened.add(stop.name);
    final inside = <FocusNode>[];
    final first = current;
    if (first != null && first.node != stop.node) {
      inside.add(first.node);
      _examineIn(stop, first);
    }
    while (inside.length < 30) {
      final next = await tab();
      keepException('Tab in the surface of $stop');
      if (!isOpen()) break;
      if (next == null) {
        add('$stop: Tab in its surface: no control has the focus');
        break;
      }
      // popover/tab: after the last control, Tab goes on in the page. A side sheet does the same.
      if (inside.contains(next.node) || !_isInSurface(next.node)) break;
      inside.add(next.node);
      _examineIn(stop, next);
    }
    if (!isOpen()) {
      // Tab closed a surface that is next to its button.
      if (stop.node.context == null) return true;
      stop.node.requestFocus();
      await settle();
      await press(key);
      if (!isOpen()) {
        add('$stop: it does not open the second time');
        return true;
      }
    } else if (inside.isNotEmpty && !inside.contains(FocusManager.instance.primaryFocus)) {
      inside.last.requestFocus();
      await settle();
    }
    await press(LogicalKeyboardKey.escape);
    keepException('Escape in the surface of $stop');
    if (isOpen()) {
      await press(LogicalKeyboardKey.escape);
      add('$stop: Escape ${isOpen() ? 'does not close its surface' : 'closes its surface only the second time'}');
      if (isOpen()) return false;
    }
    final focused = FocusManager.instance.primaryFocus;
    if (stop.node.context != null && focused != stop.node && !_isSameField(focused, stop.node)) {
      add('$stop: after Escape, the focus is on ${current ?? 'no control'}');
      stop.node.requestFocus();
      await settle();
    }
    return true;
  }

  /// date-picker/escape: the focus goes back to the field, and not to its button.
  static bool _isSameField(FocusNode? a, FocusNode b) {
    final field = b.context!.findAncestorWidgetOfExactType<FieldFrame>();
    return field != null && field == a?.context?.findAncestorWidgetOfExactType<FieldFrame>();
  }

  /// The control is in the route on the top, or in a surface next to its button.
  bool _isInSurface(FocusNode node) {
    if (routes.all.last is PopupRoute) return ModalRoute.of(node.context!) == routes.all.last;
    var isFound = false;
    node.context!.visitAncestorElements((parent) {
      if (parent.widget case OverlayPortal(:final controller)) isFound = controller.isShowing;
      return !isFound;
    });
    return isFound;
  }

  void _examineIn(Stop stop, Stop inside) {
    final count = defects.length;
    examine(inside);
    for (var i = count; i < defects.length; i++) {
      defects[i] = 'in the surface of $stop, ${defects[i]}';
    }
  }

  bool _isExpanded(Stop stop) =>
      (stop.semantics?.attached ?? false) && stop.semantics!.flagsCollection.isExpanded == Tristate.isTrue;

  /// A surface next to its button shows, and not only a part of the page that opens.
  bool hasPortal() =>
      find.byWidgetPredicate((widget) => widget is OverlayPortal && widget.controller.isShowing).evaluate().isNotEmpty;

  void examine(Stop stop) {
    if (stop.name.isEmpty) add('$stop: no name');
    if (stop.semantics == null) add('$stop: a screen reader does not know that it has the focus');
    if (!_hasRing(stop.node) && !_needsNoRing(stop)) add('$stop: no focus ring');
    final place = _hidden(stop.node, isLink: stop.semantics?.flagsCollection.isLink ?? false);
    if (place != null) add('$stop: $place');
  }

  /// The first focus of a surface is on its title or on the surface, which is no control. In a command menu and in the editor
  /// for the full screen, the focus does not leave the text, and its cursor shows it.
  static bool _needsNoRing(Stop stop) {
    final context = stop.node.context!;
    if (stop.node.skipTraversal || context.findAncestorWidgetOfExactType<CommandPanel>() != null) return true;
    if (!(stop.semantics?.flagsCollection.isTextField ?? false)) return false;
    var isFullScreen = false;
    context.visitAncestorElements((parent) {
      isFullScreen = '${parent.widget.runtimeType}' == '_Screen';
      return !isFullScreen;
    });
    return isFullScreen;
  }

  void _examineOrder(Stop before, Stop stop, {required bool back}) {
    if (before.node.context == null || _hasReason(before.node, stop.node)) return;
    final (first, second) = back ? (stop.node.rect, before.node.rect) : (before.node.rect, stop.node.rect);
    // A new column starts at the top.
    if (second.bottom <= first.top + 1 && second.left < first.right) {
      add('${back ? 'back, ' : ''}$stop is ${back ? 'below' : 'above'} $before');
    }
  }

  /// The two controls are in one part that has its own sequence, and the contract of the part tells the reason.
  static bool _hasReason(FocusNode a, FocusNode b) {
    // action-bar/order: the secondary actions, then the primary action. On a phone, the primary action is at the top.
    final bar = a.context!.findAncestorStateOfType<State<MonoActionBar>>();
    if (bar != null && bar == b.context!.findAncestorStateOfType<State<MonoActionBar>>()) return true;
    // A file tells its error with Try again, and then the control in its corner removes it, as on the web.
    final file = a.context!.findAncestorWidgetOfExactType<UploadTile>();
    return file != null && file == b.context!.findAncestorWidgetOfExactType<UploadTile>();
  }

  /// The reason that the user does not see the control, or null.
  String? _hidden(FocusNode node, {required bool isLink}) {
    final box = node.context!.findRenderObject();
    final window = Offset.zero & size;
    final rect = node.rect;
    if (box is! RenderBox || !box.hasSize) return 'no box';
    final shown = rect.intersect(window);
    if (shown.width <= 0 || shown.height <= 0) return 'outside of the window, at ${_text(rect)}';
    if (rect.height <= size.height / 2 && (rect.top < -1 || rect.bottom > size.height + 1)) {
      return 'cut by the window, at ${_text(rect)}';
    }
    if (rect.width <= size.width && (rect.left < -1 || rect.right > size.width + 1)) {
      return 'cut by the side of the window, at ${_text(rect)}';
    }
    // A large control can have only a part in the window.
    if (rect.height > size.height / 2) return null;
    // The edge of a target can be below the one next to it, and a calendar has space between its months. A bar covers more.
    var seen = 0;
    String? cover;
    for (final (x, y) in _points) {
      final point = shown.topLeft + Offset(shown.width * x, shown.height * y);
      final result = tester.hitTestOnBinding(point);
      // A layer above the window can listen to each press, and the press also goes to the control below it.
      final hit = result.path
          .map((entry) => entry.target)
          .whereType<RenderObject>()
          .skipWhile((target) => target is RenderPointerListener && target.behavior == HitTestBehavior.translucent)
          .toList();
      if (hit.any((target) => _isIn(target, box) || _isSmall(target, rect) && _isIn(box, target)) ||
          // A point between two parts of the control goes to a part around the control, and not to a bar above it.
          hit.isNotEmpty && _isIn(box, hit.first) && _isInViews(box, point)) {
        // A link on two lines is not in the full rectangle.
        if (++seen == (isLink ? 1 : 5)) return null;
      } else {
        cover ??= '${hit.firstOrNull?.debugCreator}';
      }
    }
    return 'covered at ${_text(rect)} by $cover';
  }

  static const List<(double, double)> _points = [
    (0.5, 0.5),
    (0.2, 0.25),
    (0.8, 0.75),
    (0.2, 0.75),
    (0.8, 0.25),
    (0.5, 0.25),
    (0.5, 0.75),
    (0.2, 0.5),
    (0.8, 0.5),
  ];

  /// A control can take its presses in a box around the one with the focus.
  static bool _isSmall(RenderObject target, Rect rect) =>
      target is RenderBox && target is! RenderView && target.hasSize && target.size.height <= rect.height + 48;

  /// The point is in each scroll view around the control.
  static bool _isInViews(RenderObject box, Offset point) {
    for (var place = box.parent; place != null; place = place.parent) {
      if (place is! RenderAbstractViewport || place is! RenderBox) continue;
      final view = place as RenderBox;
      if (!(view.localToGlobal(Offset.zero) & view.size).contains(point)) return false;
    }
    return true;
  }

  static bool _isIn(RenderObject? child, RenderObject parent) {
    for (var place = child; place != null; place = place.parent) {
      if (place == parent) return true;
    }
    return false;
  }

  static String _text(Rect rect) =>
      '${rect.left.round()}, ${rect.top.round()}, ${rect.width.round()} x ${rect.height.round()}';

  bool _shows(Widget widget) => switch (widget) {
    FocusRing(:final show) => show,
    FieldBox(:final focused) => focused,
    DecoratedBox(:final BoxDecoration decoration) =>
      (decoration.boxShadow ?? const []).any((shadow) => shadow.spreadRadius > 0 && _isSoftRing(shadow.color)) ||
          switch (decoration.border) {
            Border(:final top) => _isRing(top.color),
            _ => false,
          },
    _ => false,
  };

  bool _isRing(Color color) => color.toARGB32() == _colors.ring.toARGB32();

  /// The soft ring of a field, of a field with an error, or the ring of a composer.
  bool _isSoftRing(Color color) =>
      [_colors.ring, _colors.accentSoft, _colors.dangerSoft].any((other) => other.toARGB32() == color.toARGB32());

  bool _hasRing(FocusNode node) {
    final element = node.context! as Element;
    _colors = element.mono.color;
    var isFound = false;
    void visit(Element child) {
      if (isFound) return;
      isFound = _shows(child.widget);
      if (!isFound) child.visitChildElements(visit);
    }

    visit(element);
    if (isFound) return true;
    element.visitAncestorElements((parent) {
      isFound = _shows(parent.widget);
      return !isFound;
    });
    if (isFound || _draws(element.findRenderObject())) return true;
    // The part with the focus and the part with the ring can be two parts of a stack.
    void visitNear(Element child) {
      if (isFound) return;
      if (_shows(child.widget)) {
        final box = child.renderObject;
        isFound = box is RenderBox && box.hasSize && (box.localToGlobal(Offset.zero) & box.size).overlaps(node.rect);
      }
      if (!isFound) child.visitChildElements(visitNear);
    }

    visitNear(tester.binding.rootElement!);
    return isFound;
  }

  /// A text and a chart draw the ring themselves. Then it is in the picture of the control or of one of the two around it.
  bool _draws(RenderObject? object) {
    var place = object;
    for (var step = 0; step < 12 && place != null && place is! RenderView; step++) {
      if (step == 0 || place is RenderCustomPaint || '${place.runtimeType}'.contains('Link')) {
        final canvas = TestRecordingCanvas();
        try {
          place.paint(TestRecordingPaintingContext(canvas), Offset.zero);
        } on Object {
          return false;
        }
        for (final call in canvas.invocations) {
          if (call.invocation.positionalArguments.whereType<Paint>().any((paint) => _isRing(paint.color))) return true;
        }
      }
      place = place.parent;
    }
    return false;
  }

  /// The name of the smallest part of the page at this place, for a control that does not tell its focus.
  String? _nameAt(Rect rect) {
    String? name;
    var smallest = double.infinity;
    void visit(SemanticsNode node, Matrix4 parent) {
      final transform = node.transform == null ? parent : parent.multiplied(node.transform!);
      final place = MatrixUtils.transformRect(transform, node.rect);
      final text = Stop._nameOf(node);
      if (text != null && !node.isMergedIntoParent && place.contains(rect.center)) {
        final area = place.width * place.height;
        if (area <= smallest) (name, smallest) = (text, area);
      }
      node.visitChildren((child) {
        visit(child, transform);
        return true;
      });
    }

    final root = tester.binding.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root, Matrix4.identity());
    return name;
  }

  /// The node of the control with the focus, as a screen reader gets it.
  SemanticsNode? focusedSemantics() {
    SemanticsNode? found;
    bool visit(SemanticsNode node) {
      if (node.flagsCollection.isFocused == Tristate.isTrue) found = node;
      node.visitChildren(visit);
      return true;
    }

    final root = tester.binding.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
    var node = found;
    while (node != null && node.isMergedIntoParent) {
      node = node.parent;
    }
    return node;
  }
}
