import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/announcer.dart';
import 'package:monorithm_ui/src/base/field_value.dart';

import 'address_samples.dart';

const _pin = MonoAddressFieldPin(latitude: 5.6, longitude: -0.19, accuracy: 12.4);
const _start = MonoAddressFieldValue(country: 'GH', values: {'region': 'South'});
final Finder _typePin = find.text('Map pin').last;
final Finder _typeArea = find.text('Area').last;
final Finder _locate = find.text('Use the current location');

/// The device of a test: each call of [locate] waits for its answer.
class _Device {
  final List<Completer<MonoAddressFieldPin>> requests = [];

  Future<MonoAddressFieldPin> locate() => (requests..add(Completer())).last.future;
}

/// The texts that a screen reader hears now and in the next seconds.
Future<String> _heard(WidgetTester tester) async {
  final heard = <String>[];
  for (var i = 0; i < 4; i++) {
    heard.addAll(
      tester
          .widgetList<Semantics>(find.descendant(of: find.byType(AnnouncerHost), matching: find.byType(Semantics)))
          .where((widget) => widget.properties.liveRegion ?? false)
          .map((widget) => widget.properties.label ?? ''),
    );
    await tester.pump(const Duration(milliseconds: 1100));
  }
  return heard.join('|');
}

void main() {
  late _Device device;
  late List<MonoAddressFieldValue> changes;
  setUp(() {
    device = _Device();
    changes = [];
  });

  MonoAddressFieldLocationSpec spec({
    bool isRequired = false,
    bool? pin = true,
    bool hasAreas = true,
    VoidCallback? onOpenSettings,
    Widget Function(BuildContext, MonoAddressFieldPin?, ValueChanged<MonoAddressFieldPin>)? map,
  }) => MonoAddressFieldLocationSpec(
    label: 'Place',
    isRequired: isRequired,
    pin: pin,
    pinHelp: 'Only the courier sees the pin.',
    areas: hasAreas ? (values) => optionsOf(areas[values['region']]) : null,
    locate: device.locate,
    onOpenSettings: onOpenSettings,
    map: map,
  );

  Widget field(
    MonoAddressFieldLocationSpec? location, {
    MonoAddressFieldValue initialValue = _start,
    MonoAddressFieldController? controller,
    Map<String, String> errors = const {},
    bool enabled = true,
    ValueChanged<bool>? onFocusChange,
  }) => MonoAddressField(
    label: 'Delivery address',
    formats: formats,
    initialValue: initialValue,
    location: location,
    controller: controller,
    errors: errors,
    enabled: enabled,
    onChanged: changes.add,
    onFocusChange: onFocusChange,
    name: 'home',
  );

  testWidgets('address-field/location, address-field/permission: only the button asks for the location of the device', (
    tester,
  ) async {
    final moments = await tester.pumpMono(field(spec()), around: tall);
    // An area comes first: it needs no permission.
    expect([find.text('Harbor'), _locate], [findsOneWidget, findsNothing]);
    await tester.pressOn(find.text('Harbor'));
    expect(changes.last.location, const MonoAddressFieldArea('Harbor'));
    await tester.pressOn(_typePin);
    expect([changes.last.location, find.text('No pin'), device.requests], [null, findsOneWidget, isEmpty]);
    expect(find.text('Only the courier sees the pin.'), findsOneWidget);
    moments.clear();
    await tester.tap(_locate);
    await tester.pump();
    expect(device.requests, hasLength(1));
    expect(await _heard(tester), contains('Waiting for the location'));
    device.requests.single.complete(_pin);
    await tester.pumpAndSettle();
    expect(changes.last.location, _pin);
    expect(find.text('The pin is set. Accuracy: 12 m.'), findsOneWidget);
    expect(await _heard(tester), contains('The pin is set.'));
    expect(moments.map((event) => (event.moment, event.source)), [
      (MonoMoment.press, 'button'),
      (MonoMoment.success, 'address-field'),
    ]);
    await tester.pressOn(_typeArea);
    expect(changes.last.location, isNull);
  });

  testWidgets('address-field/refused: a text gives a different way, and the button stays available', (tester) async {
    var settings = 0;
    final moments = await tester.pumpMono(field(spec(hasAreas: false, onOpenSettings: () => settings++)), around: tall);
    final texts = {
      const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.refused):
          'No permission for the location.',
      const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.notAvailable):
          'The location is not available.',
      StateError('A library'): 'The location is not available.',
      const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.blocked): 'The location is blocked.',
    };
    for (final MapEntry(key: problem, value: text) in texts.entries) {
      moments.clear();
      await tester.tap(_locate);
      await tester.pump();
      expect(find.text('Open the settings'), findsNothing);
      device.requests.last.completeError(problem);
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsOneWidget, reason: '$problem');
      expect(await _heard(tester), contains(text));
      expect(moments.last.moment, MonoMoment.error);
    }
    expect([device.requests.length, changes], [4, isEmpty]);
    await tester.pressOn(find.widgetWithText(MonoButton, 'Open the settings'));
    expect(settings, 1);
  });

  testWidgets('address-field/refused: after 30 seconds the button is available again, and a late place sets the pin', (
    tester,
  ) async {
    await tester.pumpMono(field(spec(hasAreas: false)), around: tall);
    bool isBusy() => tester.widget<MonoButton>(find.ancestor(of: _locate, matching: find.byType(MonoButton))).loading;
    await tester.tap(_locate);
    await tester.pump(const Duration(seconds: 29));
    expect(isBusy(), isTrue);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect([isBusy(), find.textContaining('not available')], [false, findsOneWidget]);
    device.requests.single.complete(_pin);
    await tester.pumpAndSettle();
    expect(changes.last.location, _pin);
    // The answer of an old request changes nothing after a new one.
    await tester.tap(_locate);
    await tester.pump(const Duration(seconds: 31));
    await tester.tap(_locate);
    await tester.pump();
    changes.clear();
    device.requests[1].complete(const MonoAddressFieldPin(latitude: 1, longitude: 1));
    await tester.pump();
    expect([changes, isBusy()], [isEmpty, true]);
    device.requests[2].completeError(StateError('No signal'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'address-field/location: a late place changes nothing in a different address, a disabled one, and an area',
    (tester) async {
      final app = GlobalKey<AddressAppState>();
      Widget page({bool enabled = true}) =>
          AddressApp(key: app, start: _start, onChanged: changes.add, location: (_) => spec(), enabled: enabled);
      await tester.pumpMono(page(), around: tall);
      Future<void> ask() async {
        await tester.pressOn(_typePin);
        await tester.tap(_locate);
        await tester.pump();
      }

      await ask();
      app.currentState!.give(
        const MonoAddressFieldValue(country: 'GH', values: {'region': 'South', 'name': 'Alex Kim'}),
      );
      await tester.pumpAndSettle();
      changes.clear();
      device.requests.last.complete(_pin);
      await tester.pumpAndSettle();
      expect([changes, find.text('No pin')], [isEmpty, findsOneWidget]);

      await tester.tap(_locate);
      await tester.pump();
      await tester.pumpMono(page(enabled: false), around: tall);
      device.requests.last.complete(_pin);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.pumpMono(page(), around: tall);

      await tester.tap(_locate);
      await tester.pump();
      await tester.pressOn(_typeArea);
      device.requests.last.complete(_pin);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);

      // The page goes away during the wait.
      await ask();
      await tester.pumpMono(const SizedBox(), around: tall);
      device.requests.last.complete(_pin);
      await tester.pump(const Duration(seconds: 31));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('address-field/location: a saved area and a saved pin that the app does not have now stay', (
    tester,
  ) async {
    const old = MonoAddressFieldValue(
      country: 'GH',
      values: {'region': 'South'},
      location: MonoAddressFieldArea('Lake side'),
    );
    await tester.pumpMono(field(spec(pin: false), initialValue: old), around: tall);
    expect([find.text('Lake side'), find.text('Map pin')], [findsOneWidget, findsNothing]);
    const pinned = MonoAddressFieldValue(country: 'GH', values: {'region': 'South'}, location: _pin);
    await tester.pumpMono(
      KeyedSubtree(
        key: UniqueKey(),
        child: field(spec(pin: false), initialValue: pinned),
      ),
      around: tall,
    );
    expect(find.textContaining('The pin is set.'), findsOneWidget);
  });

  testWidgets('address-field/location: with no pin, a region with no areas has no location', (tester) async {
    final controller = MonoAddressFieldController();
    await tester.pumpMono(
      field(
        spec(pin: false, isRequired: true),
        initialValue: const MonoAddressFieldValue(country: 'GH'),
        controller: controller,
      ),
      around: tall,
    );
    expect(find.text('Place'), findsNothing);
    await tester.select('Region', 'North');
    expect([find.text('Place'), find.text('Hill side')], [findsWidgets, findsOneWidget]);
  });

  testWidgets('address-field/location: the map of the app sets the pin, but not in a different address', (
    tester,
  ) async {
    final app = GlobalKey<AddressAppState>();
    final functions = <ValueChanged<MonoAddressFieldPin>>[];
    await tester.pumpMono(
      AddressApp(
        key: app,
        start: _start,
        onChanged: changes.add,
        location: (value) => spec(
          hasAreas: false,
          map: (context, pin, setPin) {
            functions.add(setPin);
            return Text('Map ${pin?.latitude}');
          },
        ),
      ),
      around: tall,
    );
    expect(find.text('Map null'), findsOneWidget);
    functions.last(_pin);
    await tester.pumpAndSettle();
    expect([changes.last.location, find.text('Map 5.6')], [_pin, findsOneWidget]);
    final old = functions.last;
    app.currentState!.give(const MonoAddressFieldValue(country: 'GH', values: {'name': 'Alex Kim'}));
    await tester.pumpAndSettle();
    changes.clear();
    old(_pin);
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
  });

  testWidgets('address-field/error-timing: a necessary location shows its error at the end of its last control', (
    tester,
  ) async {
    final moments = await tester.pumpMono(field(spec(isRequired: true, hasAreas: false)), around: wide);
    expect(find.text('Place'), findsOneWidget);
    await tester.tap(input('Instructions'));
    await tester.pumpAndSettle();
    moments.clear();
    await tester.tab();
    await tester.pumpAndSettle();
    expect(find.text('Select a location.'), findsNothing);
    await tester.tab();
    await tester.pumpAndSettle();
    expect(find.text('Select a location.'), findsOneWidget);
    expect(moments.map((event) => (event.moment, event.source)), [(MonoMoment.error, 'address-field')]);
    await tester.tap(_locate);
    await tester.pump();
    // While the device finds the place, the user has selected a location.
    expect(find.text('Select a location.'), findsNothing);
    device.requests.single.complete(_pin);
    await tester.pumpAndSettle();
    expect(find.text('Select a location.'), findsNothing);
  });

  testWidgets(
    'address-field/error-timing, address-field/summary: the error of the app and of the server for the location',
    (tester) async {
      await tester.pumpMono(field(spec(), errors: const {'location': 'We do not deliver there.'}), around: tall);
      expect(find.text('We do not deliver there.'), findsOneWidget);

      final form = TestForm();
      await tester.pumpMono(
        FormScope(
          registry: form,
          child: KeyedSubtree(key: const ValueKey(2), child: field(spec())),
        ),
        around: tall,
      );
      expect(form.values.keys, [
        'home.country',
        'home.name',
        'home.phone',
        'home.region',
        'home.city',
        'home.address',
        'home.instructions',
        'home.location',
      ]);
      expect(form.values['home.location'], isNull);
      form.serverErrors = {'home.location': 'Not in our zone'};
      await tester.pumpAndSettle();
      expect(find.text('Not in our zone'), findsOneWidget);
      await tester.pressOn(find.text('Harbor'));
      expect(
        [find.text('Not in our zone'), form.values['home.location']],
        [
          findsNothing,
          {'area': 'Harbor'},
        ],
      );
    },
  );

  testWidgets('address-field/reset: a reset removes the text of a refused location and stops the wait', (tester) async {
    final controller = MonoAddressFieldController();
    await tester.pumpMono(field(spec(hasAreas: false), controller: controller), around: tall);
    await tester.tap(_locate);
    await tester.pump();
    device.requests.last.completeError(
      const MonoAddressFieldLocationException(MonoAddressFieldLocationProblem.refused),
    );
    await tester.pumpAndSettle();
    controller.reset();
    await tester.pumpAndSettle();
    expect(find.text('No pin'), findsOneWidget);
    await tester.tap(_locate);
    await tester.pump();
    controller.reset();
    await tester.pumpAndSettle();
    device.requests.last.complete(_pin);
    await tester.pumpAndSettle();
    expect([changes, find.text('No pin')], [isEmpty, findsOneWidget]);
  });

  testWidgets('address-field/required, address-field/role: the location is one group with its name and its error', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = MonoAddressFieldController();
    await tester.pumpMono(field(spec(isRequired: true, hasAreas: false), controller: controller), around: tall);
    controller.check();
    await tester.pumpAndSettle();
    final group = tester.getSemantics(find.bySemanticsLabel(RegExp('^Place')).first);
    expect([group.label, group.hint], [contains('Required'), 'Not valid, Select a location.']);
    semantics.dispose();
  });
}
