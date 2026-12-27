import 'package:flutter/widgets.dart';

import '../../base/field_value.dart';
import 'address_format.dart';
import 'address_state.dart';

/// The form of the parts of an address. It gives each part to the form of the page, with the name of the address before the name
/// of the part: `delivery.city`.
final class AddressParts extends FormRegistry {
  /// Makes the form of the parts of [_address].
  AddressParts(this._address);

  final AddressState _address;
  final List<_AddressEntry> _entries = [];
  FormRegistry? _form;

  /// True while the address examines all its parts. The summary then emits the moment, and not each part.
  bool isChecking = false;

  /// The form of the page.
  FormRegistry? get form => _form;

  set form(FormRegistry? next) {
    if (next == _form) return;
    final before = _form;
    _form = next;
    for (final entry in _entries) {
      before?.remove(entry);
      next?.add(entry);
    }
  }

  /// The field of the part [part], or null.
  FormEntry? fieldOf(String part) => _entries.where((entry) => entry.part == part).lastOrNull?.field;

  /// Tells the form that the user changed the part [part].
  void tellChange(String part) {
    final form = _form;
    if (form == null) return;
    _entries.where((entry) => entry.part == part).forEach(form.changed);
  }

  /// Takes all parts out of the form of the page.
  void leave() => form = null;

  @override
  void add(FormEntry field) {
    final entry = _AddressEntry(_address, field);
    _entries.add(entry);
    _form?.add(entry);
  }

  @override
  void remove(FormEntry field) {
    final entry = _entries.where((entry) => entry.field == field).firstOrNull;
    if (entry == null) return;
    _entries.remove(entry);
    _form?.remove(entry);
    _address.onPartGone(entry.part);
  }

  // The address gets each change from its parts.
  @override
  void changed(FormEntry field) {}

  // The address gives each part its error.
  @override
  String? serverErrorOf(String name) => null;

  @override
  bool get isSending => _form?.isSending ?? false;

  @override
  bool get isQuiet => isChecking || (_form?.isQuiet ?? false);

  @override
  void submitFrom(FormEntry field) {
    final entry = _entries.where((entry) => entry.field == field).firstOrNull;
    if (entry != null) _form?.submitFrom(entry);
  }

  @override
  void submit({String? action, bool validate = true}) => _form?.submit(action: action, validate: validate);
}

/// A part of an address in the form of the page.
class _AddressEntry implements FormEntry {
  _AddressEntry(this._address, this.field) : part = field.name!;

  final AddressState _address;

  /// The field of the part.
  final FormEntry field;

  /// The key of the part.
  final String part;

  @override
  String? get name => _address.nameOf(part);

  @override
  String get label => _address.labelOf(part);

  @override
  bool get isEnabled => _address.widget.enabled;

  @override
  Object? get formValue => _address.formValueOf(part);

  // The phone field tells by itself that its number is not complete.
  @override
  String? get shownError => _address.errorOf(part) ?? (part == phonePart ? field.shownError : null);

  @override
  BuildContext get context => field.context;

  @override
  bool check() => _address.checkPart(part);

  @override
  void reset() => _address.reset();

  @override
  void takeFocus() => field.takeFocus();
}
