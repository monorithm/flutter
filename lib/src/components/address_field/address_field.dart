import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../base/field_group.dart';
import '../../base/text_style.dart';
import '../../base/tone.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../alert/alert.dart';
import '../combobox/combobox_option.dart';
import '../form/form_controller.dart';
import 'address_format.dart';
import 'address_location.dart';
import 'address_location_spec.dart';
import 'address_part.dart';
import 'address_state.dart';
import 'address_value.dart';

export 'address_format.dart'
    show
        MonoAddressFieldFormat,
        MonoAddressFieldLine,
        MonoAddressFieldOption,
        MonoAddressFieldPart,
        MonoAddressFieldTexts,
        MonoAddressFieldWidth;
export 'address_location_spec.dart';
export 'address_state.dart' show MonoAddressFieldController;
export 'address_value.dart';

/// A set of fields for one address. The country comes first, and it sets the fields, their labels, their sequence, and the necessary
/// fields. Use it for example for a delivery, a booking, or a profile.
///
/// The app gives the format of each country: the package has no address data of its own.
///
/// ```dart
/// MonoForm(
///   onSubmit: (form) => send(form.values), // {'delivery.country': 'DE', 'delivery.city': 'Berlin', ...}
///   children: [
///     MonoAddressField(label: 'Delivery address', name: 'delivery', formats: formats),
///   ],
/// )
/// ```
///
/// - **The form.** Each part is a field of the form, with the name of the address before its own name. Thus the summary of the form
///   has each part with an error, and the server can give an error for `delivery.city`. The location is one value,
///   `delivery.location`: a map with the area, or with the latitude and the longitude.
/// - **With no form.** Call [MonoAddressFieldController.check] before you use the address. The field then shows its own summary.
/// - **The privacy.** The field puts no address in a moment and in a log. Do not put it in the name or in the arguments of a route, in
///   the restoration data, or in an error report.
/// - **A TV, a car, and a watch** do not show an address field. Send the task to a phone, or show the saved places.
class MonoAddressField extends StatefulWidget {
  /// Makes an address field.
  const MonoAddressField({
    super.key,
    required this.label,
    required this.formats,
    this.value,
    this.initialValue,
    this.onChanged,
    this.onCompleteChanged,
    this.controller,
    this.location,
    this.locale,
    this.errors = const {},
    this.autofill = true,
    this.enabled = true,
    this.disabledReason,
    this.name,
    this.form,
    this.onFocusChange,
  });

  /// The name of the group for a screen reader, for example "Delivery address". It does not show.
  final String label;

  /// The format of each country that the app accepts.
  final List<MonoAddressFieldFormat> formats;

  /// The address of the app. Null: the field keeps its own address. A change from an address to null empties the field.
  final MonoAddressFieldValue? value;

  /// The address at the start and after a reset. With no country, it has the region of the locale, or the first format. A saved
  /// address of a country with no format shows no country: the user selects one.
  final MonoAddressFieldValue? initialValue;

  /// Called one time for each change.
  final ValueChanged<MonoAddressFieldValue>? onChanged;

  /// Called when a change of the user makes the address complete, and when it is not complete now. The address is complete when each
  /// necessary part has a value and each part is correct.
  final ValueChanged<bool>? onCompleteChanged;

  /// Examines an address that is not in a form.
  final MonoAddressFieldController? controller;

  /// The area or the pin, when a person must find the place. It can be different for each country.
  final MonoAddressFieldLocationSpec? location;

  /// The locale that gives the country at the start. The default is the locale of the app.
  final Locale? locale;

  /// The errors of the app by the key of the part, for example `{'city': 'We do not deliver to this city.'}`. The other keys are
  /// `country` and `location`. The error of the field itself comes first.
  final Map<String, String> errors;

  /// False: the system does not fill the address. Each address is a group of its own for the autofill, thus the autofill of one
  /// address does not change a different one.
  final bool autofill;

  /// False disables all parts.
  final bool enabled;

  /// The cause of the disabled state. It shows below the country.
  final String? disabledReason;

  /// The start of the names in the data of the form. Null: the form examines the address and does not send it.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// Called when the focus comes into the address, and when it goes out. A move between two parts gives no message.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoAddressField> createState() => _MonoAddressFieldState();
}

class _MonoAddressFieldState extends AddressState {
  List<MonoComboboxOption<String>> _countries = const [];
  (List<MonoAddressFieldFormat>, MonoLocalizations, MonoFormats)? _countriesOf;

  /// The countries of the app, in the sequence of the language.
  List<MonoComboboxOption<String>> _countryOptions(BuildContext context) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final source = (widget.formats, words, formats);
    if (source == _countriesOf) return _countries;
    _countriesOf = source;
    return _countries = [
      for (final format in widget.formats)
        MonoComboboxOption(
          value: format.country,
          label: format.name ?? words.phoneFieldCountryName(format.country),
          keywords: [format.country, ...words.phoneFieldCountryOtherNames(format.country)],
        ),
    ]..sort((a, b) => formats.compare(a.label, b.label));
  }

  @override
  Widget build(BuildContext context) {
    reviewErrors();
    return AutofillGroup(
      // Only a form that is complete keeps the data.
      onDisposeAction: AutofillContextAction.cancel,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: widget.label,
        child: FieldGroup(
          form: parts,
          onFocusChange: widget.onFocusChange,
          builder: (context, tell) {
            tellGroup = tell;
            return Align(
              alignment: AlignmentDirectional.topStart,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AddressFieldGeometry(context.mono).formMaxWidth),
                child: LayoutBuilder(builder: _rows),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _rows(BuildContext context, BoxConstraints constraints) {
    final geometry = AddressFieldGeometry(context.mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final country = value.country;
    final format = this.format;
    final spec = widget.location;
    final cells = <(double, Widget)>[
      (
        1,
        AddressChoice(
          key: const ValueKey(countryPart),
          label: words.addressFieldCountry,
          options: _countryOptions(context),
          value: format == null ? '' : country,
          onChanged: changeCountry,
          onFocusChange: (focused) => onPartFocus(countryPart, focused),
          help: format?.note,
          error: errorOf(countryPart),
          isRequired: true,
          autofillHints: widget.autofill ? const [AutofillHints.countryName] : const [],
          enabled: widget.enabled,
          disabledReason: widget.disabledReason,
          name: countryPart,
        ),
      ),
      if (summary.isNotEmpty)
        (
          1,
          MonoAlert(
            key: const ValueKey('summary'),
            tone: MonoTone.danger,
            title: words.addressFieldSummary(formats.number(summary.length), summary.length),
            text: formats.list([for (final part in summary) labelOf(part)]),
          ),
        ),
      for (final part in format?.parts ?? const <MonoAddressFieldPart>[])
        (
          part.width.share,
          AddressPartField(
            // A personal part stays when the country changes. Each other part is new.
            key: ValueKey((isPersonal(part.part) ? '' : country, part.part)),
            address: this,
            part: part,
          ),
        ),
      if (spec != null && hasLocation(value))
        (
          1,
          AddressLocationField(
            key: ValueKey((round, country, locationPart)),
            address: this,
            spec: spec,
            source: source,
          ),
        ),
    ];
    // Two fields in one row are too narrow for a large text.
    final isWide = constraints.maxWidth >= geometry.formColumnsFrom && !isLargeText(context);
    final widths = isWide
        ? rowWidths([for (final (share, _) in cells) share], constraints.maxWidth, geometry.formColumnGap)
        : List.filled(cells.length, constraints.maxWidth);
    return Wrap(
      spacing: geometry.formColumnGap,
      runSpacing: geometry.formRowGap,
      children: [
        for (final (index, (_, cell)) in cells.indexed) SizedBox(key: cell.key, width: widths[index], child: cell),
      ],
    );
  }
}

/// The width of each cell. [shares] are the parts of the full width [width], and [gap] is between two cells of a row. The cells of a row
/// that is not full become wider by the same distance.
List<double> rowWidths(List<double> shares, double width, double gap) {
  final widths = <double>[];
  var start = 0;
  var used = 0.0;
  void endRow() {
    final count = widths.length - start;
    if (count == 0) return;
    // A small part of a pixel keeps the row on one line.
    final free = math.max(0, width - used - gap * (count - 1)) / count - 0.01;
    for (var i = start; i < widths.length; i++) {
      widths[i] += free;
    }
    start = widths.length;
    used = 0;
  }

  for (final share in shares) {
    final own = (width + gap) * share - gap;
    if (widths.length > start && used + own + gap * (widths.length - start) > width + 0.5) endRow();
    widths.add(own);
    used += own;
  }
  endRow();
  return widths;
}
