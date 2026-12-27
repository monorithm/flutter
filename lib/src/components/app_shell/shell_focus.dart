import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../app/page_shown.dart';
import '../../base/kept_focus.dart';

/// The parts of an app shell, in the sequence of Tab.
enum ShellPart {
  /// The link that goes to the content.
  skip,

  /// The app bar.
  header,

  /// The sidebar or the rail.
  navigation,

  /// The screen.
  content,

  /// The tab bar.
  tabBar,
}

/// Keeps the focus when a bar or a screen of an app shell goes away.
///
/// - A destination that shows in a different bar keeps the focus, because the bars have the same focus nodes.
/// - A destination with no place in the new bar gives the focus to the current destination.
/// - A control of an app bar that goes away with a change of the window gives it to the app bar that shows.
/// - Each other control that goes away gives it to the content.
/// - A page that opens does not take the focus from a bar.
/// - Tab goes past a page with no control.
class ShellFocus {
  /// Watches the focus. Call [dispose].
  ShellFocus({required this.layout, required this.current}) {
    FocusManager.instance.addListener(_onFocus);
  }

  /// The layout that shows now.
  final MonoLayout Function() layout;

  /// The label of the current destination.
  final String? Function() current;

  /// The node of each part. It only tells where the focus is.
  final Map<ShellPart, FocusNode> areas = {
    for (final part in ShellPart.values)
      part: FocusNode(debugLabel: 'app shell ${part.name}', canRequestFocus: false, skipTraversal: true),
  };

  /// The node of the content. It is not a Tab stop.
  final FocusNode content = FocusNode(debugLabel: 'app shell content', skipTraversal: true);

  final Map<String, FocusNode> _destinations = {};
  ({FocusNode node, ShellPart part, String? destination, MonoLayout layout})? _last;

  /// The controls that had the focus before.
  final Expando<bool> _before = Expando();
  bool _isDisposed = false;

  /// The node of a destination. It is the same one in each bar.
  FocusNode nodeOf(String id) => _destinations[id] ??= FocusNode(debugLabel: 'destination');

  /// Forgets the nodes of the destinations that went away.
  void keepOnly(Set<String> ids) {
    final gone = _destinations.keys.toSet().difference(ids);
    if (gone.isEmpty) return;
    final nodes = [for (final id in gone) _destinations.remove(id)!];
    // The controls are in the tree until the end of the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final node in nodes) {
        node.dispose();
      }
    });
  }

  /// Ends the watch.
  void dispose() {
    _isDisposed = true;
    FocusManager.instance.removeListener(_onFocus);
    for (final node in [...areas.values, content, ..._destinations.values]) {
      node.dispose();
    }
  }

  /// Gives the focus to the page that shows in the content. The keys of the keyboard then scroll this page.
  void focusContent() => _page.requestFocus();

  /// A place in the page that shows in the content.
  BuildContext? get shownPage => _page.context;

  FocusNode get _page => content.descendants.firstWhere(_isPage, orElse: () => content);

  /// True for the home of the focus in a page that shows. The pages of an inner navigator come first in the descendants.
  static bool _isPage(FocusNode node) {
    final context = node.context;
    return context != null &&
        node.canRequestFocus &&
        node.parent == node.enclosingScope &&
        FocusHome.maybeOf(context) == node &&
        isPageShown(context);
  }

  /// True for a new page in the content, or for a new navigator: no control of the page has the focus.
  bool _isEmptyPage(FocusNode node) {
    if (!node.ancestors.contains(content)) return false;
    if (node is FocusScopeNode) return node.focusedChild == null;
    final context = node.context;
    return context != null && Navigator.maybeOf(context)?.focusNode == node;
  }

  /// True when no control has the focus.
  bool _isNowhere(FocusNode? node) => node == null || content.ancestors.contains(node) || _isEmptyPage(node);

  static bool _shows(FocusNode node) => node.canRequestFocus && (node.context?.mounted ?? false);

  void _onFocus() {
    final focused = FocusManager.instance.primaryFocus;
    final last = _last;
    if (_isNowhere(focused)) {
      if (last == null) {
        // A page that opens takes the focus also when no control had it. The first Tab must go to the link of the shell.
        if (focused != null && _isEmptyPage(focused)) focused.unfocus();
        return;
      }
      if (focused != null && _isEmptyPage(focused) && last.part != ShellPart.content && _shows(last.node)) {
        // Tab goes past a page with no control. Else it never leaves the bar.
        final keys = HardwareKeyboard.instance;
        if (keys.isLogicalKeyPressed(LogicalKeyboardKey.tab)) {
          return (_besideContent(isForward: !keys.isShiftPressed) ?? last.node).requestFocus();
        }
        // A page that opens takes the focus from a bar. The bar gets it back at once.
        return last.node.requestFocus();
      }
      return _settleSoon();
    }
    final part = ShellPart.values.where((part) => areas[part]!.hasFocus).firstOrNull;
    if (part != null) {
      if (last != null && !_shows(last.node) && part != last.part && _before[focused!] == true) {
        // The control went away, and Flutter gave the focus to the one that had it before that. This is correct only for a
        // control of the content that replaces a control of a bar, in the same layout.
        if (part == ShellPart.skip || last.part == ShellPart.content || last.layout != layout()) {
          focused.unfocus();
          return _settleSoon();
        }
      }
      _before[focused!] = true;
      final destination = _destinations.entries.where((entry) => entry.value == focused).firstOrNull?.key;
      _last = (node: focused, part: part, destination: destination, layout: layout());
    } else if (focused!.ancestors.contains(content.nearestScope)) {
      _last = null;
    }
    // Else a sheet or a dialog has the focus.
  }

  /// The first control after the content, or the last one before it. At the end of the shell, it starts again.
  FocusNode? _besideContent({required bool isForward}) {
    const parts = ShellPart.values;
    final content = parts.indexOf(ShellPart.content);
    for (var step = 1; step < parts.length; step++) {
      final part = parts[(content + (isForward ? step : -step)) % parts.length];
      final controls = readingOrder(areas[part]!.traversalDescendants.where((node) => node is! FocusScopeNode));
      if (controls.isNotEmpty) return isForward ? controls.first : controls.last;
    }
    return null;
  }

  /// First, the parts of the page and an `autofocus` can take the focus.
  void _settleSoon() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => scheduleMicrotask(() => scheduleMicrotask(() => scheduleMicrotask(_settle))))
    ..ensureVisualUpdate();

  void _settle() {
    final last = _last;
    final focused = FocusManager.instance.primaryFocus;
    if (_isDisposed || last == null || !_isNowhere(focused) || content.context == null) return;
    _last = null;
    // A press on an empty place, or the app, took the focus away. The control still shows.
    if (_shows(last.node) && !(focused != null && _isEmptyPage(focused))) return;
    final next = switch (last.part) {
      ShellPart.navigation || ShellPart.tabBar => [
        last.destination,
        current(),
      ].map((id) => _destinations[id]).nonNulls.where(_shows).firstOrNull,
      // A control that the app removes, for example Back, comes with a new screen.
      ShellPart.header when last.layout != layout() => readingOrder(
        areas[ShellPart.header]!.traversalDescendants,
      ).firstOrNull,
      _ => null,
    };
    next == null ? focusContent() : next.requestFocus();
  }
}
