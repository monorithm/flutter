import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../common/mono_tester.dart' show MonoTester;

class _Words extends MonoLocalizations {
  const _Words();
  @override
  String get commonClose => 'Schliessen';
}

class _Formats extends MonoIntlFormats {
  const _Formats(super.locale);
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => const Text('count');
}

void main() {
  final nav = GlobalKey<NavigatorState>();

  testWidgets('a text with no style in a MonoTheme has the color and the size of that theme', (tester) async {
    await tester.pumpMono(
      MonoTheme(
        brightness: Brightness.light,
        density: MonoDensity.pointer,
        child: Builder(
          builder: (context) => ColoredBox(color: context.mono.color.surface, child: const Text('part')),
        ),
      ),
    );
    final mono = tester.monoAt(find.text('part'));
    expect(mono.brightness, Brightness.light);
    final style = tester.renderObject<RenderParagraph>(find.text('part')).text.style!;
    expect(style.color, mono.color.fg);
    expect(style.fontSize, mono.fontSize.body);
  });

  testWidgets('an Icon of Flutter has the color of its theme, in a page and in a control', (tester) async {
    const glyph = Icon(IconData(0xe000));
    await tester.pumpMono(
      Column(
        children: [
          glyph,
          const MonoTheme(brightness: Brightness.light, child: glyph),
          MonoButton(variant: MonoButtonVariant.primary, onPressed: () {}, startIcon: glyph, child: const Text('go')),
        ],
      ),
    );
    Color? colorAt(int index) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.byType(Icon).at(index), matching: find.byType(RichText)),
        )
        .text
        .style!
        .color;
    expect(colorAt(0), tester.monoAt(find.byType(Icon).at(0)).color.fg);
    expect(colorAt(1), tester.monoAt(find.byType(Icon).at(1)).color.fg);
    expect(colorAt(1), isNot(colorAt(0)));
    expect(colorAt(2), tester.renderObject<RenderParagraph>(find.text('go')).text.style!.color);
    expect(tester.getSize(find.byType(Icon).at(2)), Size.square(tester.monoAt(find.text('go')).size.icon));
  });

  testWidgets('a MonoTheme with no different value keeps the text style around it, and a change keeps the state', (
    tester,
  ) async {
    const own = TextStyle(fontSize: 30, color: Color(0xFF123456));
    Widget part(Brightness? brightness) => DefaultTextStyle(
      style: own,
      textAlign: TextAlign.center,
      maxLines: 1,
      child: MonoTheme(brightness: brightness, child: const _Counter()),
    );
    await tester.pumpMono(part(null));
    TextStyle style() => tester.renderObject<RenderParagraph>(find.byType(RichText)).text.style!;
    expect(style().fontSize, 30);
    expect(tester.widget<RichText>(find.byType(RichText)).textAlign, TextAlign.center);
    tester.state<_CounterState>(find.byType(_Counter)).count = 4;
    await tester.pumpMono(part(Brightness.light));
    expect(tester.state<_CounterState>(find.byType(_Counter)).count, 4);
    expect(style().color, tester.monoAt(find.byType(_Counter)).color.fg);
  });

  testWidgets('the words of MonoWords are also in a sheet that its widgets open', (tester) async {
    late BuildContext at;
    await tester.pumpMono(
      MonoWords(
        words: const _Words(),
        child: Builder(
          builder: (c) {
            at = c;
            return const Text('x');
          },
        ),
      ),
    );
    expect(MonoLocalizations.of(at).commonClose, 'Schliessen');
    late BuildContext sheet;
    unawaited(
      showMonoSheet<void>(
        context: at,
        title: 'Sheet',
        builder: (c) {
          sheet = c;
          return const Text('content');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(MonoLocalizations.of(sheet).commonClose, 'Schliessen');
  });

  testWidgets('the formats of a MonoFormatsScope are also in a sheet that its widgets open', (tester) async {
    late BuildContext at;
    const formats = _Formats(Locale('de'));
    await tester.pumpMono(
      MonoFormatsScope(
        formats: formats,
        child: Builder(
          builder: (c) {
            at = c;
            return const Text('x');
          },
        ),
      ),
    );
    expect(MonoFormats.of(at), same(formats));
    late BuildContext sheet;
    unawaited(
      showMonoSheet<void>(
        context: at,
        title: 'Sheet',
        builder: (c) {
          sheet = c;
          return const Text('content');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(MonoFormats.of(sheet), same(formats));
  });

  testWidgets('a MonoFeedback is also in a sheet that its widgets open', (tester) async {
    late BuildContext at;
    final log = <MonoMomentEvent>[];
    await tester.pumpMono(
      MonoFeedback(
        onMoment: log.add,
        child: Builder(
          builder: (c) {
            at = c;
            return const Text('x');
          },
        ),
      ),
    );
    unawaited(
      showMonoSheet<void>(
        context: at,
        title: 'Sheet',
        builder: (c) => MonoButton(onPressed: () {}, child: const Text('go')),
      ),
    );
    await tester.pumpAndSettle();
    log.clear();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(log, isNotEmpty);
  });

  testWidgets('a press on a bar of the page operates during a cross-fade back', (tester) async {
    var presses = 0;
    await tester.pumpMono(
      Align(
        alignment: Alignment.bottomCenter,
        child: MonoButton(onPressed: () => presses++, child: const Text('bar')),
      ),
      navigatorKey: nav,
      alignment: null,
    );
    final place = tester.getCenter(find.text('bar'));
    unawaited(
      nav.currentState!.push(MonoPageRoute<void>(motion: MonoPageMotion.destination, builder: (_) => const SizedBox())),
    );
    await tester.pumpAndSettle();
    nav.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(place);
    await tester.pumpAndSettle();
    expect(presses, 1);
  });
}
