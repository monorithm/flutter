import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../base/tone.dart';

/// The place of a value in an item of the list layout.
enum MonoDataTablePlace {
  /// The first line of the item: the identifier.
  title,

  /// The end of the first line.
  status,

  /// The second line, with a dot between two values.
  detail,

  /// The end of the second line, for example the total.
  value,

  /// The value does not show in the list.
  none,
}

/// The place of a column in the tablet layout, in a window of 768 px to 1023 px.
enum MonoDataTableTabletPlace {
  /// Its own column.
  column,

  /// The line below the identifier, in small text.
  below,

  /// The column does not show there.
  none,
}

/// An amount: an integer of the minor unit, with the ISO 4217 code of its currency.
///
/// ```dart
/// const MonoDataTableAmount(24000, 'EUR') // 240.00 euros
/// ```
@immutable
class MonoDataTableAmount {
  /// Makes an amount.
  const MonoDataTableAmount(this.minor, this.currency);

  /// The amount in the minor unit, for example in cents.
  final int minor;

  /// The code of the currency. The locale of the user changes only the format, not the currency.
  final String currency;

  @override
  bool operator ==(Object other) => other is MonoDataTableAmount && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);
}

/// One status of the records: its badge, and its chip in the filter.
@immutable
class MonoDataTableStatus {
  /// Makes a status with a soft badge.
  const MonoDataTableStatus({
    required this.value,
    required this.label,
    this.tone = MonoTone.neutral,
    this.filterLabel,
    this.hasFilter = true,
  }) : isOutline = false;

  /// Makes a status with a badge that has only a border, for example for a draft.
  const MonoDataTableStatus.outline({required this.value, required this.label, this.filterLabel, this.hasFilter = true})
    : tone = MonoTone.neutral,
      isOutline = true;

  /// The key, for example "paid".
  final String value;

  /// The text of the badge.
  final String label;

  /// The signal of the badge.
  final MonoTone tone;

  /// True for a badge with only a border.
  final bool isOutline;

  /// The text of the chip, when it is shorter than the text of the badge.
  final String? filterLabel;

  /// False: the filter has no chip for this status.
  final bool hasFilter;
}

/// The type of the values of a column. It sets the look, the side, and the sort.
@internal
enum TableValueType {
  /// Text.
  text,

  /// A number.
  number,

  /// An amount of money.
  amount,

  /// A date.
  date,

  /// A state with a badge.
  status,

  /// Content of the app.
  custom,
}

/// One column of a `MonoDataTable`.
///
/// The first column identifies the row: it always shows, it stays at the start side when the table scrolls, and it is the link
/// to the record.
///
/// ```dart
/// columns: [
///   MonoDataTableColumn.text(id: 'number', header: 'Order', value: (order) => order.number),
///   MonoDataTableColumn.date(id: 'day', header: 'Date', value: (order) => order.day, sortable: true),
///   MonoDataTableColumn.amount(id: 'total', header: 'Total', value: (order) => order.total, sortable: true),
/// ]
/// ```
@immutable
class MonoDataTableColumn<T> {
  /// A text, for example a name.
  ///
  /// [code] gives it the font of a code, for example for the number of an order. With [cell], the column shows other content,
  /// for example an avatar and the name; the search and the sort use [value].
  const MonoDataTableColumn.text({
    required this.id,
    required this.header,
    required String? Function(T row) this.value,
    this.cell,
    this.code = false,
    this.searchable = true,
    this.sortable = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.text,
       statuses = const [],
       minDecimals = null,
       maxDecimals = null,
       plusSign = false,
       formatDate = null,
       atEnd = false;

  /// A number, for example a count of items. It is at the end side, with digits of one width.
  const MonoDataTableColumn.number({
    required this.id,
    required this.header,
    required num? Function(T row) this.value,
    this.minDecimals,
    this.maxDecimals,
    this.plusSign = false,
    this.sortable = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.number,
       cell = null,
       code = false,
       searchable = false,
       statuses = const [],
       formatDate = null,
       atEnd = true;

  /// An amount of money, with the decimals of its currency. It is at the end side.
  const MonoDataTableColumn.amount({
    required this.id,
    required this.header,
    required MonoDataTableAmount? Function(T row) this.value,
    this.plusSign = false,
    this.sortable = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.amount,
       cell = null,
       code = false,
       searchable = false,
       statuses = const [],
       minDecimals = null,
       maxDecimals = null,
       formatDate = null,
       atEnd = true;

  /// A date. A date of the current year has no year: "28 Oct". Another date shows its year.
  ///
  /// The day of the value shows as it is. For a time in UTC, give the local time: `(row) => row.createdAt.toLocal()`.
  /// [formatDate] replaces the format of each date of the column.
  const MonoDataTableColumn.date({
    required this.id,
    required this.header,
    required DateTime? Function(T row) this.value,
    this.formatDate,
    this.sortable = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.date,
       cell = null,
       code = false,
       searchable = false,
       statuses = const [],
       minDecimals = null,
       maxDecimals = null,
       plusSign = false,
       atEnd = false;

  /// The state of a record, as a badge. The first status column gives the chips of the filter. A sort uses the sequence of
  /// [statuses].
  const MonoDataTableColumn.status({
    required this.id,
    required this.header,
    required String? Function(T row) this.value,
    required this.statuses,
    this.sortable = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.status,
       cell = null,
       code = false,
       searchable = false,
       minDecimals = null,
       maxDecimals = null,
       plusSign = false,
       formatDate = null,
       atEnd = false;

  /// Content of the app, for example a button in each row. The user cannot sort by it, and the search does not read it.
  ///
  /// The content must have an intrinsic width, thus a `LayoutBuilder` is not possible in it without a [width]. In the list
  /// layout, the full item is one control: put a control into the actions of the row, and give the column no place there.
  const MonoDataTableColumn.custom({
    required this.id,
    required this.header,
    required Widget Function(BuildContext context, T row) this.cell,
    this.atEnd = false,
    this.optional = false,
    this.hideHeader = false,
    this.width,
    this.place,
    this.tabletPlace,
  }) : type = TableValueType.custom,
       value = null,
       code = false,
       searchable = false,
       sortable = false,
       statuses = const [],
       minDecimals = null,
       maxDecimals = null,
       plusSign = false,
       formatDate = null;

  /// The key of the column, for the sort and for the hidden columns.
  final String id;

  /// The text of the header.
  final String header;

  /// The type of the values.
  @internal
  final TableValueType type;

  /// The value of a row, or null for a row with no value.
  final Object? Function(T row)? value;

  /// The content of the app for a cell.
  final Widget Function(BuildContext context, T row)? cell;

  /// True for a text that is a code.
  final bool code;

  /// False: the search does not read this column.
  final bool searchable;

  /// The user can sort by this column. Only for a column that users compare, for example a date.
  final bool sortable;

  /// The user can hide this column. Never for a column that identifies a row or its state.
  final bool optional;

  /// Only a screen reader reads the header, for example of a column with one button in each row.
  final bool hideHeader;

  /// The width of the column. With no value, the content sets it.
  final double? width;

  /// The place in the list layout. The default: the first column is the title, a status is the status, the first amount is the
  /// value, and the others are details.
  final MonoDataTablePlace? place;

  /// The place in the tablet layout. The default is a column of its own. The first column always has it.
  final MonoDataTableTabletPlace? tabletPlace;

  /// The statuses of a status column.
  final List<MonoDataTableStatus> statuses;

  /// The smallest number of decimals of a number.
  final int? minDecimals;

  /// The largest number of decimals of a number.
  final int? maxDecimals;

  /// True shows a plus sign before a number or an amount that is more than zero.
  final bool plusSign;

  /// The format of each date.
  final String Function(DateTime date)? formatDate;

  /// True puts the content and the header at the end side.
  final bool atEnd;
}
