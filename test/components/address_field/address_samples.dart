import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/field_frame.dart';
import 'package:monorithm_ui/src/base/option_row.dart';

import '../../common/mono_tester.dart';

export '../../common/common_tests.dart';
export '../../common/mono_tester.dart';

/// A window that shows all parts of an address.
const tall = Around(size: Size(390, 3000));

/// A computer with a mouse.
const wide = Around(size: Size(900, 2000), density: MonoDensity.pointer);

/// The cities of each region.
const cities = {
  'North': ['Tamale', 'Yendi'],
  'South': ['Accra', 'Tema'],
};

/// The areas of each region.
const areas = {
  'North': ['Hill side'],
  'South': ['Harbor', 'Old town'],
};

/// The options with the names [names].
List<MonoAddressFieldOption> optionsOf(List<String>? names) => [
  for (final name in names ?? const <String>[]) MonoAddressFieldOption(value: name, label: name),
];

/// Ghana: a region with cities, a free address, and instructions.
final MonoAddressFieldFormat ghana = MonoAddressFieldFormat(
  country: 'GH',
  note: 'The region sets the cities.',
  parts: [
    const MonoAddressFieldPart(part: 'name', label: 'Contact name', width: MonoAddressFieldWidth.half),
    const MonoAddressFieldPart(part: 'phone', label: 'Phone', width: MonoAddressFieldWidth.half),
    MonoAddressFieldPart(
      part: 'region',
      label: 'Region',
      width: MonoAddressFieldWidth.half,
      clears: const ['city'],
      options: (_) => optionsOf(['North', 'South']),
    ),
    MonoAddressFieldPart(
      part: 'city',
      label: 'City or town',
      width: MonoAddressFieldWidth.half,
      missing: 'Type the city or the town.',
      clears: const ['address'],
      suggestions: (values) => cities[values['region']] ?? const [],
    ),
    const MonoAddressFieldPart(part: 'address', label: 'Address'),
    const MonoAddressFieldPart(part: 'instructions', label: 'Instructions', optional: true),
  ],
  lines: const ['{name}', '{phone}', '{address}', '{city}, {region}', '{instructions}'],
);

/// Germany: a postal code with a check, and with a search when [fill] is not null.
MonoAddressFieldFormat germany({
  Future<MonoAddressFieldTexts?> Function(String value)? fill,
  bool isPhoneOptional = false,
}) => MonoAddressFieldFormat(
  country: 'DE',
  parts: [
    const MonoAddressFieldPart(part: 'name', label: 'Full name'),
    const MonoAddressFieldPart(part: 'line1', label: 'Street'),
    const MonoAddressFieldPart(part: 'line2', label: 'Address line 2', optional: true),
    MonoAddressFieldPart(
      part: 'postalCode',
      label: 'Postal code',
      width: MonoAddressFieldWidth.third,
      keyboardType: TextInputType.number,
      validator: (value, _) => RegExp(r'^\d{5}$').hasMatch(value) ? null : 'Type 5 digits.',
      fill: fill,
    ),
    const MonoAddressFieldPart(part: 'city', label: 'City', width: MonoAddressFieldWidth.twoThirds),
    MonoAddressFieldPart(part: 'phone', label: 'Phone', optional: isPhoneOptional),
  ],
  lines: const ['{name}', '{line1}', '{postalCode} {city}', '{phone}'],
);

/// Egypt: the texts are in Arabic, and it has no phone number.
final MonoAddressFieldFormat egypt = MonoAddressFieldFormat(
  country: 'EG',
  locale: const Locale('ar'),
  parts: [
    const MonoAddressFieldPart(part: 'name', label: 'Full name'),
    MonoAddressFieldPart(part: 'city', label: 'City', suggestions: (_) => const [cairo, 'Giza']),
    const MonoAddressFieldPart(part: 'postalCode', label: 'Postal code'),
  ],
  lines: const ['{name}', '{city}', '{postalCode}'],
);

/// A city in Arabic.
const cairo = '\u0627\u0644\u0642\u0627\u0647\u0631\u0629';

/// The three formats.
final List<MonoAddressFieldFormat> formats = [ghana, germany(), egypt];

/// A complete address in Germany.
const berlin = MonoAddressFieldValue(
  country: 'DE',
  values: {
    'name': 'Sam Rivera',
    'line1': '12 Long Street',
    'postalCode': '10115',
    'city': 'Berlin',
    'phone': '+4930123456',
  },
);

/// The control with the label [label].
Finder part(String label) => find
    .byWidgetPredicate(
      (widget) => switch (widget) {
        MonoTextField(label: final own) => own == label,
        MonoPhoneField(label: final own) => own == label,
        MonoSelect<String>(label: final own) => own == label,
        MonoCombobox<String>(label: final own) => own == label,
        _ => false,
      },
    )
    .first;

/// The text input in [part].
Finder input(String label) => find.descendant(of: part(label), matching: find.byType(EditableText)).first;

/// The text in the part [label].
String textIn(WidgetTester tester, String label) =>
    tester.widget<EditableText>(input(label)).controller.text.replaceAll('\u00a0', ' ');

/// The error that the part [label] shows, or null.
String? errorIn(WidgetTester tester, String label) => switch (tester.widget(part(label))) {
  MonoTextField(:final error) => error,
  MonoPhoneField(:final error) => error,
  MonoSelect<String>(:final error) => error,
  MonoCombobox<String>(:final error) => error,
  _ => null,
};

/// The value of the list [label].
String? choiceIn(WidgetTester tester, String label) => tester.widget<MonoSelect<String>>(part(label)).value;

/// The labels of the parts, in their sequence.
List<String> labels(WidgetTester tester) => [
  for (final frame in tester.widgetList<FieldFrame>(find.byType(FieldFrame))) frame.label,
];

/// Actions of a user on an address.
extension AddressTester on WidgetTester {
  /// Presses [finder].
  Future<void> pressOn(Finder finder) async {
    await tap(finder);
    await pumpAndSettle();
  }

  /// Types [text] into the part [label].
  Future<void> typeIn(String label, String text) async {
    await showKeyboard(input(label));
    await pump();
    testTextInput.enterText(text);
    await pumpAndSettle();
  }

  /// Selects [option] in the list [label].
  Future<void> select(String label, String option) async {
    await pressOn(find.descendant(of: part(label), matching: find.byType(FieldBox)));
    await pressOn(find.ancestor(of: find.text(option, findRichText: true), matching: find.byType(OptionRow)).last);
  }

  /// Moves the focus out of the address.
  Future<void> leave() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpAndSettle();
  }
}

/// An address with the state of an app.
class AddressApp extends StatefulWidget {
  /// Makes the app. [correct] changes an address in the function of the app.
  const AddressApp({
    super.key,
    required this.start,
    this.formats,
    this.onChanged,
    this.onCompleteChanged,
    this.location,
    this.correct,
    this.controller,
    this.enabled = true,
    this.errors = const {},
  });

  /// The first address.
  final MonoAddressFieldValue start;

  /// The formats.
  final List<MonoAddressFieldFormat>? formats;

  /// Gets each change.
  final ValueChanged<MonoAddressFieldValue>? onChanged;

  /// Gets the state of the address.
  final ValueChanged<bool>? onCompleteChanged;

  /// The location for an address.
  final MonoAddressFieldLocationSpec? Function(MonoAddressFieldValue value)? location;

  /// Changes the address.
  final MonoAddressFieldValue Function(MonoAddressFieldValue value)? correct;

  /// The controller.
  final MonoAddressFieldController? controller;

  /// False disables the address.
  final bool enabled;

  /// The errors of the app.
  final Map<String, String> errors;

  @override
  State<AddressApp> createState() => AddressAppState();
}

/// The state of [AddressApp].
class AddressAppState extends State<AddressApp> {
  /// The address of the app.
  late MonoAddressFieldValue value = widget.start;

  /// Gives a different address.
  void give(MonoAddressFieldValue next) => setState(() => value = next);

  @override
  Widget build(BuildContext context) => MonoAddressField(
    label: 'Delivery address',
    formats: widget.formats ?? formats,
    value: value,
    onChanged: (next) {
      widget.onChanged?.call(next);
      setState(() => value = widget.correct?.call(next) ?? next);
    },
    onCompleteChanged: widget.onCompleteChanged,
    location: widget.location?.call(value),
    controller: widget.controller,
    enabled: widget.enabled,
    errors: widget.errors,
  );
}
