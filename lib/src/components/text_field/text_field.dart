import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../base/focus_ring.dart';
import '../../base/pressable.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../form/form_controller.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/money.dart';
import '../../theme/mono_theme.dart';
import 'entry_field.dart';
import 'entry_format.dart';

/// The type of the value of a [MonoTextField].
///
/// It gives the keyboard of a phone, the action key, the capital letters, and the autofill. It adds no check: use
/// [MonoTextField.validator], and examine the value on the server too.
enum MonoTextFieldType {
  /// A name, a description, or a different text.
  text,

  /// An email address. The action key is Next.
  email,

  /// A phone number. The action key is Next.
  phone,

  /// A code of digits, for example from a message. The action key is Done.
  code,

  /// The password of a sign-in, with a button that shows it. The action key is Go.
  password,

  /// A new password, with a button that shows it. The action key is Go.
  newPassword,

  /// The name of the user on a sign-in form. The action key is Next.
  username,

  /// An amount as a text. For an amount as a number, use [MonoMoneyField]. The action key is Done.
  amount,

  /// The words of a search, with a search icon. The action key is Search.
  search,

  /// A message. It starts with a capital letter. The action key is Send.
  message;

  bool get _isSecret => this == password || this == newPassword;

  /// Digits, phone numbers, and codes go from left to right in each layout.
  bool get _isLeftToRight => this == phone || this == code || this == amount;

  /// The keyboard does not correct a name, an address, a number, or a password.
  bool get _corrects => this == text || this == search || this == message;

  TextInputType? get _keyboard => switch (this) {
    email => TextInputType.emailAddress,
    phone => TextInputType.phone,
    code => TextInputType.number,
    amount => const TextInputType.numberWithOptions(decimal: true),
    password || newPassword => TextInputType.visiblePassword,
    search => TextInputType.webSearch,
    text || username || message => TextInputType.text,
  };

  TextInputAction? get _action => switch (this) {
    text => null,
    email || phone || username => TextInputAction.next,
    code || amount => TextInputAction.done,
    password || newPassword => TextInputAction.go,
    search => TextInputAction.search,
    message => TextInputAction.send,
  };

  List<String>? get _autofill {
    // iOS has no type for these two values.
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    return switch (this) {
      email => const [AutofillHints.email],
      phone => [if (isIos) AutofillHints.telephoneNumber else AutofillHints.telephoneNumberNational],
      code => const [AutofillHints.oneTimeCode],
      password => const [AutofillHints.password],
      newPassword => const [AutofillHints.newPassword],
      username => const [AutofillHints.username],
      amount => [if (!isIos) AutofillHints.transactionAmount],
      text || search || message => null,
    };
  }
}

/// A field for one value that the user types, with a label, a help text, and an error.
///
/// ```dart
/// MonoTextField(
///   label: 'Email',
///   type: MonoTextFieldType.email,
///   validator: (value) => value.contains('@') ? null : 'Add the at sign, for example sam@example.com',
///   onChanged: (value) => email = value,
/// )
/// ```
///
/// The field keeps its text, or the app gives it with [value] or with [controller]. The error of [validator] shows after
/// the user leaves the field, or when the form sends its data. It never shows at a key.
class MonoTextField extends StatefulWidget {
  /// Makes a field with one line.
  const MonoTextField({
    super.key,
    required this.label,
    this.type = MonoTextFieldType.text,
    this.value,
    this.initialValue,
    this.onChanged,
    this.controller,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
    this.placeholder,
    this.optional = false,
    this.optionalLabel,
    this.help,
    this.error,
    this.warning,
    this.disabledReason,
    this.enabled = true,
    this.readOnly = false,
    this.isRequired = false,
    this.name,
    this.form,
    this.validator,
    this.warningValidator,
    this.onSave,
    this.onSubmitted,
    this.startIcon,
    this.prefix,
    this.currency,
    this.hint,
    this.maxLength,
    this.valueLocale,
    this.locale,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization,
    this.autofillHints,
    this.inputFormatters,
  }) : _isMultiline = false,
       minLines = null,
       maxLines = 1,
       limit = null,
       counterFrom = null,
       assert(controller == null || (value == null && initialValue == null), 'Give a controller or a value'),
       assert(prefix == null || currency == null, 'The currency is the prefix');

  /// Makes a field for a long text. It grows with its text, and a mouse can make it higher.
  const MonoTextField.multiline({
    super.key,
    required this.label,
    this.type = MonoTextFieldType.text,
    this.value,
    this.initialValue,
    this.onChanged,
    this.controller,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
    this.placeholder,
    this.optional = false,
    this.optionalLabel,
    this.help,
    this.error,
    this.warning,
    this.disabledReason,
    this.enabled = true,
    this.readOnly = false,
    this.isRequired = false,
    this.name,
    this.form,
    this.validator,
    this.warningValidator,
    this.onSave,
    this.minLines,
    this.maxLines,
    this.limit,
    this.counterFrom,
    this.valueLocale,
    this.locale,
    this.textCapitalization,
    this.autofillHints,
    this.inputFormatters,
  }) : _isMultiline = true,
       onSubmitted = null,
       startIcon = null,
       prefix = null,
       currency = null,
       hint = null,
       maxLength = null,
       keyboardType = null,
       textInputAction = null,
       assert(
         type != MonoTextFieldType.password && type != MonoTextFieldType.newPassword,
         'A password has one line: use MonoTextField',
       ),
       assert(controller == null || (value == null && initialValue == null), 'Give a controller or a value');

  final bool _isMultiline;

  /// The label above the field. It shows at all times.
  final String label;

  /// The type of the value.
  final MonoTextFieldType type;

  /// The text from the app. Null: the field keeps its own text. A change from a text to null empties the field.
  final String? value;

  /// The text at the start and after a reset of the form.
  final String? initialValue;

  /// Called one time for each change by the user.
  final ValueChanged<String>? onChanged;

  /// The text and the selection from the app, in place of [value]. The app disposes it.
  final TextEditingController? controller;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// Called when the field gets or loses the focus.
  final ValueChanged<bool>? onFocusChange;

  /// True gives the focus to the field at the start.
  final bool autofocus;

  /// A sample of the value. It goes away when the user types, thus it cannot replace the label or the help text.
  final String? placeholder;

  /// True shows the word optional after the label.
  final bool optional;

  /// A different text for the word optional.
  final String? optionalLabel;

  /// The line below the field. Tell the value to write.
  final String? help;

  /// The error of the app, for example from the server. It replaces the help text.
  final String? error;

  /// A warning. The value stays valid.
  final String? warning;

  /// The cause of the disabled state. It replaces the help text while [enabled] is false.
  final String? disabledReason;

  /// False disables the field.
  final bool enabled;

  /// True: the user can select and copy the text, but not change it.
  final bool readOnly;

  /// True: a screen reader tells that the field is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The name of the value in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// Examines the text when the user leaves the field, at Enter, and when the form sends its data. A text is the error.
  final String? Function(String value)? validator;

  /// Examines a correct text at the same time as [validator]. A text is a warning, and the value stays valid.
  final String? Function(String value)? warningValidator;

  /// Saves the text when the user leaves the field and at Enter, if the user changed it. An exception means that the text
  /// is not saved: the field calls it again at the next end of the edit.
  final FutureOr<void> Function(String value)? onSave;

  /// Called for Enter and for the action key of the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// The icon at the start. A search field has the search icon.
  final Widget? startIcon;

  /// A text before the value, for example https://.
  final String? prefix;

  /// The ISO 4217 code of the currency of an amount, for its symbol, for example EUR.
  final String? currency;

  /// The key that moves the focus to the field, for example the slash key. It shows only on a computer. The app connects
  /// the key.
  ///
  /// This is not the sample text of an empty field: for that text, use [placeholder].
  final String? hint;

  /// The maximum number of characters. The field takes no more.
  final int? maxLength;

  /// The minimum number of lines.
  final int? minLines;

  /// The maximum number of lines. Then the text scrolls. Null: the field grows with its text.
  final int? maxLines;

  /// The limit of the characters. A counter shows it when the limit is near. The user can type more: examine the text with
  /// [validator].
  final int? limit;

  /// The count that the counter shows from. The default is 90 % of [limit].
  final int? counterFrom;

  /// The language of the text, if it is not the language of the page, for example an address in Japanese.
  final Locale? valueLocale;

  /// The locale of the numbers. The default is the locale of the app.
  final Locale? locale;

  /// A different keyboard than that of [type].
  final TextInputType? keyboardType;

  /// A different action key than that of [type].
  final TextInputAction? textInputAction;

  /// Different capital letters than those of [type].
  final TextCapitalization? textCapitalization;

  /// A different autofill than that of [type], see [AutofillHints]. An empty list turns the autofill off.
  final Iterable<String>? autofillHints;

  /// Changes of the text during the input. Do not change a text that has a composition.
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<MonoTextField> createState() => _MonoTextFieldState();
}

class _MonoTextFieldState extends State<MonoTextField> {
  bool _showsPassword = false;

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final currency = widget.currency;
    final affix = currency == null
        ? null
        : MonoMoney.affix(currency, locale: MonoFormats.of(context, locale: widget.locale).locale);
    return EntryField<String>(
      label: widget.label,
      format: const PlainFormat(),
      empty: '',
      value: widget.value,
      initialValue: widget.initialValue,
      onChanged: widget.onChanged,
      controller: widget.controller,
      focusNode: widget.focusNode,
      onFocusChange: widget.onFocusChange,
      autofocus: widget.autofocus,
      placeholder: widget.placeholder ?? affix?.sample,
      optional: widget.optional,
      optionalLabel: widget.optionalLabel,
      help: widget.help,
      error: widget.error,
      warning: widget.warning,
      disabledReason: widget.disabledReason,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      isRequired: widget.isRequired,
      name: widget.name,
      form: widget.form,
      validator: widget.validator,
      warningValidator: widget.warningValidator,
      onSave: widget.onSave,
      onSubmitted: widget.onSubmitted,
      start: widget.startIcon ?? (type == MonoTextFieldType.search ? const MonoIcon(MonoIcons.search) : null),
      prefix: affix != null && affix.isAtStart ? affix.symbol : widget.prefix,
      suffix: affix != null && !affix.isAtStart ? affix.symbol : null,
      hint: widget.hint,
      end: type._isSecret && !widget._isMultiline ? _passwordButton(context) : null,
      obscureText: type._isSecret && !_showsPassword,
      isMultiline: widget._isMultiline,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      limit: widget.limit,
      counterFrom: widget.counterFrom,
      valueLocale: widget.valueLocale,
      numbersLocale: widget.locale,
      isLeftToRight: type._isLeftToRight,
      keyboardType: widget._isMultiline ? TextInputType.multiline : widget.keyboardType ?? type._keyboard,
      textInputAction: widget._isMultiline ? null : widget.textInputAction ?? type._action,
      textCapitalization:
          widget.textCapitalization ??
          (type == MonoTextFieldType.message ? TextCapitalization.sentences : TextCapitalization.none),
      autocorrect: type._corrects,
      autofillHints: widget.autofillHints ?? type._autofill,
      inputFormatters: [
        ...?widget.inputFormatters,
        if (widget.maxLength case final length?)
          LengthLimitingTextInputFormatter(
            length,
            maxLengthEnforcement: MaxLengthEnforcement.truncateAfterCompositionEnds,
          ),
      ],
    );
  }

  Widget _passwordButton(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final name = _showsPassword ? words.textFieldHidePassword : words.textFieldShowPassword;
    return Pressable(
      source: 'icon-button',
      label: name,
      tip: name,
      // The user continues to type.
      focusOnPress: false,
      onPressed: widget.enabled ? () => setState(() => _showsPassword = !_showsPassword) : null,
      builder: (context, state) => FocusRing(
        show: state.ring,
        radius: mono.radius.sm,
        child: MonoIcon(
          _showsPassword ? MonoIcons.hide : MonoIcons.view,
          color: state.hovered || state.pressed ? mono.color.fg : mono.color.fgMuted,
        ),
      ),
    );
  }
}

/// A field for an amount of money. Its value is an integer of the minor unit of the currency: 2550 for 25.50 EUR.
///
/// The user can type the amount with the signs of the locale or of a different locale. When the user leaves the field, the
/// text gets the format of the locale. A text that is not an amount, or that can be two amounts, shows an error, and the
/// text stays.
class MonoMoneyField extends StatelessWidget {
  /// Makes a field for an amount in [currency].
  const MonoMoneyField({
    super.key,
    required this.label,
    required this.currency,
    this.value,
    this.initialValue,
    this.onChanged,
    this.allowsNegative = false,
    this.focusNode,
    this.onFocusChange,
    this.autofocus = false,
    this.placeholder,
    this.optional = false,
    this.optionalLabel,
    this.help,
    this.error,
    this.warning,
    this.disabledReason,
    this.enabled = true,
    this.readOnly = false,
    this.isRequired = false,
    this.name,
    this.form,
    this.validator,
    this.warningValidator,
    this.onSave,
    this.onSubmitted,
    this.invalidLabel,
    this.locale,
    this.textInputAction,
  });

  /// The label above the field.
  final String label;

  /// The ISO 4217 code of the currency of the price, for example EUR. A change of the currency keeps the integer.
  final String currency;

  /// The amount from the app in the minor unit. Null: the field keeps its own amount. A change from an amount to null empties
  /// the field.
  ///
  /// The field has no controller. To set or to empty it, keep the amount of [onChanged] in the state of the app, give it here,
  /// and change it to a new amount or to null.
  ///
  /// The app gets null for a text that is not an amount, thus it cannot remove this text with null. A reset of the form removes
  /// it.
  final int? value;

  /// The amount at the start and after a reset of the form.
  final int? initialValue;

  /// Called one time for each change by the user. Null: the field is empty, or its text is not an amount.
  final ValueChanged<int?>? onChanged;

  /// True: the user can type a negative amount, for example for a refund. The field always shows a negative amount of the
  /// app.
  final bool allowsNegative;

  /// The focus of the field.
  final FocusNode? focusNode;

  /// Called when the field gets or loses the focus.
  final ValueChanged<bool>? onFocusChange;

  /// True gives the focus to the field at the start.
  final bool autofocus;

  /// A sample of the amount. The default is the amount zero.
  final String? placeholder;

  /// True shows the word optional after the label.
  final bool optional;

  /// A different text for the word optional.
  final String? optionalLabel;

  /// The line below the field.
  final String? help;

  /// The error of the app.
  final String? error;

  /// A warning. The amount stays valid.
  final String? warning;

  /// The cause of the disabled state.
  final String? disabledReason;

  /// False disables the field.
  final bool enabled;

  /// True: the user can select and copy the amount, but not change it.
  final bool readOnly;

  /// True: a screen reader tells that the field is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The name of the amount in the data of the form. The form sends the integer.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// Examines the amount at the end of the edit and when the form sends its data. A text is the error.
  final String? Function(int? value)? validator;

  /// Examines a correct amount at the same time as [validator]. A text is a warning.
  final String? Function(int? value)? warningValidator;

  /// Saves the amount when the user leaves the field and at Enter, if the user changed it. An exception means that the
  /// amount is not saved.
  final FutureOr<void> Function(int? value)? onSave;

  /// Called for Enter and for the action key of the keyboard.
  final ValueChanged<int?>? onSubmitted;

  /// The error of a text that is not an amount. It gets a sample in the format of the locale.
  final String Function(String sample)? invalidLabel;

  /// The locale of the digits and the signs. The default is the locale of the app.
  final Locale? locale;

  /// A different action key than Done.
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final locale = MonoFormats.of(context, locale: this.locale).locale;
    final affix = MonoMoney.affix(currency, locale: locale);
    return EntryField<int?>(
      label: label,
      format: MoneyFormat(currency, locale, allowsNegative: allowsNegative, invalidLabel: invalidLabel),
      empty: null,
      value: value,
      initialValue: initialValue,
      onChanged: onChanged,
      focusNode: focusNode,
      onFocusChange: onFocusChange,
      autofocus: autofocus,
      placeholder: placeholder ?? affix.sample,
      optional: optional,
      optionalLabel: optionalLabel,
      help: help,
      error: error,
      warning: warning,
      disabledReason: disabledReason,
      enabled: enabled,
      readOnly: readOnly,
      isRequired: isRequired,
      name: name,
      form: form,
      validator: validator,
      warningValidator: warningValidator,
      onSave: onSave,
      onSubmitted: onSubmitted,
      prefix: affix.isAtStart ? affix.symbol : null,
      suffix: affix.isAtStart ? null : affix.symbol,
      isLeftToRight: true,
      textInputAction: textInputAction ?? TextInputAction.done,
      autocorrect: false,
      autofillHints: MonoTextFieldType.amount._autofill,
    );
  }
}
