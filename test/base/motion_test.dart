import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/cross_fade.dart';
import 'package:monorithm_ui/src/base/held_size.dart';
import 'package:monorithm_ui/src/base/motion.dart';
import 'package:monorithm_ui/src/base/press_scale.dart';
import 'package:monorithm_ui/src/base/reveal.dart';
import 'package:monorithm_ui/src/theme/mono_theme.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../common/common_tests.dart';

void main() {
  test('the time grows with the travel and has a maximum', () {
    const mono = MonoTokens();
    expect(travelTime(mono, 0), const Duration(milliseconds: 150));
    expect(travelTime(mono, 100), greaterThan(travelTime(mono, 50)));
    expect(travelTime(mono, 100000), mono.timing.max);
    expect(travelTime(mono, double.nan), const Duration(milliseconds: 150));
    expect(travelTime(mono, 200, expressive: true), greaterThan(travelTime(mono, 200)));
  });

  Widget spring(double value, List<double> values, {bool animate = true}) => Builder(
    builder: (context) => SpringValue(
      value: value,
      animate: animate,
      spring: context.mono.spring.control,
      builder: (context, value, _) {
        values.add(value);
        return const SizedBox();
      },
    ),
  );

  testWidgets('a spring goes to its target, and a new target keeps the velocity', (tester) async {
    final values = <double>[];
    await tester.pumpMono(spring(0, values));
    await tester.pumpMono(spring(1, values), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    final middle = values.last;
    expect(middle, inExclusiveRange(0, 1));
    await tester.pumpMono(spring(0, values), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(values.last, greaterThan(middle - 0.05), reason: 'No jump');
    await tester.pumpAndSettle();
    expect(values.last, 0);
  });

  testWidgets('a value that follows a finger changes at once, also in the middle of a motion', (tester) async {
    final values = <double>[];
    await tester.pumpMono(spring(0, values));
    await tester.pumpMono(spring(1, values), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    values.clear();
    await tester.pumpMono(spring(0.4, values, animate: false), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(values.last, 0.4);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpMono(spring(1, values), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(values.last, inExclusiveRange(0.4, 1), reason: 'The next motion starts at this value');
    await tester.pumpAndSettle();
  });

  testWidgets('with reduced motion, a spring value changes at once', (tester) async {
    final values = <double>[];
    const around = Around(reducedMotion: true);
    await tester.pumpMono(spring(0, values), around: around);
    values.clear();
    await tester.pumpMono(spring(1, values), around: around);
    expect(values.toSet(), {1});
  });

  test('a color between two colors counts each one with its opacity, as in a browser', () {
    const light = Color(0xfff0f0f0), dark = Color(0xff303030);
    // Nothing is often a light color with no opacity. Only the opacity of the dark fill changes.
    for (final t in [0.1, 0.5, 0.9]) {
      expect(mixColor(light.withValues(alpha: 0), dark, t), isSameColorAs(dark.withValues(alpha: t)));
      expect(mixColor(dark, light.withValues(alpha: 0), t), isSameColorAs(dark.withValues(alpha: 1 - t)));
      expect(mixColor(light, dark, t), isSameColorAs(Color.lerp(light, dark, t)!));
      expect(mixColor(null, dark, t), isSameColorAs(dark.withValues(alpha: t)));
    }
    final soft = light.withValues(alpha: 0.25);
    expect(mixColor(soft, dark, 0.5)!.a, closeTo(0.625, 0.001));
    expect(mixColor(soft, dark, 0.5)!.r, closeTo((light.r * 0.125 + dark.r * 0.5) / 0.625, 0.001));
    for (final (a, b) in [
      (light, dark),
      (soft, dark),
      (light.withValues(alpha: 0), dark),
      (soft, soft),
      (dark, soft),
    ]) {
      expect(mixColor(a, b, 0), isSameColorAs(a));
      expect(mixColor(a, b, 1), isSameColorAs(b));
    }
    expect(mixColor(null, null, 0.5), isNull);
  });

  test('a box between two boxes has the same rule for its fill and for each side of its border', () {
    const light = Color(0xfff0f0f0), dark = Color(0xff303030);
    final nothing = light.withValues(alpha: 0);
    BoxDecoration box(Color color, BoxBorder border) => BoxDecoration(color: color, border: border);
    final half = dark.withValues(alpha: 0.5);
    final all = mixBox(box(nothing, Border.all(color: nothing)), box(dark, Border.all(color: dark, width: 3)), 0.5)!;
    expect(all.color, isSameColorAs(half));
    final Border(:top, :right, :bottom, :left) = all.border! as Border;
    for (final side in [top, right, bottom, left]) {
      expect(side.color, isSameColorAs(half));
      expect(side.width, 2);
    }
    // A side with no line is black, and nobody sees it.
    BorderDirectional start(BorderSide side) => BorderDirectional(start: side);
    final one = mixBox(box(dark, start(BorderSide.none)), box(dark, start(const BorderSide(color: light))), 0.5)!;
    expect((one.border! as BorderDirectional).start.color, isSameColorAs(light.withValues(alpha: 0.5)));
    expect(mixBox(null, box(dark, Border.all(color: dark)), 1), box(dark, Border.all(color: dark)));
  });

  testWidgets('a fade plays when the system turns animations off', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Widget fade(double opacity) => SmoothOpacity(opacity: opacity, child: const SizedBox.square(dimension: 10));
    double now() => tester.widget<Opacity>(find.byType(Opacity)).opacity;
    await tester.pumpMono(fade(0), around: const Around(reducedMotion: true));
    await tester.pumpMono(fade(1), around: const Around(reducedMotion: true), settle: false);
    await tester.pump(const Duration(milliseconds: 60));
    expect(now(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(now(), 1);
  });

  testWidgets('a press makes the control smaller, and not with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      Widget scale(bool pressed) => PressScale(
        pressed: pressed,
        child: const SizedBox.square(key: Key('box'), dimension: 100),
      );
      await tester.pumpMono(scale(false), around: Around(reducedMotion: reduced));
      await tester.pumpMono(scale(true), around: Around(reducedMotion: reduced));
      expect(tester.getRect(find.byKey(const Key('box'))).width, closeTo(reduced ? 100 : 97, 0.01));
    }
  });

  testWidgets('a cross-fade keeps one place, and the old content goes away', (tester) async {
    Widget fade(String text) => CrossFade(id: text, child: Text(text));
    await tester.pumpMono(fade('one'));
    await tester.pumpMono(fade('two'), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
  });

  testWidgets('a content that goes out keeps its state, and it gets no press', (tester) async {
    var builds = 0;
    Widget fade(String id) => CrossFade(
      id: id,
      child: _Counted(key: const ValueKey('content'), onStart: () => builds++),
    );
    await tester.pumpMono(fade('one'));
    await tester.pumpMono(fade('two'), settle: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(builds, 2, reason: 'One start for each content');
    expect(find.byType(_Counted).hitTestable(), findsOneWidget);
    // Back in the middle of the fade: the first content comes back with its state.
    await tester.pumpMono(fade('one'), settle: false);
    await tester.pumpAndSettle();
    expect(builds, 2);
    expect(find.byType(_Counted), findsOneWidget);
  });

  testWidgets('a change in the middle of a fade makes no jump of the opacity', (tester) async {
    Widget fade(String text) => CrossFade(id: text, child: Text(text));
    double opacityOf(String text) =>
        tester.widget<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first).opacity;
    await tester.pumpMono(fade('one'));
    await tester.pumpMono(fade('two'), settle: false);
    await tester.pump(const Duration(milliseconds: 40));
    final before = opacityOf('two');
    expect(before, inExclusiveRange(0, 1));
    await tester.pumpMono(fade('three'), settle: false);
    expect(opacityOf('two'), closeTo(before, 0.001));
    expect(opacityOf('three'), 0);
    await tester.pumpAndSettle();
    expect(opacityOf('three'), 1);
  });

  testWidgets('an icon grows from 0.8, the icon of Save from 0 with a spring, and none with reduced motion', (
    tester,
  ) async {
    for (final (pop, reduced, start, largest) in [
      (false, false, 0.8, 1.0),
      (true, false, 0.0, 1.1),
      (false, true, 1.0, 1.0),
      (true, true, 1.0, 1.0),
    ]) {
      Widget swap(bool isOn) => IconSwap(
        key: ValueKey((pop, reduced)),
        id: isOn,
        pop: pop && isOn,
        icon: SizedBox.square(key: ValueKey(isOn), dimension: 20),
      );
      double scale() => tester.getRect(find.byKey(const ValueKey(true))).width / 20;
      final around = Around(reducedMotion: reduced);
      await tester.pumpMono(swap(false), around: around);
      await tester.pumpMono(swap(true), around: around, settle: false);
      expect(scale(), closeTo(start, 0.001), reason: 'pop $pop, reduced $reduced');
      var top = 0.0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        top = scale() > top ? scale() : top;
      }
      expect(top, closeTo(largest, 0.01), reason: 'pop $pop, reduced $reduced');
      expect(scale(), closeTo(1, 0.001));
      // The icon goes out: 100 ms for Save, and 150 ms for each other icon.
      await tester.pumpMono(swap(false), around: around, settle: false);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 104));
      await tester.pump();
      expect(find.byKey(const ValueKey(true)), pop || reduced ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a spring tells its end one time, and never during a build', (tester) async {
    for (final reduced in [false, true]) {
      var ends = 0;
      late StateSetter update;
      var target = 0.0;
      await tester.pumpMono(
        StatefulBuilder(
          key: ValueKey(reduced),
          builder: (context, setState) {
            update = setState;
            return SpringValue(
              value: target,
              spring: context.mono.spring.control,
              onEnd: () => setState(() => ends++),
              builder: (_, _, _) => const SizedBox(),
            );
          },
        ),
        around: Around(reducedMotion: reduced),
      );
      update(() => target = 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      update(() => target = 0.5);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(ends, reduced ? 2 : 1, reason: 'reduced $reduced');
    }
  });

  testWidgets('a motion stops at its target when the user turns on reduced motion', (tester) async {
    final values = <double>[];
    await tester.pumpMono(spring(0, values));
    await tester.pumpMono(spring(1, values), settle: false);
    await tester.pump(const Duration(milliseconds: 40));
    expect(values.last, lessThan(1));
    await tester.pumpMono(spring(1, values), around: const Around(reducedMotion: true), settle: false);
    expect(values.last, 1);
  });

  testWidgets('in a part that a parent hides, a value, a fade, and an icon change at once', (tester) async {
    // A popover of a hidden part stays above the page, and it has the time of its part.
    final values = <double>[];
    Widget all(double value) => TickerMode(
      enabled: false,
      child: Column(
        children: [
          spring(value, values),
          SmoothOpacity(opacity: value, child: const SizedBox()),
          CrossFade(id: value, child: Text('$value')),
        ],
      ),
    );
    await tester.pumpMono(all(0));
    await tester.pumpMono(all(1), settle: false);
    expect(values.last, 1);
    expect(tester.widgetList<Opacity>(find.byType(Opacity)).map((it) => it.opacity), everyElement(1));
    expect(find.text('0.0'), findsNothing);
    expect(find.text('1.0'), findsOne);
  });

  testWidgets('a widget can go away in the middle of each motion', (tester) async {
    Widget all(double value) => Column(
      children: [
        spring(value, []),
        SmoothOpacity(opacity: value, child: const SizedBox()),
        IconSwap(id: value, pop: true, icon: const SizedBox()),
      ],
    );
    await tester.pumpMono(all(0));
    await tester.pumpMono(all(1), settle: false);
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpMono(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('a held size keeps the box as large as the largest content', (tester) async {
    const long = Text('A much longer label'), short = Text('Label');
    await tester.pumpMono(const HeldSize(others: [long], child: short));
    final first = tester.getSize(find.byType(HeldSize));
    await tester.pumpMono(const HeldSize(others: [short], child: long));
    expect(tester.getSize(find.byType(HeldSize)), first);
  });

  testWidgets('a part opens and closes, and it fades with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      Widget part({required bool open}) =>
          Reveal(key: ValueKey(reduced), open: open, child: const SizedBox(width: 100, height: 80));
      final around = Around(reducedMotion: reduced);
      await tester.pumpMono(part(open: false), around: around);
      expect(tester.getSize(find.byType(Reveal)).height, 0);
      await tester.pumpMono(part(open: true), around: around, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final height = tester.getSize(find.byType(Reveal)).height;
      expect(height, reduced ? 80 : inExclusiveRange(0, 80));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(Reveal)).height, 80);
      await tester.pumpMono(part(open: false), around: around);
      expect(tester.getSize(find.byType(Reveal)).height, 0);
    }
  });

  testWidgets('cross fade: a change back in the middle continues from the opacity that the user sees', (tester) async {
    Widget sample(String id) => CrossFade(id: id, child: Text(id));
    double opacity(String id) =>
        tester.widget<Opacity>(find.ancestor(of: find.text(id), matching: find.byType(Opacity)).first).opacity;
    await tester.pumpMono(sample('play'));
    await tester.pumpMono(sample('pause'), settle: false);
    await tester.pump(const Duration(milliseconds: 40));
    final before = opacity('play');
    expect(before, inExclusiveRange(0.1, 1));
    await tester.pumpMono(sample('play'), settle: false);
    await tester.pump();
    expect(opacity('play'), closeTo(before, 0.1));
  });

  group('a cross-fade of a view', () {
    /// A view with [lines] parts of 40 px and its text at the top.
    Widget view(String name, {int lines = 1}) => Column(
      key: ValueKey('view $name'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [for (var line = 0; line < lines; line++) SizedBox(height: 40, child: line == 0 ? Text(name) : null)],
    );
    Widget page(String name, {int lines = 1}) => SizedBox(
      width: 300,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          MonoCrossFade(
            id: name,
            child: view(name, lines: lines),
          ),
          const SizedBox(key: Key('below'), height: 20),
        ],
      ),
    );
    Finder part(String name) => find.byKey(ValueKey('view $name'));

    testWidgets('it does not slide, and the two views keep their widths and their heights', (tester) async {
      await tester.pumpMono(page('one', lines: 5));
      final before = tester.getRect(part('one'));
      expect(before.size, const Size(300, 200));
      await tester.pumpMono(page('two'), settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      expect(tester.takeException(), isNull, reason: 'the old view is higher than the new one');
      expect(tester.getRect(part('two')).size, const Size(300, 40));
      expect(tester.getRect(part('one')).size, before.size);
      expect(tester.getTopLeft(part('one')), tester.getTopLeft(part('two')));
      expect(tester.getTopLeft(find.byKey(const Key('below'))), tester.getBottomLeft(part('two')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(part('one'), findsNothing);
    });

    testWidgets('a view in a box with a limited height gets this height', (tester) async {
      Widget box(String name) => SizedBox(
        width: 300,
        height: 200,
        child: MonoCrossFade(
          id: name,
          child: ListView(key: ValueKey('view $name'), children: [Text(name)]),
        ),
      );
      await tester.pumpMono(box('one'));
      expect(tester.getSize(part('one')), const Size(300, 200));
      await tester.pumpMono(box('two'), settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      expect([
        for (final name in ['one', 'two']) tester.getSize(part(name)),
      ], everyElement(const Size(300, 200)));
      await tester.pumpAndSettle();
    });

    testWidgets('only the new view gets a press and is there for a screen reader', (tester) async {
      await tester.pumpMono(page('one'));
      await tester.pumpMono(page('two'), settle: false);
      await tester.pump(const Duration(milliseconds: 75));
      expect(find.text('one').hitTestable(), findsNothing);
      expect(find.text('two').hitTestable(), findsOneWidget);
      expect(find.semantics.byLabel('one'), findsNothing);
      expect(find.semantics.byLabel('two'), findsOne);
      await tester.pumpAndSettle();
    });

    testWidgets('a change of a view that had no layout until now gives no error', (tester) async {
      Widget covered(String name) => Overlay(
        key: ValueKey(name),
        initialEntries: [
          OverlayEntry(
            maintainState: true,
            builder: (_) => _Switches(key: const Key('switches'), view: view),
          ),
          OverlayEntry(opaque: true, builder: (_) => const SizedBox.expand()),
        ],
      );
      await tester.pumpMono(SizedBox.square(dimension: 300, child: covered('covered')));
      tester.state<_SwitchesState>(find.byType(_Switches, skipOffstage: false)).change('two');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('one', skipOffstage: false), findsNothing);
      expect(find.text('two', skipOffstage: false), findsOneWidget);
    });

    testWidgets('a photo that is in the two views can go to the next page during the fade', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      Widget photo(String view) => Hero(tag: 'photo', child: Text(view));
      await tester.pumpMono(
        SizedBox.square(
          dimension: 300,
          child: HeroControllerScope(
            controller: HeroController(),
            child: Navigator(
              key: navigator,
              onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => _Switches(view: photo)),
            ),
          ),
        ),
      );
      tester.state<_SwitchesState>(find.byType(_Switches)).change('two');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => photo('page')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
    });
  });
}

/// A view that a test changes.
class _Switches extends StatefulWidget {
  const _Switches({super.key, required this.view});

  final Widget Function(String name) view;

  @override
  State<_Switches> createState() => _SwitchesState();
}

class _SwitchesState extends State<_Switches> {
  String _name = 'one';

  void change(String name) => setState(() => _name = name);

  @override
  Widget build(BuildContext context) => MonoCrossFade(id: _name, child: widget.view(_name));
}

class _Counted extends StatefulWidget {
  const _Counted({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xff000000), child: SizedBox.square(dimension: 40));
}
