import 'dart:async';

import 'package:flutter/widgets.dart';

import 'form.dart';
import 'form_engine.dart';

/// The data of a form: the name and the value of each field, and the action that sent the form.
///
/// Each value has the type of its field:
///
/// | Field | Value |
/// | --- | --- |
/// | `MonoTextField`, `MonoComposer`, `MonoRichTextEditor` | `String`. The rich text editor gives Markdown. |
/// | `MonoCodeEntry` | `String`, empty for a code that is not complete |
/// | `MonoPhoneField` | `String?`: the number in E.164, for example "+233241234567" |
/// | `MonoMoneyField` | `int?`: the amount in the minor unit, for example 1250 for 12.50 |
/// | `MonoStepper<T>` | `T`: an `int` or a `double` |
/// | `MonoSlider` | `double` |
/// | `MonoSliderRange` | `List<double>`: the start value and the end value |
/// | `MonoSwitch`, `MonoCheckbox` | `bool`. With a `formValue` of the app: this value, or null while it is off. |
/// | `MonoRadioGroup<T>`, `MonoOptionGroup<T>`, `MonoSelect<T>`, `MonoCombobox<T>` | `T?`: the value of the option |
/// | `MonoSegmentedControl<T>` | `T`: the value of the segment |
/// | `MonoMultiCombobox<T>` | `List<T>?`, null with no value |
/// | `MonoDatePicker` | `MonoDate?` |
/// | `MonoDateRangePicker` | `MonoDate?` for the first day, and `MonoDate?` for the last day with its own name |
/// | `MonoLocalePicker` | `String`: the language tag, for example "en-DE" |
/// | `MonoFileUpload` | `List`: the `value` of each file that is ready |
/// | `MonoAddressField` | `String` for each part, for example `delivery.city`. `delivery.location` is a `Map` or null. |
///
/// `jsonEncode(data.values)` operates when each value of the app has a form in JSON. An option with a value of an enum has none:
/// use its name as the value.
@immutable
final class MonoFormData {
  /// Makes the data.
  MonoFormData(Map<String, Object?> values, {this.action}) : values = Map.unmodifiable(values);

  /// The value of each field that has a name and is not disabled. While an animation puts one field in the place of another one
  /// with the same name, it is the value of the new field.
  final Map<String, Object?> values;

  /// The action of the button that sent the form, or null for the primary action.
  final String? action;

  /// The value of the field [name].
  Object? operator [](String name) => values[name];

  // A log does not get the data of the user.
  @override
  String toString() => 'MonoFormData(${values.length} values)';
}

/// The errors by the name of their field. A name with null has no error.
typedef MonoFormErrors = Map<String, String?>;

/// The function that gets the data of a form.
typedef MonoFormSubmit = FutureOr<MonoFormErrors?> Function(MonoFormData data);

/// Sends and resets a [MonoForm] from a different place, and lets a field in a different place belong to it.
///
/// ```dart
/// MonoTextField(label: 'Note', name: 'note', form: controller)
/// ```
///
/// Below the form, [MonoForm.of] gives the same controller. An app that makes one calls [dispose].
class MonoFormController implements Listenable {
  /// Makes a controller for one form.
  MonoFormController();

  final FormEngine _engine = FormEngine();

  /// The values of the fields now.
  Map<String, Object?> get values => _engine.values;

  /// True while the app sends the data.
  bool get isSending => _engine.isSending;

  /// True while the user has unsaved changes: a field with a name has a different value than at the start, in the last send with
  /// success, or after the last reset. The listeners get each change of it.
  ///
  /// This page asks a question before the user leaves it with unsaved changes:
  ///
  /// ```dart
  /// ListenableBuilder(
  ///   listenable: form,
  ///   builder: (context, child) => PopScope(
  ///     canPop: !form.isChanged,
  ///     onPopInvokedWithResult: (didPop, _) async {
  ///       if (didPop) return;
  ///       final leaves = await showMonoDialog(
  ///         context: context,
  ///         title: 'Leave the form?',
  ///         description: 'Your changes are not saved.',
  ///         confirmLabel: 'Leave',
  ///         cancelLabel: 'Continue to edit',
  ///         variant: MonoDialogVariant.destructive,
  ///       );
  ///       if (leaves && context.mounted) Navigator.pop(context);
  ///     },
  ///     child: child!,
  ///   ),
  ///   child: MonoForm(controller: form, onSubmit: save, children: fields),
  /// )
  /// ```
  ///
  /// A value that the app gives to a field is not a change of the user, for example the answer of a server that comes later than
  /// the form. After the user changed the field, it is the answer to this change, and the change stays until the next send.
  bool get isChanged => _engine.isChanged;

  /// Examines the fields and sends the form, the same as a press on the primary action.
  ///
  /// [action] goes with the data. With [validate] false, the form shows no new error and the app gets the data that the form
  /// has, for example for a draft.
  void submit({String? action, bool validate = true}) => _engine.submit(action: action, validate: validate);

  /// Gives each field its first value and removes each error.
  ///
  /// While the app sends the data, [isSending] stays true until its answer, but the errors of this answer do not show.
  void reset() => _engine.reset();

  @override
  void addListener(VoidCallback listener) => _engine.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _engine.removeListener(listener);

  /// Ends the controller.
  void dispose() => _engine.dispose();
}

/// The internal part of [controller], for the form and for the `FieldConfig` of a field. An app does not use it.
FormEngine? engineOf(MonoFormController? controller) => controller?._engine;
