import '../address_field/address_value.dart';
import '../file_upload/upload_model.dart';

/// Ready checks for the `validator` of a field.
///
/// A field with `isRequired` adds no check, because only the app knows the text of its error:
///
/// ```dart
/// MonoPhoneField(
///   label: 'Phone number',
///   name: 'phone',
///   isRequired: true,
///   validator: MonoValidators.notEmpty('Enter your phone number'),
/// )
/// ```
abstract final class MonoValidators {
  /// Gives [error] for a field with no value. It is correct for each type of field.
  ///
  /// These fields have no value:
  ///
  /// - a text with no character, or with only spaces
  /// - a phone number with only the country code, and a code that is not complete
  /// - options with no selected option, and a date field with no date
  /// - a checkbox that is off
  /// - a file upload with no file that is ready.
  ///
  /// The number 0 is a value.
  ///
  /// A different check can follow it:
  ///
  /// ```dart
  /// validator: (value) =>
  ///     MonoValidators.notEmpty('Enter your email address')(value) ??
  ///     (value.contains('@') ? null : 'Add the at sign, for example sam@example.com'),
  /// ```
  static String? Function(Object? value) notEmpty(String error) =>
      (value) => isEmptyValue(value) ? error : null;
}

/// True for the value of a field with no data.
bool isEmptyValue(Object? value) => switch (value) {
  null || false => true,
  final String text => text.trim().isEmpty,
  // The form does not send a file that failed or that is on its way.
  final Iterable<Object?> items => items.every((item) => item is MonoUploadItem && item.state != MonoUploadState.ready),
  // The texts of an address.
  final Map<Object?, Object?> texts => texts.values.every(isEmptyValue),
  MonoAddressFieldValue(:final values, :final location) => location == null && isEmptyValue(values),
  _ => false,
};
