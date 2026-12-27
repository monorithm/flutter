import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/kept_focus.dart';

import '../../common/common_tests.dart';

const _desktop = Around(size: Windows.desktop, density: MonoDensity.pointer);
const _phone = Around();
const _forms = [('desktop', _desktop), ('phone', _phone)];

Future<bool> _ask(
  BuildContext context, {
  String title = 'Delete this file?',
  String description = 'The file goes to the trash.',
  String confirm = 'Delete file',
  String cancel = 'Keep file',
  bool enabled = true,
  String? reason,
}) => showMonoDialog(
  context: context,
  variant: MonoDialogVariant.destructive,
  title: title,
  description: description,
  confirmLabel: confirm,
  cancelLabel: cancel,
  confirmEnabled: enabled,
  confirmDisabledReason: reason,
);

Widget _button(String name, Future<void> Function(BuildContext context) act, {Key? key}) => Builder(
  key: key,
  builder: (context) => MonoButton(onPressed: () => unawaited(act(context)), child: Text(name)),
);

Finder _find(String name) => find.widgetWithText(MonoButton, name);

/// The control or the text field that has the focus, or a word for a lost focus.
String _focus() {
  final node = FocusManager.instance.primaryFocus;
  if (node == null || node.context == null || node is FocusScopeNode) return 'lost: $node';
  String? name;
  node.context!.visitAncestorElements((element) {
    if (element.widget case MonoButton(child: Text(:final data?))) name = data;
    if (element.widget is EditableText) name = 'field';
    return name == null;
  });
  return name ?? node.debugLabel ?? 'other: $node';
}

/// Presses a control with a finger, or gives it the focus and presses Enter.
Future<void> _press(WidgetTester tester, String name, {required bool byKey}) async {
  if (byKey) {
    focusIn(tester, _find(name));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  } else {
    await tester.tap(_find(name));
  }
}

void main() {
  final title = find.text('Delete this file?');

  for (final (name, around) in _forms) {
    testWidgets('dialog/role: the role is alert dialog ($name)', (tester) async {
      await tester.pumpMono(_button('Open', _ask), around: around);
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      final roles = <SemanticsRole>{};
      void visit(SemanticsNode node) {
        roles.add(node.role);
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
      expect(roles, contains(SemanticsRole.alertDialog), reason: '$roles');
    });

    for (final byKey in [false, true]) {
      final way = byKey ? 'key' : 'finger';
      testWidgets('dialog/initial-focus dialog/return-focus: a second dialog directly after the first ($name, $way)', (
        tester,
      ) async {
        await tester.pumpMono(
          Column(
            children: [
              _button('Before', (_) async {}),
              _button('Open', (context) async {
                if (!await _ask(context) || !context.mounted) return;
                await _ask(context, title: 'Also delete the copies?', confirm: 'Delete copies', cancel: 'Keep copies');
              }),
            ],
          ),
          around: around,
        );
        await _press(tester, 'Open', byKey: byKey);
        await tester.pumpAndSettle();
        await _press(tester, 'Delete file', byKey: byKey);
        await tester.pumpAndSettle();
        expect(find.text('Also delete the copies?'), findsOneWidget);
        expect(_focus(), 'Keep copies', reason: 'the focus is in the second dialog');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Also delete the copies?'), findsNothing, reason: 'Escape closes the second dialog');
        expect(_focus(), 'Open');
      });

      testWidgets('dialog/return-focus: a dialog above a dialog ($name, $way)', (tester) async {
        late BuildContext page;
        await tester.pumpMono(
          Builder(
            builder: (context) {
              page = context;
              return Column(children: [_button('Before', (_) async {}), _button('Open', _ask)]);
            },
          ),
          around: around,
        );
        await _press(tester, 'Open', byKey: byKey);
        await tester.pumpAndSettle();
        // For example, the session ends while the dialog is open.
        unawaited(_ask(page, title: 'Sign in again?', confirm: 'Sign in', cancel: 'Leave'));
        await tester.pumpAndSettle();
        expect(_focus(), 'Leave');
        await tester.systemBack();
        await tester.pumpAndSettle();
        expect(title, findsOneWidget, reason: 'Back closes only the top dialog');
        expect(_focus(), 'Keep file');
        await tester.systemBack();
        await tester.pumpAndSettle();
        expect(_focus(), 'Open');
      });

      testWidgets('dialog/return-focus: the focus stays where the app moved it after the close ($name, $way)', (
        tester,
      ) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpMono(
          Column(
            children: [
              _button('Open', (context) async {
                await _ask(context);
                node.requestFocus();
              }),
              MonoButton(focusNode: node, onPressed: () {}, child: const Text('Next')),
            ],
          ),
          around: around,
        );
        await _press(tester, 'Open', byKey: byKey);
        await tester.pumpAndSettle();
        await _press(tester, 'Delete file', byKey: byKey);
        await tester.pumpAndSettle();
        expect(_focus(), 'Next');
      });

      for (final (time, wait) in [('late', 400), ('during the exit', 60)]) {
        testWidgets('dialog/lost-origin: the row goes away $time, after the answer of a server ($name, $way)', (
          tester,
        ) async {
          final rows = ValueNotifier(['One', 'Two', 'Three']);
          addTearDown(rows.dispose);
          await tester.pumpMono(
            FocusHome(
              child: ValueListenableBuilder(
                valueListenable: rows,
                builder: (_, names, _) => Column(
                  children: [
                    for (final row in names)
                      _button(row, key: ValueKey(row), (context) async {
                        if (!await _ask(context)) return;
                        await Future<void>.delayed(Duration(milliseconds: wait));
                        rows.value = [...rows.value]..remove(row);
                      }),
                  ],
                ),
              ),
            ),
            around: around,
          );
          await _press(tester, 'Two', byKey: byKey);
          await tester.pumpAndSettle();
          await _press(tester, 'Delete file', byKey: byKey);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
          expect(_find('Two'), findsNothing);
          // After a press, the user did not select a different row. The next Space must not press it.
          expect(_focus(), byKey ? 'Three' : 'focus home');
        });
      }

      testWidgets('dialog/lost-origin: the focus does not go to a control that does not show ($name, $way)', (
        tester,
      ) async {
        final isThere = ValueNotifier(true);
        addTearDown(isThere.dispose);
        await tester.pumpMono(
          ValueListenableBuilder(
            valueListenable: isThere,
            builder: (_, value, _) => Column(
              children: [
                _button('Before', (_) async {}),
                if (value)
                  _button('Open', (context) async {
                    if (await _ask(context)) isThere.value = false;
                  }),
                Offstage(child: _button('Hidden', (_) async {})),
              ],
            ),
          ),
          around: around,
        );
        await _press(tester, 'Open', byKey: byKey);
        await tester.pumpAndSettle();
        await _press(tester, 'Delete file', byKey: byKey);
        await tester.pumpAndSettle();
        expect(_focus(), byKey ? 'Before' : 'focus home');
      });
    }

    testWidgets('dialog/escape: a held Escape key closes only one dialog ($name)', (tester) async {
      late BuildContext page;
      await tester.pumpMono(
        Builder(
          builder: (context) {
            page = context;
            return _button('Open', _ask);
          },
        ),
        around: around,
      );
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      unawaited(_ask(page, title: 'Second'));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
      expect(title, findsOneWidget);
    });
  }

  for (final (name, before, after) in [
    ('narrow', Windows.tablet, Windows.phone),
    ('wide', Windows.phone, Windows.tablet),
  ]) {
    testWidgets('dialog/phone dialog/width dialog/focus-stays: the window gets $name while the dialog is open', (
      tester,
    ) async {
      final results = <bool>[];
      final moments = await tester.pumpMono(
        _button('Open', (context) async => results.add(await _ask(context))),
        around: Around(size: before),
      );
      await _press(tester, 'Open', byKey: true);
      await tester.pumpAndSettle();
      await tester.tab();
      expect(_focus(), 'Delete file');
      moments.clear();
      tester.view.physicalSize = after * tester.view.devicePixelRatio;
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      void isInForm() {
        final safe = tester.getRect(_find('Keep file'));
        if (after == Windows.phone) {
          expect(safe.width, 390 - 32, reason: 'It is a bottom sheet');
          expect(safe.bottom, greaterThan(780));
        } else {
          expect(safe.width, lessThan(200), reason: 'It is in the center');
          expect(safe.bottom, lessThan(800));
        }
      }

      isInForm();
      final place = tester.getRect(_find('Keep file'));
      await tester.pumpAndSettle();
      expect(tester.getRect(_find('Keep file')), place, reason: 'With no motion');
      expect(moments, isEmpty);
      expect(title, findsOneWidget);
      expect(_focus(), 'Delete file');
      expect(results, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(results, [true]);
      expect(title, findsNothing);
      expect(_focus(), 'Open');
      expect(moments.where((event) => event.moment == MonoMoment.close), hasLength(1));
    });
  }

  for (final (name, before, after) in [
    ('narrow', Windows.tablet, Windows.phone),
    ('wide', Windows.phone, Windows.tablet),
  ]) {
    testWidgets('dialog/phone dialog/width: the window gets $name, and the page removes the control that opened it', (
      tester,
    ) async {
      final results = <bool>[];
      // The page has a different layout in each window, and only one of them has the button.
      Widget page(Size window) => Column(
        children: [
          _button('Before', (_) async {}),
          if (window == before)
            MonoTheme(
              brightness: Brightness.light,
              child: _button('Open', (context) async => results.add(await _ask(context))),
            ),
        ],
      );
      await tester.pumpMono(page(before), around: Around(size: before));
      final ofPage = tester.monoAt(_find('Before')).color.raised;
      await _press(tester, 'Open', byKey: true);
      await tester.pumpAndSettle();
      await tester.tab();
      final ofOpener = tester.monoAt(title).color.raised;
      expect(ofOpener, isNot(ofPage));

      List<MonoMomentEvent> moments = [];
      // The user closes a foldable, opens it, and closes it again.
      for (final window in [after, before, after]) {
        moments = await tester.pumpMono(page(after), around: Around(size: window));
        expect(tester.takeException(), isNull);
        expect(_find('Open'), findsNothing);
        final safe = tester.getRect(_find('Keep file'));
        expect(safe.width == 390 - 32, window == Windows.phone, reason: 'The form in $window: $safe');
        expect(safe.bottom > 780, window == Windows.phone, reason: 'The form in $window: $safe');
        expect(tester.monoAt(title).color.raised, ofOpener, reason: 'The theme of the place that opened the dialog');
        expect(_focus(), 'Delete file');
        expect([results, moments], [isEmpty, isEmpty]);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(results, [true]);
      expect(title, findsNothing);
      expect(_focus(), 'Before');
      expect(moments.where((event) => event.moment == MonoMoment.close), hasLength(1));
    });
  }

  testWidgets('dialog/foldable: a device opens, and the dialog is on the side of the control that the page removed', (
    tester,
  ) async {
    addTearDown(tester.view.resetDisplayFeatures);
    for (final (alignment, isTop) in [(Alignment.topCenter, true), (Alignment.bottomCenter, false)]) {
      Widget page({required bool shows}) => Align(alignment: alignment, child: shows ? _button('Open', _ask) : null);
      tester.view.resetDisplayFeatures();
      await tester.pumpMono(page(shows: true), alignment: null);
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTRB(0, 590, 834, 610),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ];
      await tester.pumpMono(page(shows: false), around: const Around(size: Windows.tablet), alignment: null);
      final safe = tester.getRect(_find('Keep file'));
      expect(isTop ? safe.bottom <= 590 : safe.top >= 610, isTrue, reason: '$safe');
      await tester.tap(_find('Keep file'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('dialog/phone: below a second dialog, the form changes after the close of the second dialog', (
    tester,
  ) async {
    late BuildContext page;
    final results = <String>[];
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return _button('Open', (context) async => results.add('first ${await _ask(context)}'));
        },
      ),
      around: const Around(size: Windows.tablet),
    );
    await _press(tester, 'Open', byKey: true);
    await tester.pumpAndSettle();
    unawaited(_ask(page, title: 'Second', cancel: 'Leave').then((value) => results.add('second $value')));
    await tester.pumpAndSettle();
    tester.view.physicalSize = Windows.phone * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(_focus(), 'Leave');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(results, ['second false']);
    expect(tester.getSize(_find('Keep file')).width, 390 - 32);
    expect(_focus(), 'Keep file');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(results, ['second false', 'first false']);
    expect(_focus(), 'Open');
  });

  testWidgets('dialog/overflow: Page Down scrolls the text while the focus is on an action', (tester) async {
    await tester.pumpMono(
      _button('Open', (context) => _ask(context, description: 'The file goes to the trash. ' * 60)),
      around: const Around(size: Size(1000, 420), density: MonoDensity.pointer),
    );
    await _press(tester, 'Open', byKey: true);
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(title).dy, action = tester.getRect(_find('Keep file'));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title).dy, lessThan(before - 50));
    expect(tester.getRect(_find('Keep file')), action, reason: 'The actions stay');
  });

  testWidgets('dialog/confirm-action: a key and a screen reader do not wait for the end of the entrance', (
    tester,
  ) async {
    for (final byKey in [true, false]) {
      final results = <bool>[];
      await tester.pumpMono(const SizedBox());
      await tester.pumpMono(_button('Open', (context) async => results.add(await _ask(context))), around: _desktop);
      await _press(tester, 'Open', byKey: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      if (byKey) {
        await tester.tab();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } else {
        tester.semantics.tap(find.semantics.byLabel('Delete file'));
      }
      await tester.pumpAndSettle();
      expect(results, [true]);
    }
  });

  testWidgets('dialog/layer: the navigator observer of the app gets the name of the dialog', (tester) async {
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    for (final around in [_phone, _desktop]) {
      tester.view.physicalSize = around.size * tester.view.devicePixelRatio;
      await tester.pumpAndSettle();
      unawaited(
        showMonoDialog(
          context: page,
          title: 'Send this message?',
          description: 'It goes to 24 people.',
          confirmLabel: 'Send message',
          cancelLabel: 'Cancel',
          settings: const RouteSettings(name: 'send'),
        ),
      );
      await tester.pumpAndSettle();
      expect(ModalRoute.of(tester.element(_find('Cancel')))?.settings.name, 'send');
      await tester.tap(_find('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  for (final (name, size) in [('a small foldable', const Size(720, 800)), ('a large foldable', const Size(900, 800))]) {
    testWidgets('dialog/foldable: the dialog stays on one side of the fold ($name)', (tester) async {
      final middle = size.width / 2;
      await tester.pumpMono(const SizedBox(), around: Around(size: size));
      tester.view.displayFeatures = [
        DisplayFeature(
          bounds: Rect.fromLTRB(middle, 0, middle, size.height),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ];
      addTearDown(tester.view.resetDisplayFeatures);
      await tester.pumpMono(
        _button('Open', _ask),
        around: Around(size: size),
        alignment: Alignment.topLeft,
      );
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      final box = tester.getRect(_find('Delete file')).expandToInclude(tester.getRect(_find('Keep file')));
      expect(box.right <= middle || box.left >= middle, isTrue, reason: '$box, the fold is at $middle');
    });
  }

  testWidgets('dialog/initial-focus dialog/focus: an action with the focus shows in a dialog that scrolls', (
    tester,
  ) async {
    await tester.pumpMono(
      _button('Open', (context) => _ask(context, description: 'The file goes to the trash. ' * 30)),
      around: const Around(size: Size(1000, 620), density: MonoDensity.touch, textSize: 2),
    );
    focusIn(tester, _find('Open'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_focus(), 'Keep file');
    expect(tester.getRect(_find('Keep file')).bottom, lessThanOrEqualTo(620), reason: 'The safe action shows');
    await tester.tab();
    await tester.pumpAndSettle();
    expect(tester.getRect(_find('Delete file')).bottom, lessThanOrEqualTo(620));
  });

  testWidgets('dialog/disabled: a disabled action with no cause is an error of the app', (tester) async {
    late BuildContext page;
    await tester.pumpMono(
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox();
        },
      ),
    );
    Object? error;
    unawaited(_ask(page, enabled: false).then((_) {}, onError: (Object e) => error = e));
    await tester.pumpAndSettle();
    expect(error, isA<AssertionError>());
  });

  for (final (name, around) in _forms) {
    testWidgets('dialog/use: a quick double press on the control that opens the dialog does not confirm ($name)', (
      tester,
    ) async {
      final results = <bool>[];
      Widget page(Offset place) => Stack(
        children: [
          Positioned(
            left: place.dx - 40,
            top: place.dy - 20,
            child: _button('Open', (context) async => results.add(await _ask(context))),
          ),
        ],
      );
      await tester.pumpMono(page(const Offset(100, 100)), around: around, alignment: null);
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      final place = tester.getCenter(_find('Delete file'));
      await tester.tap(_find('Keep file'));
      await tester.pumpAndSettle();
      results.clear();
      // The control is at the place where the confirm action comes, for example at the bottom edge of a phone.
      await tester.pumpMono(page(place), around: around, alignment: null);
      await tester.tapAt(place);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(results, isNot(contains(true)));
    });

    testWidgets('dialog/phone-close: the dismiss gesture of a screen reader has an action ($name)', (tester) async {
      await tester.pumpMono(_button('Open', _ask), around: around);
      await tester.tap(_find('Open'));
      await tester.pumpAndSettle();
      var has = false;
      for (SemanticsNode? node = tester.nodeOf(title); node != null; node = node.parent) {
        has = has || node.getSemanticsData().hasAction(SemanticsAction.dismiss);
      }
      expect(has, isTrue, reason: 'iOS looks for the action in the element and in its parents');
    });
  }

  testWidgets('dialog/phone-close: a drag down that starts on an action closes the sheet', (tester) async {
    await tester.pumpMono(_button('Open', _ask), around: _phone);
    await tester.tap(_find('Open'));
    await tester.pumpAndSettle();
    await tester.fling(_find('Delete file'), const Offset(0, 100), 1200);
    await tester.pumpAndSettle();
    expect(title, findsNothing);
  });
}
