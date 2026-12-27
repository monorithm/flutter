import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/feedback/feedback.g.dart';
import 'package:monorithm_ui/src/feedback/moments.dart';

import '../common/common_tests.dart';

void main() {
  late BuildContext place;
  final source = Builder(
    builder: (context) {
      place = context;
      return const SizedBox();
    },
  );
  final event = moment(MonoMoment.toggle, 'switch', variant: 'on');
  void emit() => emitMoment(place, MonoMoment.toggle, variant: 'on', source: 'switch');

  testWidgets('each handler gets a moment one time, the inner one first', (tester) async {
    final log = <String>[];
    final app = await tester.pumpMono(
      MonoFeedback(
        onMoment: (event) => log.add('outer $event'),
        child: MonoFeedback(
          onMoment: (event) => log.add('inner $event'),
          child: MonoFeedback(child: source),
        ),
      ),
    );
    emit();
    expect(log, ['inner switch toggle on', 'outer switch toggle on']);
    expect(app, [event]);
  });

  testWidgets('a silent part gives its moments only to its own handler', (tester) async {
    final own = <MonoMomentEvent>[];
    Widget part({required bool silent}) => MonoFeedback(silent: silent, onMoment: own.add, child: source);
    final app = await tester.pumpMono(part(silent: true));
    emit();
    expect(own, [event]);
    expect(app, isEmpty);
    await tester.pumpMono(part(silent: false), moments: app);
    emit();
    expect(own, [event, event]);
    expect(app, [event], reason: 'The part follows a change');
  });

  testWidgets('a new handler of the app gets the next moment', (tester) async {
    final first = await tester.pumpMono(source);
    final second = await tester.pumpMono(source);
    emit();
    expect(first, isEmpty);
    expect(second, [event]);
  });

  testWidgets('a moment with no app around it does nothing', (tester) async {
    await tester.pumpWidget(source);
    emit();
    expect(tester.takeException(), isNull);
  });

  test('two moments are equal when all their parts are equal', () {
    expect(event, moment(MonoMoment.toggle, 'switch', variant: 'on'));
    expect(event.hashCode, moment(MonoMoment.toggle, 'switch', variant: 'on').hashCode);
    expect(event, isNot(moment(MonoMoment.toggle, 'switch', variant: 'off')));
    expect(event, isNot(moment(MonoMoment.toggle, 'checkbox', variant: 'on')));
  });
}
