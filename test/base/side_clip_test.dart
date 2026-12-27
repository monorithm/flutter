import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/reveal.dart';
import 'package:monorithm_ui/src/base/side_clip.dart';

import '../common/mono_tester.dart';

void main() {
  testWidgets('side-clip: the content shows out of the sides, and not out of the top and the bottom', (tester) async {
    for (final enabled in [true, false]) {
      await tester.pumpMono(SideClip(enabled: enabled, child: const SizedBox(width: 100, height: 40)));
      final clip = tester.widget<ClipRect>(find.byType(ClipRect).last);
      expect(clip.clipBehavior, enabled ? Clip.hardEdge : Clip.none);
      expect(clip.clipper!.getClip(const Size(100, 40)), const Rect.fromLTRB(-12, 0, 112, 40));
    }
  });

  testWidgets('reveal/open-around: opens each closed part around a widget', (tester) async {
    final opened = <String>[];
    const inner = ValueKey('inner');
    Widget build({required bool isOpen}) => Reveal(
      open: true,
      onOpen: () => opened.add('outer'),
      child: Reveal(
        open: isOpen,
        keepsContent: true,
        onOpen: () => opened.add('inner'),
        child: const SizedBox(key: inner, height: 10),
      ),
    );
    await tester.pumpMono(build(isOpen: false));
    expect(Reveal.openAround(tester.element(find.byKey(inner, skipOffstage: false))), isTrue);
    expect(opened, ['inner']);
    await tester.pumpMono(build(isOpen: true));
    expect(Reveal.openAround(tester.element(find.byKey(inner))), isFalse);
    expect(opened, ['inner']);
  });
}
