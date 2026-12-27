import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/field_value.dart';
import 'package:monorithm_ui/src/base/focus_ring.dart';
import 'package:monorithm_ui/src/base/reveal.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/components/action_bar/action_bar.dart';
import 'package:monorithm_ui/src/components/bottom_sheet/bottom_sheet.dart';
import 'package:monorithm_ui/src/components/button/button.dart';
import 'package:monorithm_ui/src/components/checkbox/checkbox.dart';
import 'package:monorithm_ui/src/components/code_entry/code_entry.dart';
import 'package:monorithm_ui/src/components/form/form.dart';
import 'package:monorithm_ui/src/components/form/form_controller.dart' show engineOf;
import 'package:monorithm_ui/src/components/form/form_summary.dart';
import 'package:monorithm_ui/src/components/locale_picker/locale_picker.dart';
import 'package:monorithm_ui/src/components/radio_group/radio_group.dart';
import 'package:monorithm_ui/src/components/text/text.dart';
import 'package:monorithm_ui/src/components/text_field/text_field.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';
import 'form_tester.dart';

// n/a form/browser-errors: there is no browser. The app finds the errors, and the other tests show them.
// n/a form/tv: this package has no TV.
// n/a form/car: this package has no car display.
// n/a form/watch: this package has no watch.
// n/a form/xr: this package has no headset.

const _noName = 'Enter your name.';
const _noEmail = 'Enter an email address.';

String? _name(String value) => value.isEmpty ? _noName : null;
String? _email(String value) => value.contains('@') ? null : _noEmail;

void main() {
  MonoTextField name({String? error, FocusNode? focusNode, TextEditingController? controller}) => MonoTextField(
    label: 'Name',
    name: 'name',
    validator: _name,
    error: error,
    focusNode: focusNode,
    controller: controller,
  );
  const email = MonoTextField(label: 'Email', name: 'email', validator: _email);
  MonoRadioGroup<String> plan() => MonoRadioGroup<String>(
    label: 'Plan',
    name: 'plan',
    validator: (value) => value == null ? 'Select a plan.' : null,
    options: const [
      MonoRadioGroupOption(value: 'week', label: 'Each week'),
      MonoRadioGroupOption(value: 'month', label: 'Each month'),
    ],
  );
  MonoCheckbox owner() =>
      MonoCheckbox(label: 'My account', name: 'owner', validator: (value) => value ? null : 'Confirm the account.');

  Widget form({
    MonoFormSubmit? onSubmit,
    List<Widget>? children,
    MonoFormErrors? Function(MonoFormData)? validator,
    MonoFormController? controller,
    bool Function()? onReset,
    List<Widget> secondary = const [],
    bool? scrolls,
    String? semanticLabel,
  }) => MonoForm(
    controller: controller,
    onSubmit: onSubmit ?? (_) => null,
    validator: validator,
    onReset: onReset,
    secondary: secondary,
    scrolls: scrolls,
    semanticLabel: semanticLabel,
    children: children ?? [name(), email, plan(), owner()],
  );

  group('the column', () {
    for (final (density, gap) in [(MonoDensity.pointer, 16.0), (MonoDensity.touch, 20.0)]) {
      testWidgets('form/column form/section-look form/section: the width, the gaps, and the titles, ${density.name}', (
        tester,
      ) async {
        await show(
          tester,
          form(
            children: [
              const MonoFormSection(
                title: 'Account',
                description: 'The payouts go here.',
                children: [
                  MonoTextField(label: 'Name'),
                  MonoTextField(label: 'Email'),
                ],
              ),
              Builder(
                builder: (_) => const MonoFormSection(
                  title: 'Delivery',
                  headingLevel: 3,
                  children: [MonoTextField(label: 'Note')],
                ),
              ),
            ],
          ),
          around: Around(size: const Size(1024, 1200), density: density),
        );
        final fields = [for (var i = 0; i < 3; i++) tester.getRect(find.byType(MonoTextField).at(i))];
        expect(fields[0].width, 560);
        expect(fields[1].top - fields[0].bottom, gap);
        final mono = tester.monoAt(find.byType(MonoForm));
        final title = tester.getRect(find.text('Account'));
        final text = tester.getRect(find.text('The payouts go here.'));
        expect((text.top - title.bottom, fields[0].top - text.bottom), (6, gap));
        expect(tester.getRect(find.text('Delivery')).top - fields[1].bottom, 32);
        TextStyle style(String words) =>
            tester.widget<RichText>(find.descendant(of: find.text(words), matching: find.byType(RichText))).text.style!;
        expect(style('Account').fontSize, mono.fontSize.title3);
        expect((style('Account').fontWeight, style('Account').color), (mono.fontWeight.strong, mono.color.fgStrong));
        expect(
          (style('The payouts go here.').fontSize, style('The payouts go here.').color),
          (mono.fontSize.small, mono.color.fgMuted),
        );
        for (final (words, level) in [('Account', 2), ('Delivery', 3)]) {
          expect(tester.getSemantics(find.text(words)).getSemanticsData().headingLevel, level);
        }
      });
    }

    testWidgets('form/section-look text/user-size: the title takes 60 % of the change of the text size', (
      tester,
    ) async {
      // At 200 %, the title has the size of the body text.
      for (final (textSize, size) in [(1.1, 17 * 1.06), (2.0, 16 * 2.0)]) {
        await show(
          tester,
          form(
            children: const [
              MonoFormSection(
                title: 'Account',
                children: [MonoTextField(label: 'Name')],
              ),
            ],
          ),
          around: Around(textSize: textSize),
        );
        final shown = tester.renderObject<RenderParagraph>(find.text('Account'));
        expect(shown.textScaler.scale(shown.text.style!.fontSize!), moreOrLessEquals(size));
      }
    });

    testWidgets('form/actions: a line above the bar, and the primary action at the end side', (tester) async {
      await show(
        tester,
        form(
          secondary: [MonoButton(onPressed: () {}, child: const Text('Cancel'))],
        ),
      );
      final bar = tester.getRect(find.byType(MonoActionBar));
      final line = tester.getRect(
        find.byWidgetPredicate(
          (it) => it is ColoredBox && it.color == tester.monoAt(find.byType(MonoForm)).color.lineSubtle,
        ),
      );
      expect((line.height, bar.top - line.bottom, line.width), (1, 18, 560));
      expect(tester.getRect(save()).right, 560);
      expect(tester.getRect(find.widgetWithText(MonoButton, 'Cancel')).right, lessThan(tester.getRect(save()).left));
      expect(tester.widget<MonoButton>(save()).variant, MonoButtonVariant.primary);
    });

    testWidgets('form/actions-phone: a column at the bottom edge, above the keyboard and below the field', (
      tester,
    ) async {
      Widget page() => form(
        children: [for (var i = 0; i < 12; i++) MonoTextField(label: 'Field $i')],
        secondary: [MonoButton(onPressed: () {}, child: const Text('Cancel'))],
      );
      await show(tester, page(), around: const Around());
      Rect button() => tester.getRect(save());
      expect((button().width, button().bottom < 844, button().bottom > 700), (390, true, true));
      expect(tester.getRect(find.widgetWithText(MonoButton, 'Cancel')).top, greaterThan(button().bottom));
      final before = button();
      await tester.drag(find.byType(MonoForm), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(button(), before);
      await tester.tap(entry('Field 7'));
      await show(tester, page(), around: const Around(keyboard: 300));
      expect(tester.getRect(find.widgetWithText(MonoButton, 'Cancel')).bottom, lessThanOrEqualTo(844 - 300));
      expect(tester.getRect(entry('Field 7')).bottom, lessThan(button().top));
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Field 7')), isTrue);
      // The window has less than 320 px.
      await show(tester, page(), around: const Around(size: Size(390, 600), keyboard: 300));
      expect(save().hitTestable(), findsNothing);
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Field 7')), isTrue);
    });

    testWidgets('form/actions-phone: the values and the focus stay at a new width', (tester) async {
      await show(tester, form(), around: const Around());
      await tester.enterText(entry('Name'), 'Sam');
      final focused = primaryFocus;
      await show(tester, form(), around: const Around(size: Size(900, 1200)));
      expect(find.text('Sam'), findsOneWidget);
      expect(primaryFocus, focused);
    });

    testWidgets('form/column: a form in a scroll view has its actions at the end', (tester) async {
      await show(
        tester,
        SingleChildScrollView(child: form(children: [name()])),
        around: const Around(),
      );
      expect(tester.getRect(save()).top, lessThan(300));
      await tester.tap(save());
      await tester.pumpAndSettle();
      expect(onSummary(), isTrue);
    });

    testWidgets('form/direction: the icon is at the right, and the primary action at the left', (tester) async {
      await show(
        tester,
        form(
          secondary: [MonoButton(onPressed: () {}, child: const Text('Cancel'))],
        ),
        around: computer.copyWith(direction: TextDirection.rtl),
      );
      await tester.click(save());
      await tester.pumpAndSettle();
      final area = tester.getRect(summary());
      final icon = tester.getRect(find.descendant(of: summary(), matching: find.byType(MonoIcon)));
      expect(area.right - icon.right, 16);
      expect(tester.getRect(save()).left, 1024 - 560);
    });

    testWidgets('form/role: a form with a name is a landmark', (tester) async {
      await show(tester, form(semanticLabel: 'Payout account'));
      final node = tester.getSemantics(find.bySemanticsLabel('Payout account'));
      expect(node.role, SemanticsRole.form);
    }, variant: TargetPlatformVariant.all());

    testWidgets('form/role: a phone reads the name one time when a heading before the form shows it', (tester) async {
      await show(
        tester,
        Column(
          children: [
            const MonoHeading('Payout account', level: 2),
            form(semanticLabel: 'Payout account'),
          ],
        ),
      );
      expect(tester.spoken().where((text) => text == 'Payout account'), hasLength(1));
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));

    final section = MonoForm(
      semanticLabel: 'Account',
      onSubmit: (_) async => null,
      children: const [
        MonoFormSection(
          title: 'Account',
          description: 'The payouts go here.',
          children: [MonoTextField(label: 'Note')],
        ),
      ],
    );

    testWidgets('form/section: a computer reads the title and the description as the name of the group', (
      tester,
    ) async {
      await show(tester, section);
      final group = find.semantics.byPredicate(
        (node) => node.label == 'Account' && node.hint == 'The payouts go here.',
      );
      expect(group, findsOne);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows}));

    testWidgets('form/section: a phone stops one time at the title, and one time at the description', (tester) async {
      await show(tester, section);
      expect(tester.spoken().take(3), ['Account', 'The payouts go here.', 'Note']);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  });

  group('the errors', () {
    testWidgets('form/error-time: after the focus goes out of a field, and not while the user types', (tester) async {
      final moments = await show(tester, form());
      await tester.showKeyboard(entry('Email'));
      await tester.enterText(entry('Email'), 'sam');
      await tester.pumpAndSettle();
      expect(find.text(_noEmail), findsNothing);
      await tester.tap(find.text('Email'));
      await tester.pumpAndSettle();
      expect(find.text(_noEmail), findsNothing, reason: 'A press on the label');
      await tester.tab();
      await tester.pumpAndSettle();
      expect(find.text(_noEmail), findsOneWidget);
      expect(find.text(_noName), findsNothing);
      // A group of options also has its own check.
      await tester.tab();
      await tester.pumpAndSettle();
      expect(find.text('Select a plan.'), findsOneWidget);
      expect(summary(), findsNothing);
      expect(moments.where((it) => it.moment == MonoMoment.error).map((it) => it.source), [
        'text-field',
        'radio-group',
      ]);
    });

    testWidgets('form/error-time: the check of the form shows only the error of the field, and it can change the app', (
      tester,
    ) async {
      var builds = 0;
      late StateSetter change;
      await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            builds++;
            return form(
              validator: (data) {
                change(() {});
                return {'first': 'The first one', 'last': 'The last one'};
              },
              children: const [
                MonoTextField(label: 'First', name: 'first'),
                MonoTextField(label: 'Last', name: 'last'),
              ],
            );
          },
        ),
      );
      await tester.showKeyboard(entry('First'));
      await tester.tab();
      await tester.pumpAndSettle();
      expect(find.text('The first one'), findsOneWidget);
      expect(find.text('The last one'), findsNothing);
      expect(builds, lessThan(10));
    });

    testWidgets('form/summary form/summary-look form/focus: the errors in their sequence, and the focus', (
      tester,
    ) async {
      await show(tester, form());
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester), [
        'Correct 4 fields to continue',
        'Name $_noName',
        'Email $_noEmail',
        'Plan Select a plan.',
        'My account Confirm the account.',
      ]);
      expect(onSummary(), isTrue);
      expect(tester.getBottomLeft(summary()).dy, lessThan(tester.getTopLeft(find.byType(MonoTextField).first).dy));
      final group = find.semantics.byLabel('Correct 4 fields to continue');
      expect(group, findsOne);
      final mono = tester.monoAt(summary());
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: summary(),
          matching: find.byWidgetPredicate((it) => it is DecoratedBox && it.child is Padding),
        ),
      );
      expect(
        box.decoration,
        BoxDecoration(color: mono.color.dangerSoft, borderRadius: BorderRadius.circular(mono.radius.lg)),
      );
      final area = tester.getRect(summary());
      final icon = tester.getRect(find.descendant(of: summary(), matching: find.byType(MonoIcon)));
      final title = tester.getRect(find.text('Correct 4 fields to continue'));
      expect((icon.left - area.left, title.left - icon.right, title.top - area.top), (16, 12, 12));
      final row =
          tester
                  .widget<RichText>(
                    find.descendant(of: summary(), matching: find.textContaining('Name ', findRichText: true)),
                  )
                  .text
              as TextSpan;
      final label = (row.children!.single as TextSpan).children!.first as TextSpan;
      expect((label.text, label.style!.fontWeight), ('Name', mono.fontWeight.strong));
      expect((label.style!.decoration, label.style!.decorationColor), (TextDecoration.underline, mono.color.fgMuted));

      await tester.tab();
      expect(hasFocus(summary()), isTrue);
      expect(primaryFocus!.context!.findAncestorWidgetOfExactType<FormSummary>(), isNotNull);
      final first = primaryFocus;
      expect(
        tester.widget<FocusRing>(find.descendant(of: summary(), matching: find.byType(FocusRing)).at(1)).show,
        isTrue,
      );
      await tester.tab();
      expect(primaryFocus, isNot(first));
      expect(hasFocus(summary()), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Email')), isTrue);
    });

    testWidgets('form/focus: after a key, the summary shows the ring', (tester) async {
      await show(tester, form(children: [name()]));
      await tester.tab(times: 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(onSummary(), isTrue);
      expect(
        tester.widget<FocusRing>(find.descendant(of: summary(), matching: find.byType(FocusRing)).first).show,
        isTrue,
      );
    });

    for (final (density, height) in [(MonoDensity.pointer, 24.0), (MonoDensity.touch, 44.0)]) {
      testWidgets('form/summary-target: each error has a height of $height px or more', (tester) async {
        await show(
          tester,
          form(),
          around: Around(size: const Size(1024, 1200), density: density),
        );
        await tester.tap(save());
        await tester.pumpAndSettle();
        final rows = find.semantics
            .byPredicate((node) => RegExp('^(Name|Email|Plan), .').hasMatch(node.label))
            .evaluate();
        expect(rows, hasLength(3));
        for (final row in rows) {
          expect(row.rect.height, greaterThanOrEqualTo(height), reason: row.label);
        }
      });
    }

    for (final (name, page) in [
      (
        'a locale picker',
        () => MonoForm(
          onSubmit: (_) => {'language': 'Select a different language'},
          children: const [
            MonoLocalePicker(
              label: 'Language',
              name: 'language',
              languages: [Locale('en'), Locale('fr')],
              regions: ['DE', 'US'],
              systemLocales: [Locale('en', 'US')],
            ),
          ],
        ),
      ),
      (
        'a code entry',
        () => MonoForm(
          onSubmit: (_) => {'code': 'This code is old'},
          children: const [MonoCodeEntry(label: 'Code', name: 'code')],
        ),
      ),
      (
        'a field at a different place of the page',
        () {
          final controller = MonoFormController();
          addTearDown(controller.dispose);
          return Column(
            children: [
              MonoTextField(label: 'Coupon', name: 'coupon', form: controller, validator: need),
              Expanded(
                child: MonoForm(
                  controller: controller,
                  onSubmit: (_) => null,
                  children: const [MonoTextField(label: 'Name', name: 'name')],
                ),
              ),
            ],
          );
        },
      ),
    ]) {
      testWidgets('form/summary: only the summary speaks after a send with an error in $name', (tester) async {
        await tester.pumpMono(page(), alignment: null, around: computer);
        await tester.tap(save());
        await tester.pumpAndSettle();
        expect(summary(), findsOneWidget);
        expect(
          find.semantics.byPredicate((node) => node.flagsCollection.isLiveRegion && node.label.isNotEmpty),
          findsNothing,
        );
      });
    }

    testWidgets('form/summary: only the summary speaks after a send with errors', (tester) async {
      final nodes = <int>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
        message,
      ) async {
        if (message case {'type': 'focus', 'nodeId': final int id}) nodes.add(id);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
      );
      await show(tester, form());
      Iterable<String> live() => find.semantics
          .byPredicate((node) => node.flagsCollection.isLiveRegion && node.label.isNotEmpty)
          .evaluate()
          .map((node) => node.label);
      await tester.tap(save());
      await tester.pumpAndSettle();
      final node = find.semantics
          .byPredicate((node) => node.flagsCollection.isFocused == Tristate.isTrue)
          .evaluate()
          .single;
      expect(node.label, 'Correct 4 fields to continue');
      expect(nodes, [node.id]);
      expect(live(), isEmpty);

      // After the send, a new error of a field speaks again.
      await tester.showKeyboard(entry('Email'));
      await tester.enterText(entry('Email'), 'sam@example.com');
      await tester.tab();
      await tester.pumpAndSettle();
      await tester.showKeyboard(entry('Email'));
      await tester.enterText(entry('Email'), 'sam');
      await tester.tab();
      await tester.pumpAndSettle();
      expect(live(), [_noEmail]);
    });

    testWidgets('form/summary: its title is in view also when it is higher than the window', (tester) async {
      await show(
        tester,
        form(
          children: [
            for (var i = 0; i < 14; i++)
              MonoTextField(
                label: 'Field $i',
                name: '$i',
                validator: (value) => value.isEmpty ? 'Enter a text.' : null,
              ),
          ],
        ),
        around: const Around(size: Size(390, 600)),
      );
      await tester.drag(find.byType(MonoForm), const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.tap(save());
      await tester.pumpAndSettle();
      expect(onSummary(), isTrue);
      final title = tester.getRect(find.text('Correct 14 fields to continue'));
      expect((title.top >= 0, title.bottom < 600), (true, true));
      // The user scrolls a little: the summary is still in the window, but its title is not.
      await tester.drag(find.byType(MonoForm), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(find.text('Correct 14 fields to continue').hitTestable(), findsNothing);
      await tester.tap(save());
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Correct 14 fields to continue')), title);
    });

    for (final scrolls in [false, true]) {
      testWidgets('form/summary form/actions-phone: a form in a sheet, scrolls: $scrolls', (tester) async {
        late BuildContext page;
        await show(
          tester,
          Builder(
            builder: (context) {
              page = context;
              return const SizedBox.expand();
            },
          ),
          around: const Around(padding: EdgeInsets.only(top: 47, bottom: 34)),
        );
        unawaited(
          showMonoSheet<void>(
            context: page,
            title: 'Address',
            scrolls: !scrolls,
            initialSnap: MonoSheetSnap.full,
            builder: (_) => form(
              children: [for (var i = 0; i < 12; i++) MonoTextField(label: 'Field $i', name: '$i', validator: need)],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.showKeyboard(entry('Field 6'));
        // The keyboard opens in one step.
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(entry('Field 6')).bottom, lessThan(844 - 336));
        if (scrolls) expect(tester.getRect(save()).bottom, lessThanOrEqualTo(844 - 336));
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        await tester.ensureVisible(save());
        await tester.pumpAndSettle();
        await tester.tap(save());
        await tester.pumpAndSettle();
        expect(onSummary(), isTrue);
        expect(find.text('Correct 12 fields to continue').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('form/actions: in a sheet on a tablet, the keyboard makes no empty space at the end', (tester) async {
      late BuildContext page;
      await show(
        tester,
        Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
        around: const Around(size: Windows.tablet, padding: EdgeInsets.only(top: 24, bottom: 20)),
      );
      unawaited(
        showMonoSheet<void>(
          context: page,
          title: 'Address',
          scrolls: false,
          initialSnap: MonoSheetSnap.full,
          builder: (_) => form(children: [for (var i = 0; i < 20; i++) MonoTextField(label: 'Field $i')]),
        ),
      );
      await tester.pumpAndSettle();
      final list = tester
          .stateList<ScrollableState>(find.descendant(of: find.byType(MonoForm), matching: find.byType(Scrollable)))
          .first
          .position;
      Future<double> bottom() async {
        list.jumpTo(list.maxScrollExtent);
        await tester.pumpAndSettle();
        return tester.getRect(save()).bottom;
      }

      expect(await bottom(), closeTo(1194 - 20 - 16, 1));
      await tester.showKeyboard(entry('Field 19'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      expect(await bottom(), closeTo(1194 - 336 - 16, 1));
    });

    testWidgets('form/summary-field: each error goes to its field, and a closed section opens', (tester) async {
      await show(
        tester,
        form(
          children: [
            for (var i = 0; i < 8; i++) MonoTextField(label: 'Field $i'),
            name(),
            plan(),
            owner(),
            const _Section(child: email),
          ],
        ),
        around: const Around(),
      );
      expect(entry('Email').hitTestable(), findsNothing);
      await tester.tap(save());
      await tester.pumpAndSettle();
      for (final (label, field) in [
        ('Name', find.widgetWithText(MonoTextField, 'Name')),
        ('Plan', find.byType(MonoRadioGroup<String>)),
        ('My account', find.byType(MonoCheckbox)),
        ('Email', find.widgetWithText(MonoTextField, 'Email')),
      ]) {
        final row = find.descendant(of: summary(), matching: find.textContaining('$label ', findRichText: true));
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(hasFocus(field), isTrue, reason: label);
        expect(field.hitTestable(), findsOneWidget, reason: label);
      }
    });

    testWidgets('form/correct form/summary-stable form/focus-kept: a correct value removes its error', (tester) async {
      await show(tester, form(children: [name(), email]));
      await tester.click(save());
      await tester.pumpAndSettle();
      await tester.enterText(entry('Name'), 'Sam');
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Email $_noEmail']);
      expect(find.text(_noName), findsNothing);
      // An error that comes back shows only at its field.
      await tester.enterText(entry('Name'), '');
      await tester.showKeyboard(entry('Email'));
      await tester.pumpAndSettle();
      expect(find.text(_noName), findsOneWidget);
      expect(rows(tester), ['Correct 1 field to continue', 'Email $_noEmail']);
      await tester.enterText(entry('Email'), 'sam@example.com');
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Email')), isTrue);
    });

    testWidgets('form/focus-kept: when the app corrects the value, the summary or the first field gets the focus', (
      tester,
    ) async {
      final texts = [TextEditingController(), TextEditingController()];
      for (final text in texts) {
        addTearDown(text.dispose);
      }
      await show(
        tester,
        form(
          children: [
            name(controller: texts[0]),
            MonoTextField(label: 'Email', name: 'email', validator: _email, controller: texts[1]),
          ],
        ),
      );
      await tester.click(save());
      await tester.pumpAndSettle();
      await tester.tab();
      expect(onSummary(), isFalse);
      texts[0].text = 'Sam';
      await tester.pumpAndSettle();
      expect(rows(tester), hasLength(2));
      expect(onSummary(), isTrue);
      await tester.tab();
      texts[1].text = 'sam@example.com';
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(hasFocus(find.widgetWithText(MonoTextField, 'Name')), isTrue);
    });

    testWidgets('form/server-errors: at the field and in the summary, until the user changes the value', (
      tester,
    ) async {
      final text = TextEditingController();
      addTearDown(text.dispose);
      final sent = <MonoFormData>[];
      await show(
        tester,
        form(
          children: [name(controller: text)],
          onSubmit: (data) {
            sent.add(data);
            return sent.length < 3
                ? {'name': 'This name is not free.', 'card': 'The card is too old.', 'other': null}
                : null;
          },
        ),
      );
      await tester.enterText(entry('Name'), 'Sam ');
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Name This name is not free.', 'The card is too old.']);
      expect(find.text('This name is not free.'), findsOneWidget);
      // The app removes the space.
      text.text = 'Sam';
      await tester.pumpAndSettle();
      expect(find.text('This name is not free.'), findsOneWidget);
      expect(rows(tester), hasLength(3));
      // The user sends the same value again.
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));
      expect(rows(tester), hasLength(3));
      await tester.enterText(entry('Name'), 'Sam R');
      await tester.pumpAndSettle();
      expect(find.text('This name is not free.'), findsNothing);
      expect(rows(tester), ['The form was not sent', 'The card is too old.']);
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(sent, hasLength(3));
    });

    testWidgets('form/correct: the first press on a control corrects its error of the server', (tester) async {
      await show(tester, form(children: [name(), owner()], onSubmit: (_) => {'owner': 'Ask the owner.'}));
      await tester.enterText(entry('Name'), 'Sam');
      await tester.tap(find.byType(MonoCheckbox));
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester), hasLength(2));
      final press = await tester.startGesture(
        tester.getCenter(find.byType(MonoCheckbox)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(rows(tester), hasLength(2));
      await press.up();
      await tester.pumpAndSettle();
      expect(tester.state<State<MonoCheckbox>>(find.byType(MonoCheckbox)), isA<FieldValue<bool?, MonoCheckbox>>());
      expect(find.text('Ask the owner.'), findsNothing);
      expect(summary(), findsNothing);
    });

    testWidgets('form/correct: an error of the full form goes away when the user corrects a value', (tester) async {
      const either = 'Enter an email or a phone number.';
      await show(
        tester,
        form(
          validator: (data) => {'': data['mail'] == '' && data['phone'] == '' ? either : null},
          children: const [
            MonoTextField(label: 'Mail', name: 'mail'),
            MonoTextField(label: 'Phone', name: 'phone'),
          ],
        ),
      );
      for (final label in ['Mail', 'Phone']) {
        await tester.enterText(entry(label), '');
        await tester.click(save());
        await tester.pumpAndSettle();
        expect(rows(tester), ['The form was not sent', either]);
        await tester.enterText(entry(label), '1');
        await tester.pumpAndSettle();
        expect(summary(), findsNothing);
        await tester.enterText(entry(label), '');
        await tester.pumpAndSettle();
        expect(summary(), findsNothing, reason: 'form/summary-stable');
      }
    });

    testWidgets('form/correct: an error stays until the end of the press that corrects it', (tester) async {
      late _LevelState level;
      await show(tester, form(children: [_Level(onState: (state) => level = state)]));
      await tester.click(save());
      await tester.pumpAndSettle();
      final press = await tester.startGesture(tester.getCenter(find.byType(_Level)));
      level.change(5);
      await tester.pumpAndSettle();
      expect((level.shownError, rows(tester).length), ('Too low', 2));
      await press.up();
      await tester.pumpAndSettle();
      expect((level.shownError, summary().evaluate().length), (null, 0));
    });

    testWidgets('form/outside: a field in a different place belongs to the form', (tester) async {
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      MonoFormData? sent;
      late _LevelState level;
      final moments = await show(
        tester,
        Column(
          children: [
            _Level(controller: controller, onState: (state) => level = state),
            Expanded(
              child: form(
                controller: controller,
                children: [name()],
                onSubmit: (data) {
                  sent = data;
                  return null;
                },
              ),
            ),
          ],
        ),
      );
      moments.clear();
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 2 fields to continue', 'Level Too low', 'Name $_noName']);
      expect(moments.where((it) => it.moment == MonoMoment.error), [moment(MonoMoment.error, 'form')]);
      level.change(4);
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent!.values, {'level': 4, 'name': 'Sam'});
    });
  });

  group('the send', () {
    testWidgets('form/send form/moment-success form/privacy: the data one time, with the action', (tester) async {
      final sent = <MonoFormData>[];
      Widget build({bool stops = false}) => form(
        children: [
          name(),
          const MonoTextField(label: 'Code', name: 'code', initialValue: 'A', enabled: false, error: 'Not correct'),
        ],
        secondary: const [
          MonoButton.submit(action: 'publish', variant: MonoButtonVariant.secondary, child: Text('Publish')),
        ],
        onSubmit: (data) {
          sent.add(data);
          return stops ? MonoForm.stopped : null;
        },
      );
      final moments = await show(tester, build());
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent.single.values, {'name': 'Sam'});
      expect(sent.single.action, isNull);
      expect(sent.single.toString(), isNot(contains('Sam')));
      expect(sent.single['name'], 'Sam');
      expect(moments, [moment(MonoMoment.press, 'button'), moment(MonoMoment.success, 'form')]);
      await tester.click(find.widgetWithText(MonoButton, 'Publish'));
      await tester.pumpAndSettle();
      expect(sent.last.action, 'publish');
      moments.clear();
      await show(tester, build(stops: true), moments: moments);
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(sent, hasLength(3));
      expect(moments, [moment(MonoMoment.press, 'button')]);
      expect(summary(), findsNothing);
    });

    testWidgets('form/draft: no check, no new error, and the data that the form has', (tester) async {
      final sent = <MonoFormData>[];
      final moments = await show(
        tester,
        form(
          validator: (_) => {'name': 'Never'},
          secondary: const [
            MonoButton.submit(
              action: 'draft',
              validate: false,
              variant: MonoButtonVariant.ghost,
              child: Text('Save the draft'),
            ),
          ],
          onSubmit: (data) {
            sent.add(data);
            return null;
          },
        ),
      );
      await tester.click(find.text('Save the draft'));
      await tester.pumpAndSettle();
      expect(sent.single.action, 'draft');
      expect(sent.single.values, {'name': '', 'email': '', 'plan': null, 'owner': false});
      expect(find.text(_noName), findsNothing);
      expect(moments.where((it) => it.moment == MonoMoment.error), isEmpty);
    });

    testWidgets('form/server-errors: a check that depends on the action keeps its error', (tester) async {
      await show(
        tester,
        form(
          children: [
            name(),
            const MonoTextField(label: 'Note', name: 'note'),
          ],
          validator: (data) => {if (data.action == 'publish') 'name': 'Only to publish'},
          secondary: const [
            MonoButton.submit(action: 'publish', variant: MonoButtonVariant.secondary, child: Text('Publish')),
          ],
        ),
      );
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(find.text('Publish'));
      await tester.pumpAndSettle();
      await tester.enterText(entry('Note'), 'A');
      await tester.tab();
      await tester.pumpAndSettle();
      expect(rows(tester), ['Correct 1 field to continue', 'Name Only to publish']);
    });

    testWidgets('form/enter: Enter in a field with one line is the primary action', (tester) async {
      final sent = <MonoFormData>[];
      final moments = await show(
        tester,
        form(
          children: [name(), owner()],
          secondary: const [
            MonoButton.submit(
              action: 'draft',
              validate: false,
              variant: MonoButtonVariant.ghost,
              child: Text('Save the draft'),
            ),
          ],
          onSubmit: (data) {
            sent.add(data);
            return null;
          },
        ),
      );
      await tester.showKeyboard(entry('Name'));
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(rows(tester), hasLength(3));
      expect(moments, [moment(MonoMoment.error, 'form')], reason: 'form/moment-fields');
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(find.byType(MonoCheckbox));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
      expect((sent.single.action, sent.single['owner']), (null, true));
    });

    testWidgets('form/enter: on a tablet, Enter of a hardware keyboard sends, and the key of the screen does not', (
      tester,
    ) async {
      var count = 0;
      await show(
        tester,
        form(
          children: [
            name(),
            const MonoTextField(label: 'Next', name: 'next', textInputAction: TextInputAction.next),
          ],
          onSubmit: (_) {
            count++;
            return null;
          },
        ),
        around: const Around(size: Windows.tablet),
      );
      await tester.enterText(entry('Name'), 'Sam');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect((count, primaryFocus?.context?.widget is EditableText), (0, false));
      for (final (label, action) in [('Name', TextInputAction.done), ('Next', TextInputAction.next)]) {
        await tester.showKeyboard(entry(label));
        // The platform tells the key, and then the action of the field.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
        await tester.testTextInput.receiveAction(action);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
      expect(count, 2);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));

    testWidgets(
      'form/enter: the key of an on-screen keyboard goes to the next text, sends the form, or closes the keyboard',
      (tester) async {
        var count = 0;
        await show(
          tester,
          form(
            children: const [
              MonoTextField(label: 'Email', name: 'email', type: MonoTextFieldType.email),
              MonoTextField(label: 'Password', name: 'password', type: MonoTextFieldType.password),
              MonoTextField(label: 'Search', name: 'search', type: MonoTextFieldType.search),
              MonoTextField(label: 'Message', name: 'message', type: MonoTextFieldType.message),
              MonoTextField(label: 'Name', name: 'name'),
            ],
            onSubmit: (_) {
              count++;
              return null;
            },
          ),
          around: const Around(size: Size(390, 1200)),
        );
        bool isIn(String label) => hasFocus(find.widgetWithText(MonoTextField, label));
        Future<void> press(String label, TextInputAction action) async {
          await tester.showKeyboard(entry(label));
          expect(tester.testTextInput.setClientArgs!['inputAction'], '$action');
          await tester.testTextInput.receiveAction(action);
          await tester.pumpAndSettle();
        }

        await press('Email', TextInputAction.next);
        expect((count, isIn('Password')), (0, true));
        await press('Password', TextInputAction.go);
        expect(count, 1);
        await press('Search', TextInputAction.search);
        expect(count, 2);
        await press('Message', TextInputAction.send);
        expect(count, 3);
        await press('Name', TextInputAction.done);
        expect((count, tester.testTextInput.isVisible), (3, false));
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}),
    );

    testWidgets('form/press: one press on an action operates while a field with an error has the focus', (
      tester,
    ) async {
      final sent = <MonoFormData>[];
      await show(
        tester,
        form(
          scrolls: false,
          children: [name(), email],
          secondary: const [
            MonoButton.submit(
              action: 'draft',
              validate: false,
              variant: MonoButtonVariant.ghost,
              child: Text('Save the draft'),
            ),
          ],
          onSubmit: (data) {
            sent.add(data);
            return null;
          },
        ),
      );
      await tester.showKeyboard(entry('Email'));
      final button = find.widgetWithText(MonoButton, 'Save the draft');
      final place = tester.getRect(button);
      final press = await tester.startGesture(place.center, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(tester.getRect(button), place);
      await press.up();
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));
    });

    testWidgets('form/loading form/primary-enabled: the loading state, and a second send does nothing', (tester) async {
      final answer = Completer<MonoFormErrors?>();
      var sends = 0;
      final moments = await show(
        tester,
        form(
          children: [name()],
          onSubmit: (_) {
            sends++;
            return answer.future;
          },
        ),
      );
      expect(tester.semanticsOf(save()).flagsCollection.isEnabled, Tristate.isTrue);
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(save());
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      final button = find.byType(MonoButton);
      expect(tester.widget<MonoButton>(button).loading, isTrue);
      expect(find.text('Saving'), findsOneWidget);
      await tester.click(button);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 100));
      expect(sends, 1);
      expect(find.text('Sam'), findsOneWidget);
      moments.clear();
      answer.complete(null);
      await tester.pumpAndSettle();
      expect(tester.widget<MonoButton>(button).loading, isFalse);
      expect(moments, [moment(MonoMoment.success, 'form')]);
    });

    testWidgets('form/loading: an action with its own label keeps it, or it shows the activity of the app', (
      tester,
    ) async {
      for (final (label, activity, shown) in const [
        (null, null, 'Saving'),
        (null, 'Sending', 'Sending'),
        ('Reserve', null, 'Reserve'),
        ('Reserve', 'Sending', 'Sending'),
      ]) {
        final answer = Completer<MonoFormErrors?>();
        await show(
          tester,
          MonoForm(
            key: UniqueKey(),
            submitLabel: label,
            loadingLabel: activity,
            onSubmit: (_) => answer.future,
            children: const [MonoTextField(label: 'Name', name: 'name')],
          ),
        );
        final button = find.byType(MonoButton);
        final width = tester.getSize(button).width;
        await tester.click(button);
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byType(Spinner), findsOneWidget);
        final texts = tester.widgetList<Text>(find.descendant(of: button, matching: find.byType(Text).hitTestable()));
        expect([for (final text in texts) text.data], [shown], reason: '$label, $activity');
        expect(tester.semanticsOf(button).label, shown);
        expect(tester.semanticsOf(button).value, 'Busy');
        expect(tester.getSize(button).width, width);
        answer.complete(null);
        await tester.pumpAndSettle();
        expect(find.byType(Spinner), findsNothing);
      }
    });

    testWidgets('form/failure: the data stays, and the summary tells the user to try again', (tester) async {
      var step = 0;
      await show(
        tester,
        form(
          children: [name()],
          validator: (_) => step == 2 ? throw StateError('check') : null,
          onSubmit: (_) => switch (step) {
            0 => throw const FormatException('now'),
            1 => Future.error(const FormatException('later')),
            _ => null,
          },
        ),
      );
      await tester.enterText(entry('Name'), 'Sam');
      for (final error in [isFormatException, isFormatException, isStateError]) {
        await tester.click(save());
        await tester.pumpAndSettle();
        expect(tester.takeException(), error);
        expect(rows(tester), ['The form was not sent', 'Your data is still in the form. Try again.']);
        expect(find.text('Sam'), findsOneWidget);
        expect(onSummary(), isTrue);
        step++;
      }
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
    });

    testWidgets('form/moment-error form/moment-fields: one moment for all errors', (tester) async {
      final moments = await show(tester, form());
      await tester.showKeyboard(entry('Email'));
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(moments, [moment(MonoMoment.press, 'button'), moment(MonoMoment.error, 'form')]);
      moments.clear();
      await tester.enterText(entry('Name'), 'Sam');
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
    });

    testWidgets('form/no-direct-feedback: no haptic and no sound', (tester) async {
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call.method);
          return null;
        });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await show(tester, form());
      await tester.click(save());
      await tester.pumpAndSettle();
      expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
    });

    testWidgets('form/reset: no error, the first values, and the app can stop it', (tester) async {
      var permits = false;
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      final moments = await show(
        tester,
        form(
          controller: controller,
          onReset: () => permits,
          secondary: [MonoButton(onPressed: controller.reset, child: const Text('Reset'))],
          onSubmit: (_) => {'name': 'Not free'},
        ),
      );
      await tester.enterText(entry('Name'), 'Sam');
      await tester.click(save());
      await tester.pumpAndSettle();
      final before = rows(tester);
      expect(before, hasLength(4));
      await tester.showKeyboard(entry('Email'));
      moments.clear();
      await tester.click(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(rows(tester), before);
      expect(find.text('Sam'), findsOneWidget);
      permits = true;
      await tester.showKeyboard(entry('Email'));
      await tester.click(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(summary(), findsNothing);
      expect(find.text(_noEmail), findsNothing);
      expect(controller.values, {'name': '', 'email': '', 'plan': null, 'owner': false});
      expect(moments.where((it) => it.moment != MonoMoment.press), isEmpty);
    });

    testWidgets('isChanged tells about a change of the user until a send, a reset, or the old value', (tester) async {
      final controller = MonoFormController();
      final text = TextEditingController();
      addTearDown(controller.dispose);
      addTearDown(text.dispose);
      final log = <bool>[];
      Completer<MonoFormErrors?>? answer;
      await show(
        tester,
        MonoForm(
          controller: controller,
          onSubmit: (_) => (answer = Completer()).future,
          children: [
            name(controller: text),
            const MonoTextField(label: 'Search'),
          ],
        ),
      );
      var last = false;
      controller.addListener(() {
        if (controller.isChanged != last) log.add(last = controller.isChanged);
      });
      text.text = 'Sam';
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse, reason: 'The app gave the value');
      await tester.enterText(entry('Search'), 'x');
      expect(controller.isChanged, isFalse, reason: 'The form does not send a field with no name');
      await tester.enterText(entry('Name'), 'Alex');
      expect(controller.isChanged, isTrue);
      controller.submit();
      await tester.pump();
      await tester.pump();
      answer!.complete({'name': 'Not free'});
      await tester.pumpAndSettle();
      expect(controller.isChanged, isTrue, reason: 'The server did not take it');
      controller.submit();
      await tester.pump();
      await tester.pump();
      await tester.enterText(entry('Name'), 'Robin');
      answer!.complete(null);
      await tester.pumpAndSettle();
      expect(controller.isChanged, isTrue, reason: 'The user changed it while the form sent');
      await tester.enterText(entry('Name'), 'Alex');
      expect(controller.isChanged, isFalse, reason: 'The value of the last send');
      await tester.enterText(entry('Name'), 'Kim');
      controller.reset();
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      expect(log, [true, false, true, false]);
      await tester.enterText(entry('Name'), 'Kim');
      expect(controller.isChanged, isTrue);
      await show(tester, const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('isChanged: a field that goes away is no change', (tester) async {
      final controller = MonoFormController();
      addTearDown(controller.dispose);
      Widget page({bool shows = true}) => MonoForm(
        controller: controller,
        onSubmit: (_) => null,
        children: [
          const MonoTextField(label: 'Name', name: 'name'),
          if (shows) const MonoCheckbox(key: ValueKey('news'), label: 'Send news', name: 'news'),
        ],
      );
      await show(tester, page());
      await tester.tap(find.text('Send news'));
      await tester.pumpAndSettle();
      expect(controller.isChanged, isTrue);
      await tester.tap(find.text('Send news'));
      await tester.pumpAndSettle();
      expect(controller.isChanged, isFalse);
      await tester.tap(find.text('Send news'));
      await tester.pumpAndSettle();
      await show(tester, page(shows: false));
      expect(controller.isChanged, isFalse);
    });

    testWidgets('padding is the space around the fields, and not around the actions of a phone', (tester) async {
      for (final around in [const Around(), computer]) {
        await tester.pumpMono(
          MonoForm(padding: const EdgeInsets.only(top: 20), onSubmit: (_) => null, children: [name()]),
          around: around,
          alignment: null,
        );
        expect(tester.getTopLeft(find.byType(MonoTextField)).dy, 20);
        if (around.size == Windows.phone) expect(tester.getBottomLeft(find.byType(MonoActionBar)).dy, 844 - 16);
      }
    });

    testWidgets('form/send: the form can go away while the app sends', (tester) async {
      final answer = Completer<MonoFormErrors?>();
      await show(tester, form(children: [], onSubmit: (_) => answer.future));
      await tester.click(save());
      await tester.pump();
      await tester.pump();
      await show(tester, const SizedBox());
      answer.complete({'name': 'Not free'});
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the motion', () {
    double opacity(WidgetTester tester) =>
        tester.widget<Opacity>(find.descendant(of: summary(), matching: find.byType(Opacity)).first).opacity;

    for (final reduced in [false, true]) {
      testWidgets('form/motion form/motion-reduced: ${reduced ? 'no fade' : 'a fade of 150 ms'}, and no scroll', (
        tester,
      ) async {
        await show(tester, form(), around: computer.copyWith(reducedMotion: reduced));
        await tester.click(save());
        while (summary().evaluate().isEmpty) {
          await tester.pump();
        }
        expect(opacity(tester), reduced ? 1 : 0);
        final place = tester.getRect(summary());
        await tester.pump(const Duration(milliseconds: 75));
        if (!reduced) expect(opacity(tester), allOf(greaterThan(0.2), lessThan(0.9)));
        expect(tester.getRect(summary()), place);
        await tester.pump(const Duration(milliseconds: 76));
        expect(opacity(tester), 1);
        await tester.pumpAndSettle();
        expect(tester.getRect(summary()), place);
      });
    }
  });

  testWidgets('MonoForm.of gives the controller of the form', (tester) async {
    late MonoFormController found;
    final controller = MonoFormController();
    addTearDown(controller.dispose);
    await show(
      tester,
      form(
        controller: controller,
        children: [
          Builder(
            builder: (context) {
              found = MonoForm.of(context);
              return const SizedBox();
            },
          ),
        ],
      ),
    );
    expect(found, controller);
    expect(controller.isSending, isFalse);
  });

  final errors = <String, WidgetBuilder>{
    'with a summary': (_) => _Refused(
      form(
        scrolls: false,
        children: [
          MonoFormSection(title: 'Account', description: 'The payouts go to this account.', children: [name(), email]),
          MonoFormSection(title: 'Delivery', children: [plan()]),
        ],
      ),
    ),
  };
  sizeTests('form', errors);
  targetTests('form/summary-target form', errors);
  contrastTests('form/contrast form', errors);
}

/// A field with a value that the test changes during a press.
class _Level extends StatefulWidget {
  const _Level({this.controller, required this.onState});

  final MonoFormController? controller;
  final ValueChanged<_LevelState> onState;

  @override
  State<_Level> createState() => _LevelState();
}

class _LevelState extends State<_Level> with FieldValue<int, _Level> {
  final FocusNode _node = FocusNode();

  @override
  FocusNode get fieldFocusNode => _node;

  @override
  FieldConfig<int> configOf(_Level widget) => FieldConfig(
    source: 'slider',
    label: 'Level',
    empty: 0,
    name: 'level',
    form: engineOf(widget.controller),
    validator: (value) => value < 3 ? 'Too low' : null,
  );

  @override
  void initState() {
    super.initState();
    widget.onState(this);
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      child: SizedBox(height: 40, child: Text(shownError ?? '$value')),
    ),
  );
}

/// A part of the page that is closed at the start.
class _Section extends StatefulWidget {
  const _Section({required this.child});

  final Widget child;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) =>
      Reveal(open: _isOpen, keepsContent: true, onOpen: () => setState(() => _isOpen = true), child: widget.child);
}

/// Sends the form at its start, thus it shows its errors.
class _Refused extends StatefulWidget {
  const _Refused(this.form);

  final Widget form;

  @override
  State<_Refused> createState() => _RefusedState();
}

class _RefusedState extends State<_Refused> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      late Element button;
      void find(Element element) => element.widget is MonoButton ? button = element : element.visitChildren(find);
      context.visitChildElements(find);
      FormScope.maybeOf(button)!.submit();
    });
  }

  @override
  Widget build(BuildContext context) => widget.form;
}
