/// The words that more than one component uses. A state has its word only here, for example open,
/// required, or not valid. An action has a member for each component, with the word from here as
/// its default: an app that translates [commonClose] translates each close button.
mixin CommonWords {
  /// The mark after the label of a field that is not necessary.
  /// English: `(optional)`.
  String get commonOptional => '(optional)';

  /// A field that is necessary. A phone does not tell this state by itself.
  /// English: `Required`.
  String get commonRequired => 'Required';

  /// A field with an error. The text of the error comes after it. A phone does not tell this state
  /// by itself.
  /// English: `Not valid`.
  String get commonInvalid => 'Not valid';

  /// A control that shows its content, for example a section, a menu, or a list. iOS does not tell
  /// this state by itself.
  /// English: `Open`.
  String get commonOpen => 'Open';

  /// A control that hides its content.
  /// English: `Closed`.
  String get commonClosed => 'Closed';

  /// What a press on a control does: it opens a menu. A screen reader reads it after the name and the state, if the control has
  /// no description of its own.
  /// English: `Opens a menu`.
  String get commonOpensMenu => 'Opens a menu';

  /// What a press on a control does: it opens a dialog, for example a popover or the list of the notifications.
  /// English: `Opens a dialog`.
  String get commonOpensDialog => 'Opens a dialog';

  /// An action or a setting that is on.
  /// English: `On`.
  String get commonOn => 'On';

  /// An action or a setting that is off.
  /// English: `Off`.
  String get commonOff => 'Off';

  /// An option that applies.
  /// English: `Selected`.
  String get commonSelected => 'Selected';

  /// An option that does not apply.
  /// English: `Not selected`.
  String get commonNotSelected => 'Not selected';

  /// The page or the step that the user is at.
  /// English: `Current`.
  String get commonCurrent => 'Current';

  /// A control that the user cannot use at this time.
  /// English: `Not available`.
  String get commonDisabled => 'Not available';

  /// A control that does its task at this time.
  /// English: `Busy`.
  String get commonBusy => 'Busy';

  /// The activity of a part that gets its content.
  /// English: `Loading`.
  String get commonLoading => 'Loading';

  /// The position of an item in its set. The default gives "1 of 3".
  String commonPosition(String position, String count) => '$position of $count';

  /// Two texts that a screen reader reads one after the other, with a pause. The default gives
  /// "Orders, Current".
  String commonJoin(String first, String second) => '$first, $second';

  /// The number of new items. The default gives "12 new".
  String commonNew(String count, int amount) => '$count new';

  /// New items that have no number, for example a dot at an icon.
  String get commonNewItems => 'New items';

  /// A cell or a point with no value.
  /// English: `No value`.
  String get commonNoValue => 'No value';

  /// The number of the characters and their limit. The default gives "90 of 100 characters".
  String commonCharacters(String count, String limit) => '$count of $limit characters';

  /// The number of the characters above the limit. The default gives "1 character over the limit".
  String commonOverLimit(String over, int amount) =>
      amount == 1 ? '$over character over the limit' : '$over characters over the limit';

  /// The action that closes a surface or a message.
  /// English: `Close`.
  String get commonClose => 'Close';

  /// The action that goes to the page before.
  /// English: `Back`.
  String get commonBack => 'Back';

  /// The action that goes to the next field.
  /// English: `Next`.
  String get commonNext => 'Next';

  /// The action that stops a task and keeps nothing.
  /// English: `Cancel`.
  String get commonCancel => 'Cancel';

  /// The action that ends a task and keeps the result.
  /// English: `Done`.
  String get commonDone => 'Done';

  /// The action that removes the text or the value of a field.
  /// English: `Clear`.
  String get commonClear => 'Clear';

  /// The action that does a failed task again.
  /// English: `Try again`.
  String get commonRetry => 'Try again';

  /// The action that shows more actions.
  /// English: `More`.
  String get commonMore => 'More';

  /// The action that shows the full content.
  /// English: `Show more`.
  String get commonShowMore => 'Show more';

  /// The action that hides a part of the content again.
  /// English: `Show less`.
  String get commonShowLess => 'Show less';

  /// The action that gets more items at the end of a list.
  /// English: `Load more`.
  String get commonLoadMore => 'Load more';

  /// The action that removes an item.
  /// English: `Remove`.
  String get commonRemove => 'Remove';

  /// The name of the action that removes one item, with the name of the item.
  /// English: `Remove $name`.
  String commonRemoveName(String name) => 'Remove $name';

  /// The action that finds something in a list.
  /// English: `Search`.
  String get commonSearch => 'Search';

  /// The filter that shows each item.
  /// English: `All`.
  String get commonAll => 'All';

  /// The action that opens the settings of the device, after the user refused a permission for
  /// ever.
  /// English: `Open the settings`.
  String get commonOpenSettings => 'Open the settings';
}
