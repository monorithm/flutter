import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/components/app_bar/app_bar.dart';
import 'package:monorithm_ui/src/components/app_shell/app_shell.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/icons/mono_icon.dart';
import 'package:monorithm_ui/src/base/destination.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

import '../../common/common_tests.dart';

Widget _control(String name) => Pressable(
  source: 'button',
  moment: null,
  onPressed: () {},
  builder: (context, state) => SizedBox(height: 44, child: Text(name)),
);

const _groups = [
  MonoDestinationGroup(
    label: 'Sell',
    destinations: [
      MonoDestination(label: 'Overview', icon: MonoIcon(MonoIcons.chart)),
      MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.box)),
      MonoDestination(label: 'Products', icon: MonoIcon(MonoIcons.wallet)),
    ],
  ),
];

Widget _shell({required bool hasHeader, required bool hasRouter}) {
  final header = hasHeader ? MonoAppBar.header(end: [_control('search')], child: const Text('Sample shop')) : null;
  const page = Center(child: Text('No control'));
  return hasRouter
      ? MonoAppShell.router(
          label: 'Main',
          groups: _groups,
          currentIndex: 2,
          onSelected: (_) {},
          header: header,
          child: Navigator(
            pages: const [MonoPageForTest(child: page)],
            onDidRemovePage: (_) {},
          ),
        )
      : MonoAppShell(
          label: 'Main',
          groups: _groups,
          currentIndex: 2,
          onSelected: (_) {},
          header: header,
          builder: (context, index) => page,
        );
}

/// A page with no motion.
class MonoPageForTest extends Page<void> {
  const MonoPageForTest({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) =>
      PageRouteBuilder<void>(settings: this, pageBuilder: (context, _, _) => child);
}

/// The first text of the control with the focus.
String _name() {
  final found = <String>[];
  void visit(Element element) {
    if (element.widget case Text(:final data?)) found.add(data);
    element.visitChildren(visit);
  }

  final context = FocusManager.instance.primaryFocus!.context! as Element;
  visit(context);
  return found.firstOrNull ?? '${FocusManager.instance.primaryFocus}';
}

void main() {
  testWidgets('app-shell/skip: Tab goes past a page with no control, in the two directions', (tester) async {
    for (final around in [
      const Around(size: Size(1200, 800), density: MonoDensity.pointer),
      const Around(size: Size(834, 800)),
      const Around(),
    ]) {
      for (final hasRouter in [false, true]) {
        for (final hasHeader in [true, false]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpMono(
            _shell(hasHeader: hasHeader, hasRouter: hasRouter),
            around: around,
          );
          final stops = ['Skip to content', if (hasHeader) 'search', 'Overview', 'Orders', 'Products'];
          final names = <String>[];
          for (var i = 0; i < 2 * stops.length; i++) {
            await tester.tab();
            await tester.pumpAndSettle();
            names.add(_name());
          }
          final reason = '${around.size} router $hasRouter header $hasHeader';
          expect(names, [...stops, ...stops], reason: reason);
          names.clear();
          for (var i = 0; i < stops.length; i++) {
            await tester.tab(back: true);
            await tester.pumpAndSettle();
            names.add(_name());
          }
          expect(names, [...stops.reversed.skip(1), stops.last], reason: 'back $reason');
        }
      }
    }
  });
}
