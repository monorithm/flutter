import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/anchored_surface.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/components/avatar/avatar.dart';
import 'package:monorithm_ui/src/components/avatar/avatar_face.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import '../../common/sample_image.dart';

// n/a avatar/forced-colors: Flutter has no forced colors.
// n/a avatar/seller-line: MonoIdentityLine is the seller line. Its tests have these values.

const _hebrewName = '\u05d3\u05e0\u05d4 \u05dc\u05d5\u05d9';
const _people = [
  MonoAvatarItem(name: 'Karim'),
  MonoAvatarItem(name: 'Efua'),
  MonoAvatarItem(name: 'Yaw'),
  MonoAvatarItem(name: 'Sam'),
];

/// A photo that does not load.
class _Broken extends ImageProvider<_Broken> {
  const _Broken();

  @override
  Future<_Broken> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Broken key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Future.error('No photo'));
}

void main() {
  const sides = {MonoAvatarSize.xs: 24.0, MonoAvatarSize.sm: 32.0, MonoAvatarSize.md: 40.0, MonoAvatarSize.lg: 56.0};
  AvatarFace face(WidgetTester tester, [int index = 0]) =>
      tester.widgetList<AvatarFace>(find.byType(AvatarFace)).elementAt(index);
  RenderParagraph text(WidgetTester tester, String words) => tester.renderObject(find.text(words));

  /// The size of [words] after the text size of the user.
  double shown(WidgetTester tester, String words) {
    final paragraph = text(tester, words);
    return paragraph.textScaler.scale(paragraph.text.style!.fontSize!);
  }

  /// The corners of the letters are in the circle around the box of [words]. The letters are capitals, thus their height is
  /// 73 % of the size.
  void expectInCircle(WidgetTester tester, String words, double side, {String? reason}) {
    final paragraph = text(tester, words);
    final width = paragraph.getMaxIntrinsicWidth(double.infinity);
    final height = shown(tester, words) * 0.73;
    expect(Offset(width / 2, height / 2).distance, lessThanOrEqualTo(side / 2), reason: reason);
    expect(paragraph.didExceedMaxLines, isFalse, reason: reason);
  }

  testWidgets('avatar/role avatar/name avatar/decorative: one image with the name, or nothing', (tester) async {
    await tester.pumpMono(const MonoAvatar(name: 'Ama Mensah'));
    expect(tester.getSemantics(find.byType(MonoAvatar)), isSemantics(label: 'Ama Mensah', isImage: true));
    expect(tester.spoken(), ['Ama Mensah']);
    await tester.pumpMono(const MonoAvatar(name: 'Ama Mensah', decorative: true));
    expect(tester.spoken(), isEmpty);
  });

  testWidgets('avatar/shape avatar/size avatar/density: a circle or a rounded square of each size', (tester) async {
    for (final density in MonoDensity.values) {
      for (final MapEntry(key: size, value: side) in sides.entries) {
        for (final kind in MonoAvatarKind.values) {
          await tester.pumpMono(
            MonoAvatar(name: 'Sample shop', kind: kind, size: size),
            around: Around(density: density),
          );
          expect(tester.getSize(find.byType(MonoAvatar)), Size.square(side));
          final radius = kind == MonoAvatarKind.person ? side / 2 : side * 0.28;
          expect(face(tester).corners.topLeft.x, moreOrLessEquals(radius));
          expect(tester.widget<ClipRRect>(find.byType(ClipRRect)).borderRadius, face(tester).corners);
        }
      }
    }
  });

  testWidgets('avatar/photo: the photo fills the shape with a crop', (tester) async {
    await tester.pumpMono(const MonoAvatar(name: 'Sam Rivera', image: SampleImage(1, height: 400)));
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.cover);
    expect(tester.getSize(find.byType(Image)), const Size.square(40));
    expect(find.text('SR'), findsNothing);
  });

  testWidgets('avatar/fallback: the initials show with no photo and with a photo that does not load', (tester) async {
    await tester.pumpMono(const MonoAvatar(name: 'Sam Rivera', image: _Broken()));
    expect(tester.takeException(), isNull);
    expect(find.text('SR'), findsOneWidget);
    expect(face(tester).fill, tester.monoAt(find.byType(MonoAvatar)).color.selected);
    await tester.pumpMono(const MonoAvatar(name: 'Sam Rivera', image: SampleImage(1)));
    expect(find.text('SR'), findsNothing);
    await tester.pumpMono(const MonoAvatar(name: 'Alex Kim'));
    expect(find.text('AK'), findsOneWidget);
  });

  test('avatar/initials: the first letter of the first word and of the last word', () {
    expect(avatarInitials('Ama Mensah'), 'AM');
    expect(avatarInitials('sam lee rivera'), 'SR');
    expect(avatarInitials('Sam'), 'S');
    expect(avatarInitials('  '), '');
    expect(avatarInitials('(Sam) "Rivera"'), 'SR');
    expect(avatarInitials('E\u0301mile Zola'), 'E\u0301Z');
    expect(avatarInitials(_hebrewName), '\u05d3\u05dc');
  });

  testWidgets('avatar/initials-style: the size, the weight, and the color', (tester) async {
    for (final (size, points) in [
      (MonoAvatarSize.xs, 10.0),
      (MonoAvatarSize.sm, 12.0),
      (MonoAvatarSize.md, 14.0),
      (MonoAvatarSize.lg, 18.0),
    ]) {
      for (final density in MonoDensity.values) {
        await tester.pumpMono(
          MonoAvatar(name: 'Sam Rivera', size: size),
          around: Around(density: density),
        );
        final mono = tester.monoAt(find.byType(MonoAvatar));
        final style = text(tester, 'SR').text.style!;
        expect((style.fontSize, style.letterSpacing), (points, 0.0));
        expect((style.fontWeight, style.color), (mono.fontWeight.strong, mono.color.fg2));
        final center = tester.getCenter(find.text('SR')) - tester.getCenter(find.byType(MonoAvatar));
        expect(center.distance, lessThan(0.51));
      }
    }
  });

  testWidgets('avatar/user-size: the initials stop at 45 % and a long count at 37.5 %, and no letter is cut', (
    tester,
  ) async {
    for (final textSize in [1.0, 2.0, 3.0]) {
      final around = Around(textSize: textSize);
      Widget bold(BuildContext context, Widget? page) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(boldText: true), child: page!);
      for (final MapEntry(key: size, value: side) in sides.entries) {
        final reason = '${size.name} $textSize';
        await tester.pumpMono(
          MonoAvatar(name: 'Mia Weber', size: size),
          around: around,
          builder: bold,
        );
        expect(shown(tester, 'MW'), lessThanOrEqualTo(side * 0.45 + 0.001), reason: reason);
        expect(tester.getSize(find.byType(MonoAvatar)), Size.square(side));
        expectInCircle(tester, 'MW', side, reason: reason);
        await tester.pumpMono(
          MonoAvatarGroup(items: _people, total: 126, size: size),
          around: around,
        );
        expect(shown(tester, '\u2066+123\u2069'), lessThanOrEqualTo(side * 0.375 + 0.001), reason: reason);
        expectInCircle(tester, '\u2066+123\u2069', side, reason: reason);
      }
      await tester.pumpMono(
        MonoAvatarButton(name: 'Mia Weber', onPressed: () {}),
        around: around,
        builder: bold,
      );
      expectInCircle(tester, 'MW', 44, reason: 'button $textSize');
      if (textSize == 3) expect(shown(tester, 'MW'), moreOrLessEquals(44 * 0.45));
    }
  });

  testWidgets('avatar/ring: a ring of 1 px above the photo', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpMono(
        const MonoAvatar(name: 'Sam Rivera'),
        around: Around(brightness: brightness),
      );
      final color = tester.monoAt(find.byType(MonoAvatar)).color.avatarRing;
      expect(face(tester).ring, Border.all(color: color));
      final box = find.descendant(of: find.byType(AvatarFace), matching: find.byType(DecoratedBox));
      expect(tester.widget<DecoratedBox>(box.first).position, DecorationPosition.foreground);
    }
  });

  testWidgets('avatar/group avatar/count: three avatars, then the number of the others', (tester) async {
    await tester.pumpMono(const MonoAvatarGroup(items: _people, total: 6));
    expect(find.byType(AvatarFace), findsNWidgets(4));
    expect(find.text('\u2066+3\u2069'), findsOneWidget);
    final mono = tester.monoAt(find.byType(MonoAvatarGroup));
    expect(face(tester, 3).fill, mono.color.pressed);
    expect({for (var i = 0; i < 4; i++) face(tester, i).side}, {40.0});
    expect(shown(tester, '\u2066+3\u2069'), shown(tester, 'K'));
    await tester.pumpMono(const MonoAvatarGroup(items: _people));
    expect(find.text('\u2066+1\u2069'), findsOneWidget);
    await tester.pumpMono(MonoAvatarGroup(items: _people.take(2).toList()));
    expect(find.byType(AvatarFace), findsNWidgets(2));
    await tester.pumpMono(const MonoAvatarGroup(items: []));
    expect(tester.takeException(), isNull);
  });

  testWidgets('avatar/group-overlap avatar/direction: 8 px over the item before, from the start side', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpMono(
        const MonoAvatarGroup(items: _people),
        around: Around(direction: direction),
      );
      final faces = [for (var i = 0; i < 4; i++) tester.getRect(find.byType(AvatarFace).at(i))];
      for (var i = 1; i < 4; i++) {
        final overlap = direction == TextDirection.ltr
            ? faces[i - 1].right - faces[i].left
            : faces[i].right - faces[i - 1].left;
        expect(overlap, 8);
      }
      expect(tester.getSize(find.byType(MonoAvatarGroup)).width, 40 + 3 * 32);
    }
    final ring = tester.widget<DecoratedBox>(
      find.ancestor(of: find.byType(AvatarFace).first, matching: find.byType(DecoratedBox)).first,
    );
    final color = tester.monoAt(find.byType(MonoAvatarGroup)).color.surface;
    expect(
      (ring.decoration as BoxDecoration).border,
      Border.all(color: color, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
    );
    expect(face(tester).ring, isNull, reason: 'The ring of the group replaces the ring of the avatar');
  });

  testWidgets('avatar/group-name: one image with the names and the count', (tester) async {
    await tester.pumpMono(const MonoAvatarGroup(items: _people, total: 6, noun: 'followers'));
    expect(tester.spoken(), ['Karim, Efua, Yaw, and 3 more followers']);
    expect(tester.semanticsOf(find.byType(MonoAvatarGroup)).flagsCollection.isImage, isTrue);
    await tester.pumpMono(const MonoAvatarGroup(items: _people, total: 1503));
    expect(tester.spoken(), ['Karim, Efua, Yaw, and 1,500 more']);
    expect(find.text('\u2066+1.5K\u2069'), findsOneWidget);
    await tester.pumpMono(const MonoAvatarGroup(items: _people, semanticLabel: 'The team'));
    expect(tester.spoken(), ['The team']);
  });

  testWidgets('avatar/not-a-control: an avatar gets no focus and emits no moment', (tester) async {
    final moments = await tester.pumpMono(
      const Row(
        children: [
          MonoAvatar(name: 'Sam'),
          MonoAvatarGroup(items: _people),
        ],
      ),
    );
    await tester.tap(find.byType(MonoAvatar));
    await tester.tap(find.byType(MonoAvatarGroup));
    expect(moments, isEmpty);
    expect(find.descendant(of: find.byType(Row), matching: find.byType(Focus)), findsNothing);
  });

  testWidgets('avatar/button avatar/button-initials avatar/target: the size of a medium button', (tester) async {
    for (final (density, side, points) in [(MonoDensity.pointer, 32.0, 12.0), (MonoDensity.touch, 44.0, 13.0)]) {
      await tester.pumpMono(
        MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}),
        around: Around(density: density),
      );
      final mono = tester.monoAt(find.byType(MonoAvatarButton));
      expect(tester.getSize(find.byType(AvatarFace)), Size.square(side));
      expect(tester.getSize(find.byType(MonoAvatarButton)).width, greaterThanOrEqualTo(mono.size.targetMin));
      expect(face(tester).fill, mono.color.bg);
      expect(face(tester).corners.topLeft.x, side / 2);
      expect(shown(tester, 'SR'), points);
    }
  });

  testWidgets('avatar/button-role: a button with the name Account, and its menu is open or closed', (tester) async {
    for (final expanded in [false, true]) {
      await tester.pumpMono(MonoAvatarButton(name: 'Sam Rivera', expanded: expanded, onPressed: () {}));
      expect(
        tester.getSemantics(find.byType(MonoAvatarButton)),
        isSemantics(
          label: 'Account',
          value: expanded ? 'Open' : 'Closed',
          isButton: true,
          hasExpandedState: true,
          isExpanded: expanded,
          hasTapAction: true,
        ),
      );
    }
  });

  testWidgets('avatar/keyboard: Enter opens the menu, and Escape closes it and moves the focus back', (tester) async {
    final controller = MonoOverlayController();
    addTearDown(controller.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    final moments = await tester.pumpMono(
      AnchoredSurface(
        controller: controller,
        source: 'menu',
        surface: (context) => const SizedBox(width: 100, height: 100),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => MonoAvatarButton(
            name: 'Sam Rivera',
            focusNode: node,
            expanded: controller.isOpen,
            onPressed: controller.toggle,
          ),
        ),
      ),
    );
    await tester.tab();
    expect(node.hasPrimaryFocus, isTrue);
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(controller.isOpen, isFalse);
      expect(node.hasPrimaryFocus, isTrue);
    }
    expect(moments.where((event) => event.source == 'avatar'), List.filled(2, moment(MonoMoment.press, 'avatar')));
    expect(moments, contains(moment(MonoMoment.open, 'menu')));
  });

  testWidgets('avatar/hover: a mouse changes the color of the ring in 150 ms', (tester) async {
    await tester.pumpMono(MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}));
    final color = tester.monoAt(find.byType(MonoAvatarButton)).color;
    Color ring() {
      final boxes = tester.widgetList<DecoratedBox>(
        find.descendant(of: find.byType(MonoAvatarButton), matching: find.byType(DecoratedBox)),
      );
      return ((boxes.first.decoration as BoxDecoration).border! as Border).top.color;
    }

    expect(ring(), color.avatarRing);
    await tester.hover(find.byType(MonoAvatarButton));
    await tester.pump(const Duration(milliseconds: 75));
    expect(ring(), isNot(anyOf(color.avatarRing, color.lineStrong)));
    await tester.pump(const Duration(milliseconds: 76));
    expect(ring(), color.lineStrong);
  });

  testWidgets('avatar/press avatar/motion: the button scales to 0.96, and not with reduced motion', (tester) async {
    double scale() => tester
        .widget<Transform>(find.descendant(of: find.byType(MonoAvatarButton), matching: find.byType(Transform)).first)
        .transform
        .entry(0, 0);
    for (final reduced in [false, true]) {
      await tester.pumpMono(
        MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}),
        around: Around(reducedMotion: reduced),
      );
      final press = await tester.startGesture(tester.getCenter(find.byType(MonoAvatarButton)));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 120));
      expect(scale(), reduced ? 1 : moreOrLessEquals(0.96));
      await press.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
    }
  });

  testWidgets('avatar/focus: a key shows the ring, and a press does not', (tester) async {
    FocusRing ring() => tester.widget(find.byType(FocusRing));
    await tester.pumpMono(MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}));
    await tester.click(find.byType(MonoAvatarButton));
    await tester.pumpAndSettle();
    expect(ring().show, isFalse);
    await tester.pumpMono(MonoAvatarButton(key: UniqueKey(), name: 'Sam Rivera', onPressed: () {}));
    await tester.tab();
    expect((ring().show, ring().radius, ring().form), (true, 22.0, FocusRingForm.outside));
  });

  testWidgets('avatar/disabled avatar/state-sign: the opacity, the cause, and no action', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final moments = await tester.pumpMono(
      MonoAvatarButton(name: 'Sam Rivera', disabledReason: 'Sign in first', focusNode: node, onPressed: null),
    );
    final mono = tester.monoAt(find.byType(MonoAvatarButton));
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, mono.opacity.disabled);
    await tester.tap(find.byType(MonoAvatarButton));
    await tester.tab();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(moments, isEmpty);
    expect(tester.getSemantics(find.byType(MonoAvatarButton)), isSemantics(hint: 'Sign in first', isEnabled: false));
  });

  testWidgets('avatar/initials-direction: the initials keep the direction of their script', (tester) async {
    for (final direction in TextDirection.values) {
      for (final (name, initials, own) in [
        ('Sam Rivera', 'SR', TextDirection.ltr),
        (_hebrewName, '\u05d3\u05dc', TextDirection.rtl),
      ]) {
        await tester.pumpMono(
          MonoAvatar(name: name),
          around: Around(direction: direction),
        );
        expect(text(tester, initials).textDirection, own);
      }
    }
  });

  fingerAndMouse('avatar/moment: the button emits press at the release', (tester, press) async {
    var presses = 0;
    final moments = await tester.pumpMono(MonoAvatarButton(name: 'Sam Rivera', onPressed: () => presses++));
    await press(find.byType(MonoAvatarButton));
    expect(presses, 1);
    expect(moments, [moment(MonoMoment.press, 'avatar')]);
  });

  testWidgets('avatar/no-direct-feedback: no haptic and no sound', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpMono(MonoAvatarButton(name: 'Sam Rivera', onPressed: () {}));
    calls.clear();
    await tester.tap(find.byType(MonoAvatarButton));
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  final samples = <String, WidgetBuilder>{
    'avatars': (context) => Wrap(
      children: [
        for (final size in MonoAvatarSize.values) ...[
          MonoAvatar(name: 'Maria Wagner', size: size),
          MonoAvatarGroup(items: _people, total: 128, size: size),
        ],
        MonoAvatarButton(name: 'Maria Wagner', onPressed: () {}),
      ],
    ),
  };
  sizeTests('avatar', samples);
  targetTests('avatar', samples);
  contrastTests('avatar', samples);

  testWidgets('avatar/user-size avatar/count: a count of a thousand or more is inside its circle', (tester) async {
    final errors = <String>[];
    for (final language in ['en', 'de', 'fr', 'ar', 'hi', 'sw']) {
      for (final size in MonoAvatarSize.values) {
        for (final total in [1303, 12403, 123403]) {
          await tester.pumpMono(
            MonoAvatarGroup(
              items: const [
                MonoAvatarItem(name: 'Sam Rivera'),
                MonoAvatarItem(name: 'Alex Kim'),
                MonoAvatarItem(name: 'Robin Lee'),
              ],
              total: total,
              size: size,
            ),
            around: Around(locale: Locale(language)),
          );
          final face = find.byType(AvatarFace).last;
          // The rectangle on the screen: a long count is smaller.
          final width = tester.getRect(find.descendant(of: face, matching: find.byType(RichText))).width;
          final side = tester.getSize(face).width;
          if (width > side) errors.add('$language ${size.name} $total: ${width.round()} px in ${side.round()} px');
        }
      }
    }
    expect(errors, isEmpty);
  });
}
