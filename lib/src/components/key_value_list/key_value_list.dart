import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/plain_copy.dart';
import '../../base/text_style.dart';
import '../../base/whole_number.dart';
import '../../l10n/direction.dart';
import '../../l10n/localizations.dart';
import '../../l10n/true_minus.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../badge/badge.dart';
import '../text/text.dart';
import 'key_value_row.dart';

/// One row of a [MonoKeyValueList]: a name and its value.
@immutable
final class MonoKeyValueItem {
  /// Makes a row with a text. With no [value], the row shows the empty text.
  const MonoKeyValueItem(this.label, this.value, {this.key, this.numeric = false, this.strong = false})
    : child = null,
      hasControl = false;

  /// Makes a row with a different value, for example a [MonoBadge] or a `MonoTextLink`.
  ///
  /// A screen reader gets a text or a badge together with its key. A different [child] stays a part of its own in the row, thus
  /// only a link is the target, and not the row. Give `hasControl: false` for a child with no link and no button, for example
  /// for a `MonoIdentityLine` that is only a text.
  const MonoKeyValueItem.widget(this.label, Widget this.child, {this.key, this.hasControl})
    : value = null,
      numeric = false,
      strong = false;

  /// The name of the value, for example "Delivery".
  final String label;

  /// The value, or null.
  final String? value;

  /// The value of [MonoKeyValueItem.widget].
  final Widget? child;

  /// True when the [child] has a control, for example a link. A screen reader then reads it apart from its key. Null is true for
  /// each child that is not directly a text or a [MonoBadge].
  final bool? hasControl;

  /// True for an amount or a number: each digit has the same width, and the value stays on one line.
  final bool numeric;

  /// True for the most important value, for example the total.
  final bool strong;

  /// The key of the widget, for a list whose rows change.
  final Key? key;
}

/// The names and the values of one record, for example of an order.
///
/// ```dart
/// MonoKeyValueList(
///   items: [
///     const MonoKeyValueItem('Customer', 'Alex Kim'),
///     const MonoKeyValueItem.widget('Status', MonoBadge('Shipped', tone: MonoTone.highlight)),
///     MonoKeyValueItem('Total', formats.money(120, 'EUR'), numeric: true, strong: true),
///   ],
/// )
/// ```
///
/// Keep the same keys in the same sequence for each record of the same type, and put the total last. From a text size of 160 %,
/// each value is below its key.
class MonoKeyValueList extends StatelessWidget {
  /// Shows [items].
  const MonoKeyValueList({super.key, required this.items, this.emptyLabel});

  /// The rows, from the top to the bottom.
  final List<MonoKeyValueItem> items;

  /// The text of a row with no value. The default is "Not set".
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final geometry = KeyValueListGeometry(context.mono);
    final isStacked = isLargeText(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: isStacked ? geometry.stackedRowGap : geometry.rowGap,
      children: [for (final item in items) _Row(item, isStacked: isStacked, emptyLabel: emptyLabel, key: item.key)],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.item, {super.key, required this.isStacked, required this.emptyLabel});

  final MonoKeyValueItem item;
  final bool isStacked;
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = KeyValueListGeometry(mono);
    final child = item.child;
    final Widget label = DirectedText(
      item.label,
      style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg2),
    );
    final value = child == null
        ? _text(context)
        : DefaultTextStyle.merge(
            style: textStyleOf(context, MonoTextSize.small, color: mono.color.fg),
            textAlign: isStacked ? TextAlign.start : TextAlign.end,
            child: child,
          );
    // A row with a control is not one node, because then the full row is the target. The key is the name of the row.
    final hasControl =
        item.hasControl ??
        switch (child) {
          null || MonoBadge() || Text() => false,
          MonoText(:final data) => data == null,
          _ => true,
        };
    final key = hasControl ? ExcludeSemantics(child: label) : label;
    final row = isStacked
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: geometry.stackedGap,
            children: [key, value],
          )
        : KeyValueRow(label: key, value: value, gap: geometry.columnGap, isNumber: item.numeric);
    return hasControl
        ? Semantics(container: true, explicitChildNodes: true, label: item.label, child: row)
        : MergeSemantics(child: row);
  }

  Widget _text(BuildContext context) {
    final mono = context.mono;
    final data = item.value;
    final align = isStacked ? TextAlign.start : TextAlign.end;
    if (data == null || data.trim().isEmpty) {
      return DirectedText(
        emptyLabel ?? MonoLocalizations.of(context).keyValueListEmpty,
        align: align,
        style: textStyleOf(context, MonoTextSize.small, color: mono.color.fgMuted),
      );
    }
    final style = textStyleOf(
      context,
      MonoTextSize.small,
      color: item.strong ? mono.color.fgStrong : mono.color.fg,
      weight: item.strong ? mono.fontWeight.strong : null,
      tabular: item.numeric,
    );
    // A text can also have a number, for example a phone number.
    if (!item.numeric) {
      return PlainCopy(
        child: DirectedText(data, align: align, style: style),
      );
    }
    final amount = withTrueMinus(data);
    return PlainCopy(
      child: WholeNumber(
        child: DirectedText(isolate(keptTogether(amount)), align: align, style: style, semanticLabel: amount),
      ),
    );
  }
}
