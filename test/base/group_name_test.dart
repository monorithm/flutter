import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/list_row/list_row.dart';
import 'package:monorithm_ui/src/components/text/text.dart';

import '../common/common_tests.dart';

const _computer = TargetPlatformVariant({TargetPlatform.macOS, TargetPlatform.windows});
const _phone = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});

final _list = find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.list);

Widget _page({String? heading, String label = 'Orders'}) => Column(
  children: [
    if (heading != null) MonoHeading(heading, level: 2),
    MonoList(
      label: label,
      children: [MonoListRow.button(title: 'Order 1', onPressed: () {})],
    ),
  ],
);

void main() {
  testWidgets('a list does not tell the name of the heading of its page again', variant: _phone, (tester) async {
    await tester.pumpMono(_page(heading: 'Orders'));
    expect(tester.semanticsOf(_list).label, isEmpty);
    expect(tester.semanticsOf(_list).role, SemanticsRole.list);
    // A different heading, and no heading: the list has its name.
    await tester.pumpMono(_page(heading: 'Today'));
    expect(tester.semanticsOf(_list).label, 'Orders');
    await tester.pumpMono(_page(heading: 'Orders'));
    expect(tester.semanticsOf(_list).label, isEmpty);
    await tester.pumpMono(_page());
    expect(tester.semanticsOf(_list).label, 'Orders');
  });

  testWidgets('the heading of the page below does not take the name of a list', variant: _phone, (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpMono(
      Navigator(
        key: navigator,
        onGenerateRoute: (_) => PageRouteBuilder(pageBuilder: (_, _, _) => _page(heading: 'Orders')),
      ),
    );
    navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => _page()));
    await tester.pumpAndSettle();
    expect(tester.semanticsOf(_list).label, 'Orders');
  });

  testWidgets('on a computer, a list has its name', variant: _computer, (tester) async {
    await tester.pumpMono(_page(heading: 'Orders'));
    expect(tester.semanticsOf(_list).label, 'Orders');
  });
}
