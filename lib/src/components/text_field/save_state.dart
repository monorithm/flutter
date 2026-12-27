// A field that saves its own value: the value that the app has, and if the user changed it. The rule for each doubt: a save
// that is not necessary is better than a change that nobody saves.

/// A save that is in progress.
class PendingSave<T> {
  PendingSave._(this.value, this._given);

  /// The value of the save.
  final T value;

  /// The value that the app gave before the save.
  final (T,)? _given;
}

/// Tells which change of the user is not saved.
class SaveState<T> {
  /// [first] is the value that the app has at the start.
  SaveState(T first) : _confirmed = first;

  /// The last value that the app has for sure.
  T _confirmed;

  /// The saves in progress, the oldest first.
  List<PendingSave<T>> _saves = [];

  /// The user changed the value, and there is no save with this change.
  bool _isChanged = false;

  /// The value that the app gave during a change or during a save. It can be the value of the user with a correction, or a
  /// new value of the app. The field cannot know it, thus it saves.
  (T,)? _given;

  T get _latest => _saves.isEmpty ? _confirmed : _saves.last.value;

  /// The user changed the value.
  void change() => _isChanged = true;

  /// The app gave a value that is not the value of the user. [isEditing] is true while the user is in the field.
  void give(T value, {required bool isEditing}) {
    if (_saves.isEmpty && !(isEditing && _isChanged)) {
      _confirmed = value;
      _given = null;
      _isChanged = false;
      return;
    }
    _given = (value,);
  }

  /// The form went back to its first value.
  void reset(T value) {
    _isChanged = false;
    give(value, isEditing: false);
  }

  /// Starts a save. The result is null when there is no change to save.
  PendingSave<T>? start(T value) {
    if (!_isChanged) return null;
    _isChanged = false;
    final isKnown = _given == null || _given!.$1 == _latest;
    if (isKnown && value == _latest) return null;
    final save = PendingSave._(value, _given);
    _saves.add(save);
    _given = null;
    return save;
  }

  /// Ends [save]. After a failure, the change goes to the app again at the next end of the edit.
  void end(PendingSave<T> save, {required bool isSaved}) {
    final at = _saves.indexOf(save);
    // A later save is complete. The app has the value of that save.
    if (at < 0) return;
    final isLatest = at == _saves.length - 1;
    if (isSaved) {
      _confirmed = save.value;
      _saves = _saves.sublist(at + 1);
      return;
    }
    _saves.removeAt(at);
    if (!isLatest) return;
    _isChanged = true;
    _given ??= save._given;
  }
}
