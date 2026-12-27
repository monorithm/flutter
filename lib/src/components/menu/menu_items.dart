import 'package:flutter/widgets.dart';

/// One action of a `MonoMenu`.
@immutable
class MonoMenuItem {
  /// Makes an action. A null [onSelected] disables it.
  const MonoMenuItem({required this.label, required this.onSelected, this.icon, this.shortcut, this.disabledReason});

  /// The action, as a verb: "Edit", "Duplicate", "Share link". The typed characters find an item by its label.
  final String label;

  /// The action. The moment select comes first, then the menu closes. If the user cannot undo the action, open a dialog to
  /// confirm it.
  final VoidCallback? onSelected;

  /// An icon at the start side of the label. A screen reader does not read it.
  final Widget? icon;

  /// The key of the action, for example "E". Only a window of 1024 px or more shows it, and a sheet does not show it.
  ///
  /// The menu does not listen to this key: the app does.
  final String? shortcut;

  /// The cause of the disabled state, for a screen reader: "Publish the product first".
  final String? disabledReason;
}

/// Items of a `MonoMenu` that go together. A separator divides two groups. A group with no item does not show.
sealed class MonoMenuSection {
  const MonoMenuSection({this.label});

  /// The name of the group, above its items. Example: the name of the product.
  final String? label;

  /// The items for the list of the menu.
  @protected
  List<MenuEntry> get entries;
}

/// Actions that go together.
class MonoMenuGroup extends MonoMenuSection {
  /// Makes a group.
  const MonoMenuGroup({super.label, required this.items});

  /// The actions.
  final List<MonoMenuItem> items;

  @override
  @protected
  List<MenuEntry> get entries => [for (final item in items) MenuEntry.of(item)];
}

/// One value of a [MonoMenuChoiceGroup].
@immutable
class MonoMenuChoice<T extends Object> {
  /// Makes a value.
  const MonoMenuChoice({required this.value, required this.label, this.icon, this.enabled = true, this.disabledReason});

  /// The value, for example the id of a category.
  final T value;

  /// The name of the value.
  final String label;

  /// An icon at the start side of the label. A screen reader does not read it.
  final Widget? icon;

  /// False: the user cannot select the value.
  final bool enabled;

  /// The cause of the disabled state, for a screen reader.
  final String? disabledReason;
}

/// Items that select one value, for example the values of a filter chip. The item of the value that applies has a check.
///
/// For one value in a form, use a select.
class MonoMenuChoiceGroup<T extends Object> extends MonoMenuSection {
  /// Makes a group.
  const MonoMenuChoiceGroup({super.label, required this.items, required this.value, required this.onChanged});

  /// The values.
  final List<MonoMenuChoice<T>> items;

  /// The value that applies. Null: no value applies, and no item has the check.
  ///
  /// Thus null cannot be the value of an item. For an item such as All, use a value of your own, for example a member of an
  /// enumeration.
  final T? value;

  /// Gets the value that the user selected, if it is a different one. The moment select comes first, then the menu closes.
  final ValueChanged<T> onChanged;

  @override
  @protected
  List<MenuEntry> get entries {
    final values = {for (final item in items) item.value};
    assert(values.length == items.length, 'Two items of a MonoMenuChoiceGroup have the same value');
    assert(value == null || values.contains(value), 'The value $value is not in the items of the MonoMenuChoiceGroup');
    return [
      for (final item in items)
        MenuEntry(
          value: item.value,
          label: item.label,
          icon: item.icon,
          reason: item.enabled ? null : item.disabledReason,
          checked: item.value == value,
          onSelected: item.enabled
              ? () {
                  if (item.value != value) onChanged(item.value);
                }
              : null,
        ),
    ];
  }
}

/// Items that the user turns on and off, for example the columns of a table. Each item has a checkbox, and the menu stays open
/// after a press.
///
/// For a field of a form, use checkboxes.
class MonoMenuOptionGroup<T extends Object> extends MonoMenuSection {
  /// Makes a group.
  const MonoMenuOptionGroup({super.label, required this.items, required this.values, required this.onChanged});

  /// The options.
  final List<MonoMenuChoice<T>> items;

  /// The values that are on.
  final Set<T> values;

  /// Gets the option that the user turned on or off. The app gives the new [values].
  final void Function(T value, bool isOn) onChanged;

  @override
  @protected
  List<MenuEntry> get entries {
    final all = {for (final item in items) item.value};
    assert(all.length == items.length, 'Two items of a MonoMenuOptionGroup have the same value');
    assert(all.containsAll(values), 'A value of the MonoMenuOptionGroup is not in its items');
    return [
      for (final item in items)
        MenuEntry(
          value: item.value,
          label: item.label,
          icon: item.icon,
          reason: item.enabled ? null : item.disabledReason,
          checked: values.contains(item.value),
          isOption: true,
          onSelected: item.enabled ? () => onChanged(item.value, !values.contains(item.value)) : null,
        ),
    ];
  }
}

/// One item in the list of a menu.
@immutable
final class MenuEntry {
  /// Makes an item.
  const MenuEntry({
    this.value,
    required this.label,
    this.icon,
    this.shortcut,
    this.reason,
    this.checked,
    this.isOption = false,
    required this.onSelected,
  });

  /// The item of an action.
  MenuEntry.of(MonoMenuItem item)
    : this(
        label: item.label,
        icon: item.icon,
        shortcut: item.shortcut,
        reason: item.onSelected == null ? item.disabledReason : null,
        onSelected: item.onSelected,
      );

  /// The value of a choice. Null for an action.
  final Object? value;

  /// The name.
  final String label;

  /// The icon.
  final Widget? icon;

  /// The key.
  final String? shortcut;

  /// The cause of the disabled state.
  final String? reason;

  /// The state of a choice. Null for an action.
  final bool? checked;

  /// True for a choice that goes on and off by itself. The menu stays open after a press.
  final bool isOption;

  /// The action, or null for a disabled item.
  final VoidCallback? onSelected;
}

/// The items of [section].
// ignore: invalid_use_of_protected_member
List<MenuEntry> entriesOf(MonoMenuSection section) => section.entries;
