import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/page_shown.dart';
import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/field_value.dart';
import '../../base/focus_ring.dart';
import '../../base/kept_focus.dart';
import '../../base/message_line.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../base/written_text.dart';
import '../../feedback/moments.dart';
import '../../feedback/feedback.g.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/direction.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../form/form_controller.dart';
import 'upload_grid.dart';
import 'upload_model.dart';
import 'upload_queue.dart';
import 'upload_tile.dart';

export 'upload_model.dart' hide UploadTypes;

/// Photos, videos, and files for a form or a post.
///
/// The component examines the files, sends three of them at the same time, shows the progress, and changes their sequence. The
/// app opens the file picker ([onPick]) and sends each file ([onUpload]), thus the package needs no other package.
///
/// ```dart
/// MonoFileUpload(
///   label: 'Photos',
///   onPick: (request) async {
///     // Here with the package image_picker.
///     final images = await ImagePicker().pickMultiImage(limit: request.room);
///     return [
///       for (final image in images)
///         MonoUploadFile(name: image.name, size: await image.length(), preview: FileImage(File(image.path)), data: image),
///     ];
///   },
///   onUpload: (file, controls) async {
///     final id = await server.send(file.data! as XFile, onProgress: controls.progress, cancel: controls.canceled);
///     return MonoUploadResult(value: id);
///   },
///   onChanged: (items) => setState(() => _isComplete = MonoUploadItem.areComplete(items)),
/// )
/// ```
///
/// - The user moves a file with a drag, with two presses (the file, then its position), or with the arrow keys.
/// - [onChanged] gets the files after each change of a file, of a state, or of the sequence, but not after a change of the
///   percentage. The refused files are the last ones.
/// - A form gets the list of the values of the files that are ready, in their sequence.
class MonoFileUpload extends StatefulWidget {
  /// Makes the field.
  const MonoFileUpload({
    super.key,
    required this.label,
    required this.onPick,
    required this.onUpload,
    this.onPaste,
    this.dropAreaBuilder,
    this.readVideoLength,
    this.types = const ['image/*', 'video/*'],
    this.limits = const MonoUploadLimits(),
    this.help,
    this.error,
    this.disabledReason,
    this.optional = false,
    this.optionalLabel,
    this.isRequired = false,
    this.value,
    this.initialValue,
    this.onChanged,
    this.enabled = true,
    this.validator,
    this.name,
    this.form,
    this.focusNode,
    this.autofocus = false,
    this.onFocusChange,
  });

  /// The name of the field, above the files.
  final String label;

  /// Opens the file picker of the app. With an exception, for example because the user refused the access to the photos, no
  /// file comes. Show the cause with [error].
  final MonoPickFiles onPick;

  /// Sends one file.
  final MonoUploadFunction onUpload;

  /// Reads the images of the clipboard after a press on the keys for a paste. The app needs a package for it, because the
  /// SDK reads only text. On a page with more than one field, a paste goes to the field with the focus, or to the first one
  /// that can use an image. With an exception, no file comes.
  final Future<List<MonoUploadFile>> Function()? onPaste;

  /// Puts the field in a widget that takes a drop, for example with the package desktop_drop. The title then tells that the
  /// user can drag files to the field. Give the size of each file, because the limits need it.
  ///
  /// ```dart
  /// dropAreaBuilder: (context, target, child) => DropTarget(
  ///   onDragEntered: (_) => target.enter(),
  ///   onDragExited: (_) => target.leave(),
  ///   onDragDone: (drop) async => target.drop([
  ///     for (final file in drop.files)
  ///       MonoUploadFile(name: file.name, size: await file.length(), preview: FileImage(File(file.path)), data: file),
  ///   ]),
  ///   child: child,
  /// )
  /// ```
  final Widget Function(BuildContext context, MonoDropTarget target, Widget child)? dropAreaBuilder;

  /// Reads the length of a video that has no `length`. With no answer in 4 seconds, the upload starts.
  final Future<Duration?> Function(MonoUploadFile file)? readVideoLength;

  /// The types that the field can use, in the form of a file picker: `image/*`, `video/mp4`, `.pdf`. An empty list is each
  /// type.
  final List<String> types;

  /// The limits of the files.
  final MonoUploadLimits limits;

  /// One line of help text below the files.
  final String? help;

  /// The error of the app. It replaces the help text.
  final String? error;

  /// The cause of the disabled state. It replaces the help text.
  final String? disabledReason;

  /// True adds the word for optional to the label.
  final bool optional;

  /// The word for optional.
  final String? optionalLabel;

  /// True: a screen reader tells that a file is necessary. It adds no check. Use it together with a [validator], for example
  /// `MonoValidators.notEmpty`.
  final bool isRequired;

  /// The files from the app. Null: the field keeps its own files. A change from files to null empties the field.
  final List<MonoUploadItem>? value;

  /// The files at the start and after a reset of the form.
  final List<MonoUploadItem>? initialValue;

  /// Called after each change of the files.
  final ValueChanged<List<MonoUploadItem>>? onChanged;

  /// False: the files cannot change. An upload that is in progress continues.
  final bool enabled;

  /// Examines the files when the form sends its data. The list also has the files that failed and the refused ones, thus a list
  /// with items does not tell that a file is ready. `MonoValidators.notEmpty` counts only the files that are ready:
  ///
  /// ```dart
  /// validator: MonoValidators.notEmpty('Add a photo'),
  /// ```
  final String? Function(List<MonoUploadItem> items)? validator;

  /// The name in the data of the form.
  final String? name;

  /// The form of a field that is not below its form.
  final MonoFormController? form;

  /// The focus of the action that adds files.
  final FocusNode? focusNode;

  /// True gives the focus to the action that adds files at the start, or to the first file of a full field.
  final bool autofocus;

  /// Tells when the focus comes into the field or goes out of it.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<MonoFileUpload> createState() => _MonoFileUploadState();
}

/// The time in which the results of the uploads become one text for a screen reader.
const Duration _resultTime = Duration(seconds: 1); // ignore-rule: a time for a screen reader, not a motion

/// The file that the user moves.
@immutable
class _Held {
  const _Held(this.id, {required this.at, required this.ids, this.byPointer = false});

  final Object id;

  /// Its position now.
  final int at;

  /// The sequence at the start.
  final List<Object> ids;

  /// True for a drag.
  final bool byPointer;

  _Held to(int at) => _Held(id, at: at, ids: ids, byPointer: byPointer);
}

/// A drag: the place of the pointer and the place of the tile at the start, in the grid.
class _Drag {
  _Drag(this.pointer, this.tile, this.last);

  final Offset pointer;
  final Offset tile;

  /// The last place of the pointer on the screen.
  Offset last;
}

class _MonoFileUploadState extends State<MonoFileUpload>
    with
        TickerProviderStateMixin,
        FieldValue<List<MonoUploadItem>, MonoFileUpload>,
        AutomaticKeepAliveClientMixin<MonoFileUpload>
    implements UploadHost, MonoDropTarget {
  late final UploadQueue _queue = UploadQueue(this);
  final FocusNode _ownNode = FocusNode(debugLabel: 'add files');
  final FocusNode _group = FocusNode(debugLabel: 'file upload', canRequestFocus: false, skipTraversal: true);
  final Map<Object, TileNodes> _nodes = {};

  /// Has the focus while a disabled field has no control: a full one has no action that adds files.
  final FocusNode _home = FocusNode(debugLabel: 'file upload home', skipTraversal: true);
  final Map<Object, TileMotion> _motions = {};
  final GlobalKey _grid = GlobalKey();

  _Held? _held;
  _Drag? _drag;

  /// The tile that goes to its place after a drag.
  Object? _landing;
  ScrollPosition? _scroll;
  EdgeDraggingAutoScroller? _scroller;

  /// The place where a pointer went down out of the files.
  Offset? _downOutside;

  /// The files that a disabled field gave to the app, until the app builds them.
  (List<MonoUploadItem>,)? _sent;

  /// The files with a result that the component did not tell yet.
  final Set<Object> _results = {};
  Timer? _resultTimer;
  int _serial = 0;
  int _notAdded = 0;

  /// The number of times that files came. The tiles then have no motion.
  int _revision = 0;
  bool _isOver = false;
  bool _picks = false;
  bool _hadFocus = false;

  /// The files that can take the focus after a change: the one that has it, the next ones, and then the ones before it.
  List<Object> _focusOrder = const [];

  /// The files of the last build.
  List<Object> _shown = const [];

  /// A list that scrolls removes the fields out of view. This one stays, because it has the files and their uploads.
  @override
  bool get wantKeepAlive => value.isNotEmpty;

  @override
  List<MonoUploadItem> get value => _sent?.$1 ?? super.value;

  FocusNode get _addNode => widget.focusNode ?? _ownNode;

  @override
  FieldConfig<List<MonoUploadItem>> configOf(MonoFileUpload widget) => FieldConfig(
    source: 'file-upload',
    label: widget.label,
    empty: const [],
    value: widget.value,
    initialValue: widget.initialValue,
    onChanged: widget.onChanged,
    name: widget.name,
    form: engineOf(widget.form),
    enabled: widget.enabled,
    error: widget.error,
    validator: widget.validator,
    isUnchecked: widget.isRequired && widget.validator == null,
  );

  @override
  FocusNode? get fieldFocusNode {
    if (!_isFull) return _addNode;
    final first = value.firstOrNull;
    return first == null ? null : _stopOf(first.id);
  }

  @override
  Object? get formValue => [
    for (final item in _sequence)
      if (item.state == MonoUploadState.ready && item.value != null) item.value,
  ];

  List<MonoUploadItem> get _sequence => [
    for (final item in value)
      if (!item.isRefused) item,
  ];

  List<MonoUploadItem> get _refused => [
    for (final item in value)
      if (item.isRefused) item,
  ];

  bool get _isFull => switch (widget.limits.count) {
    final count? => _sequence.length >= count,
    null => false,
  };

  // The files for the queue.

  @override
  List<MonoUploadItem> get items => value;

  @override
  set items(List<MonoUploadItem> items) => _write(items, notAdded: _notAdded);

  @override
  MonoUploadFunction get upload => widget.onUpload;

  @override
  MonoUploadLimits get limits => widget.limits;

  @override
  Future<Duration?> Function(MonoUploadFile file)? get readVideoLength => widget.readVideoLength;

  @override
  void tell(MonoUploadItem item) {
    if (!mounted) return;
    _results.add(item.id);
    _resultTimer ??= Timer(_resultTime, _tellResults);
    if (item.state == MonoUploadState.ready) {
      // The task is complete when no file is in progress and no upload failed.
      if (MonoUploadItem.areComplete(value)) emitMoment(context, MonoMoment.success, source: 'file-upload');
      return;
    }
    emitMoment(context, MonoMoment.error, source: 'file-upload');
  }

  /// Many files can end at almost the same time, and a screen reader does not tell each of many messages. Thus the results are
  /// one text, and the files that failed are the first ones.
  void _tellResults() {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final sequence = _sequence;
    final names = [for (final item in sequence) item.file.name];
    final failed = <String>[];
    final ready = <String>[];
    for (final item in value.where((item) => _results.contains(item.id))) {
      final name = item.file.name;
      // The same name two times: the position tells which file it is.
      final isSame = names.where((other) => other == name).length > 1;
      final position = formats.number(sequence.indexOf(item) + 1);
      final count = formats.number(sequence.length);
      if (item.isRefused) {
        failed.add(_messageOf(item));
      } else if (item.state == MonoUploadState.failed) {
        failed.add(isSame ? words.fileUploadNotUploadedAt(name, position, count) : words.fileUploadNotUploaded(name));
      } else if (item.state == MonoUploadState.ready) {
        ready.add(isSame ? words.fileUploadReadyAt(name, position, count) : words.fileUploadReady(name));
      }
    }
    _dropResults();
    // The positions of a file that the user moves are a different source, thus they do not take the place of a result.
    announce(context, [...failed, ...ready].join(' '), source: _results);
  }

  void _dropResults() {
    _results.clear();
    _resultTimer?.cancel();
    _resultTimer = null;
  }

  @override
  void initState() {
    super.initState();
    _fields.add(this);
    if (_fields.length == 1) FocusManager.instance.addEarlyKeyEventHandler(_onPasteKey);
    _followLater();
    if (!widget.autofocus) return;
    // The first build makes the tiles of the files.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (fieldFocusNode case final node?) FocusScope.of(context).autofocus(node);
    });
  }

  @override
  void didUpdateWidget(MonoFileUpload oldWidget) {
    _sent = null;
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value || oldWidget.enabled != widget.enabled) {
      _noteFocus();
      _filesChanged();
    }
    if (!widget.enabled) _dropHeld();
  }

  @override
  void reset() {
    _dropHeld();
    _dropResults();
    _noteFocus();
    _sent = null;
    // An upload that the user started is not a part of the first files. The first files that are not complete start again.
    _queue.clear();
    super.reset();
    setState(() => _notAdded = 0);
    _filesChanged();
  }

  @override
  void dispose() {
    _fields.remove(this);
    if (_fields.isEmpty) FocusManager.instance.removeEarlyKeyEventHandler(_onPasteKey);
    _endDrag();
    _dropResults();
    _queue.stop();
    for (final nodes in _nodes.values) {
      nodes.dispose();
    }
    for (final motion in _motions.values) {
      motion.dispose();
    }
    _group.dispose();
    _home.dispose();
    _ownNode.dispose();
    super.dispose();
  }

  /// Changes the files. The refused ones are at the end, thus the positions 1, 2, 3 have no gap.
  void _write(List<MonoUploadItem> items, {int notAdded = 0}) {
    if (!mounted) return;
    final next = [
      for (final item in items)
        if (!item.isRefused) item,
      for (final item in items)
        if (item.isRefused) item,
    ];
    _noteFocus();
    if (_notAdded != notAdded) setState(() => _notAdded = notAdded);
    if (isEnabled) {
      _sent = null;
      change(next);
    } else {
      // An upload continues in a disabled field, for example while the form sends its data. A second upload can end before the
      // app builds the files of the first one.
      takeValue(next);
      _sent = (next,);
      WidgetsBinding.instance.scheduleFrameCallback((_) => _sent = null);
      widget.onChanged?.call(next);
    }
    _filesChanged();
  }

  /// The files are different: a drag with an old sequence stops, and the parts of the files that went away go too.
  void _filesChanged() {
    final held = _held;
    final ids = [for (final item in _sequence) item.id];
    if (held != null && !listEquals(held.ids, ids)) {
      if (held.byPointer || !ids.contains(held.id)) {
        _dropHeld();
      } else {
        // The file stays between the same files.
        final before = ([...held.ids]..remove(held.id)).take(held.at).toSet();
        _held = _Held(held.id, at: ids.where(before.contains).length, ids: ids);
      }
    }
    updateKeepAlive();
    _followLater();
  }

  void _followLater() => WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (!mounted) return;
      _queue.follow();
      final ids = {for (final item in value) item.id};
      _nodes.removeWhere((id, nodes) {
        if (ids.contains(id)) return false;
        nodes.dispose();
        return true;
      });
      _motions.removeWhere((id, motion) {
        if (ids.contains(id)) return false;
        motion.dispose();
        return true;
      });
      _keepFocus();
    })
    ..ensureVisualUpdate();

  // The focus.

  /// The part of a tile that takes the focus.
  FocusNode? _stopOf(Object id) {
    final nodes = _nodes[id];
    if (nodes == null) return null;
    return _sequence.length > 1 && _sequence.any((item) => item.id == id) ? nodes.handle : nodes.remove;
  }

  void _noteFocus() {
    if (!_group.hasFocus) return;
    _hadFocus = true;
    // The file from the time before the app disabled the field.
    if (_home.hasPrimaryFocus) return;
    final at = _shown.indexWhere(
      (id) => (_nodes[id]?.handle.hasFocus ?? false) || (_nodes[id]?.remove.hasFocus ?? false),
    );
    _focusOrder = at < 0 ? const [] : [..._shown.sublist(at), ..._shown.sublist(0, at).reversed];
  }

  /// The control with the focus can go away: the tiles take the place of the area, the app removes a file, or a file is refused
  /// after a check. The focus then goes to the same file, to the nearest one, or to the action that adds files. In a disabled
  /// field, only this action can have the focus. When the field is also full, the field itself has it until the app enables it.
  void _keepFocus() {
    if (!_hadFocus) return;
    _hadFocus = false;
    final now = FocusManager.instance.primaryFocus;
    final isHome = _home.hasPrimaryFocus;
    if (isHome && !widget.enabled && _isFull) return;
    if (!isHome && (_group.hasFocus || (now != null && now is! FocusScopeNode))) return;
    final tile = widget.enabled ? _focusOrder.map(_stopOf).nonNulls.firstOrNull : null;
    final node = switch (_isFull) {
      false => _addNode,
      true => widget.enabled ? _stopOf(value.last.id) : _home,
    };
    (tile ?? node)?.requestFocus();
  }

  // The files that come.

  Future<void> _pick() async {
    if (_picks) return;
    _picks = true;
    final count = widget.limits.count;
    await _ask(
      () => widget.onPick(
        MonoPickRequest(types: widget.types, room: count == null ? null : math.max(0, count - _sequence.length)),
      ),
    );
    _picks = false;
  }

  /// Gets files from the app.
  Future<void> _ask(Future<List<MonoUploadFile>> Function() source) async {
    try {
      final files = await source();
      if (mounted) _add(files);
    } on Object catch (error, stack) {
      reportUploadError(error, stack);
    }
  }

  void _add(List<MonoUploadFile> files) {
    if (files.isEmpty || !widget.enabled) return;
    final types = UploadTypes(widget.types);
    final count = widget.limits.count;
    var room = count == null ? null : count - _sequence.length;
    var notAdded = 0;
    final ids = {for (final item in value) item.id};
    final added = <MonoUploadItem>[];
    for (final file in files) {
      final problem = types.problemOf(file, widget.limits);
      if (problem == null && room != null && room-- <= 0) {
        notAdded++;
        continue;
      }
      // A file that the app saved in an earlier visit can have an id of the same form.
      while (!ids.add('local-${++_serial}')) {}
      added.add(
        MonoUploadItem(
          id: 'local-$_serial',
          file: file,
          state: problem == null ? MonoUploadState.uploading : MonoUploadState.refused,
          problem: problem,
        ),
      );
    }
    _revision++;
    _write([...value, ...added], notAdded: notAdded);
    // A file with no data starts too: its picker gave it now.
    for (final item in added) {
      if (!item.isRefused && item.file.data == null) unawaited(_queue.start(item));
    }
    final spoken = [
      for (final item in added)
        if (item.isRefused) _messageOf(item),
      if (notAdded > 0) _countMessage(notAdded),
    ];
    if (spoken.isEmpty) return;
    announce(context, spoken.join(' '));
    emitMoment(context, MonoMoment.error, source: 'file-upload');
  }

  @override
  void enter() {
    if (mounted && widget.enabled && !_isOver) setState(() => _isOver = true);
  }

  @override
  void leave() {
    if (mounted && _isOver) setState(() => _isOver = false);
  }

  @override
  void drop(List<MonoUploadFile> files) {
    leave();
    if (mounted) _add(files);
  }

  /// The fields of the app. A paste is for one of them.
  static final List<_MonoFileUploadState> _fields = [];

  static KeyEventResult _onPasteKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyV) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final isApple = defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.iOS;
    if (!(isApple ? keys.isMetaPressed : keys.isControlPressed)) return KeyEventResult.ignored;
    if (WrittenText.focused != null) return KeyEventResult.ignored;
    final fields = [
      for (final field in _fields)
        if (field._takesPaste) field,
    ]..sort(_compare);
    final field =
        fields.where((field) => field._group.hasFocus).firstOrNull ??
        fields.where((field) => !field._isFull && field._takesImages).firstOrNull ??
        fields.firstOrNull;
    if (field == null) return KeyEventResult.ignored;
    unawaited(field._ask(field.widget.onPaste!));
    return KeyEventResult.ignored;
  }

  /// The place on the screen: from the top, then from the start.
  static int _compare(_MonoFileUploadState a, _MonoFileUploadState b) {
    Offset placeOf(_MonoFileUploadState field) =>
        (field.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
    final first = placeOf(a);
    final second = placeOf(b);
    return first.dy == second.dy ? first.dx.compareTo(second.dx) : first.dy.compareTo(second.dy);
  }

  bool get _takesImages => UploadTypes(widget.types).kinds.contains(MonoUploadKind.image);

  /// A field behind an open dialog does not take a paste.
  bool get _takesPaste => widget.enabled && widget.onPaste != null && isPageShown(context);

  // The files that go.

  void _remove(Object id) {
    final ids = [..._order, for (final item in _refused) item.id];
    final index = ids.indexOf(id);
    if (index < 0) return;
    final next = index + 1 < ids.length ? ids[index + 1] : (index > 0 ? ids[index - 1] : null);
    if (_held?.id == id) _dropHeld();
    _write([
      for (final item in value)
        if (item.id != id) item,
    ]);
    ((next == null ? null : _stopOf(next)) ?? _addNode).requestFocus();
  }

  void _retry(Object id) {
    // The button goes away at the press, thus the focus goes to its file.
    _stopOf(id)?.requestFocus();
    _queue.retry(id);
  }

  // The sequence.

  /// The ids in the sequence that shows.
  List<Object> get _order {
    final ids = [for (final item in _sequence) item.id];
    final held = _held;
    if (held == null || !ids.remove(held.id)) return ids;
    return ids..insert(math.min(held.at, ids.length), held.id);
  }

  void _say(String Function(String name, String position, String count) text, Object id, int at) {
    final item = _sequence.where((item) => item.id == id).firstOrNull;
    if (item == null) return;
    final formats = MonoFormats.of(context);
    announce(context, text(item.file.name, formats.number(at + 1), formats.number(_sequence.length)));
  }

  void _emit(MonoMoment moment) => emitMoment(context, moment, source: 'file-upload');

  /// Puts the file [id] at the position [at]. [isQuiet]: a drag starts, thus the end of the move before it is no result.
  void _put(Object id, int at, {bool isQuiet = false}) {
    // The arrow keys and a drag gave a moment for each position. A press or a screen reader goes to the position in one step.
    final isStep = _order.indexOf(id) != at;
    _held = null;
    final items = _sequence;
    final item = items.firstWhere((item) => item.id == id);
    final rest = [
      for (final other in items)
        if (other.id != id) other,
    ]..insert(at, item);
    setState(() {});
    if (!listEquals(rest, items)) _write([...rest, ..._refused], notAdded: _notAdded);
    if (isQuiet) return;
    if (isStep) _emit(MonoMoment.select);
    _emit(MonoMoment.snap);
    _say(MonoLocalizations.of(context).fileUploadPut, id, at);
  }

  /// The user leaves the files: the file stays in the position that shows.
  void _finish() {
    final held = _held;
    if (held == null || held.byPointer) return;
    _put(held.id, _order.indexOf(held.id));
  }

  /// The move stops, and the sequence does not change.
  void _dropHeld() {
    final held = _held;
    if (held == null) return;
    _held = null;
    if (held.byPointer) {
      _endDrag();
      _motions[held.id]?.release(context.mono.spring.quick);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _cancel() {
    final held = _held;
    if (held == null) return;
    setState(() => _held = null);
    final words = MonoLocalizations.of(context);
    _say((name, _, _) => words.fileUploadCanceled(name), held.id, 0);
  }

  void _select(Object id) {
    final held = _held;
    // A press of a different finger does not end a drag.
    if (held != null && held.byPointer) return;
    final order = _order;
    final at = order.indexOf(id);
    if (held == null) {
      setState(() => _held = _Held(id, at: at, ids: order));
      // The arrow keys then move the file.
      _nodes[id]?.handle.requestFocus();
      _emit(MonoMoment.dragStart);
      _say(MonoLocalizations.of(context).fileUploadPicked, id, at);
    } else if (held.id == id) {
      _finish();
    } else {
      // The second selection is the position.
      _put(held.id, at);
      _nodes[held.id]?.handle.requestFocus();
    }
  }

  KeyEventResult _onTileKey(Object id, KeyEvent event) {
    final held = _held;
    if (held == null || held.byPointer || event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      // Escape puts the file back, and does not close a dialog around the field.
      _cancel();
      return KeyEventResult.handled;
    }
    if (held.id != id) return KeyEventResult.ignored;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final row = _columns;
    final step = switch (key) {
      LogicalKeyboardKey.arrowRight => isRtl ? -1 : 1,
      LogicalKeyboardKey.arrowLeft => isRtl ? 1 : -1,
      LogicalKeyboardKey.arrowDown => row,
      LogicalKeyboardKey.arrowUp => -row,
      _ => 0,
    };
    if (step == 0) return KeyEventResult.ignored;
    final now = _order.indexOf(id);
    final to = (now + step).clamp(0, _sequence.length - 1);
    if (to == now) return KeyEventResult.handled;
    setState(() => _held = held.to(to));
    _emit(MonoMoment.select);
    _say(MonoLocalizations.of(context).fileUploadMoved, id, to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodes[id]?.handle.context?.findRenderObject()?.showOnScreen();
    });
    return KeyEventResult.handled;
  }

  /// A screen reader moves the file by one position.
  void _step(Object id, int step) {
    if (_held?.byPointer ?? false) return;
    _finish();
    final to = _order.indexOf(id) + step;
    if (to < 0 || to >= _sequence.length) return;
    _put(id, to);
  }

  RenderUploadGrid? get _box => _grid.currentContext?.findRenderObject() as RenderUploadGrid?;

  int get _columns {
    final slots = _box?.slots ?? const [];
    return math.max(1, slots.take(_sequence.length).where((slot) => slot.dy == slots.first.dy).length);
  }

  /// One drag at a time: a second finger does not take a file.
  bool _startDrag(Object id, Offset position) {
    final box = _box;
    if (box == null || !widget.enabled || (_held?.byPointer ?? false)) return false;
    // A press selected a file before the drag. It stays in the position that shows.
    if (_held case final held?) _put(held.id, _order.indexOf(held.id), isQuiet: true);
    final at = _order.indexOf(id);
    if (at < 0) return false;
    final motion = _motionOf(id);
    _landing = null;
    _drag = _Drag(box.globalToLocal(position), box.slots[at] + motion.shift, position);
    motion.follow(motion.shift);
    setState(() => _held = _Held(id, at: at, ids: _order, byPointer: true));
    if (Scrollable.maybeOf(context) case final scrollable?) {
      _scroll = scrollable.position..addListener(_trace);
      _scroller = EdgeDraggingAutoScroller(scrollable, velocityScalar: 20, onScrollViewScrolled: _scrollAtEdge);
    }
    FocusManager.instance.addEarlyKeyEventHandler(_onDragKey);
    _emit(MonoMoment.dragStart);
    return true;
  }

  void _moveDrag(Offset position) {
    _drag?.last = position;
    _trace();
    _scrollAtEdge();
  }

  /// The page scrolls while the pointer is at its edge, because the position of the file can be out of view.
  void _scrollAtEdge() {
    final drag = _drag;
    if (drag == null) return;
    final size = context.mono.size.targetMin;
    _scroller?.startAutoScrollIfNecessary(Rect.fromCenter(center: drag.last, width: size, height: size));
  }

  /// The tile goes to the pointer, and the other tiles make space. The page can also scroll during the drag.
  void _trace() {
    final drag = _drag;
    final held = _held;
    final box = _box;
    if (drag == null || held == null || box == null || !box.hasSize) return;
    final slots = box.slots.take(_sequence.length).toList();
    final place = drag.tile + box.globalToLocal(drag.last) - drag.pointer;
    // The place of the last layout. The next layout corrects the distance if the position changed after it.
    final slot = _nodes[held.id]?.handle.context == null ? null : _slotOf(held.id, slots);
    if (slot == null) return;
    _motionOf(held.id).follow(place - slot);
    var nearest = held.at;
    var least = double.infinity;
    for (final (i, slot) in slots.indexed) {
      final distance = (slot - place).distance;
      if (distance < least) (nearest, least) = (i, distance);
    }
    if (nearest == held.at) return;
    setState(() => _held = held.to(nearest));
    _emit(MonoMoment.select);
  }

  /// The sequence of the last build. A change of the position comes to the grid with the next one.
  List<Object> _built = const [];

  Offset? _slotOf(Object id, List<Offset> slots) {
    final at = _built.indexOf(id);
    return at < 0 || at >= slots.length ? null : slots[at];
  }

  void _endDrag() {
    _drag = null;
    _scroll?.removeListener(_trace);
    _scroll = null;
    _scroller?.stopAutoScroll();
    _scroller = null;
    FocusManager.instance.removeEarlyKeyEventHandler(_onDragKey);
  }

  void _releaseDrag({required bool canceled}) {
    final held = _held;
    if (_drag == null || held == null) return;
    _endDrag();
    _landing = held.id;
    _motionOf(held.id)
      ..onEnd = () {
        if (mounted && _landing == held.id) setState(() => _landing = null);
      }
      ..release(context.mono.spring.sheet);
    canceled ? _cancel() : _put(held.id, held.at);
  }

  KeyEventResult _onDragKey(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _releaseDrag(canceled: true);
    return KeyEventResult.handled;
  }

  TileMotion _motionOf(Object id) => _motions[id] ??= TileMotion(this);

  // The texts.

  String _messageOf(MonoUploadItem item, {bool isShown = false}) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final file = item.file;
    final name = isShown ? isolate(file.name) : file.name;
    final problem = item.problem;
    if (problem?.bytes case final bytes?) {
      final size = formats.fileSize(file.size ?? bytes, roundUp: true);
      final limit = formats.fileSize(bytes);
      return switch (file.kind) {
        MonoUploadKind.image => words.fileUploadImageSizeMessage(name, size, limit),
        MonoUploadKind.video => words.fileUploadVideoSizeMessage(name, size, limit),
        MonoUploadKind.file => words.fileUploadFileSizeMessage(name, size, limit),
      };
    }
    if (problem?.length case final limit?) {
      final length = file.length ?? limit;
      return words.fileUploadVideoTimeMessage(name, formats.number(length.inSeconds), formats.number(limit.inSeconds));
    }
    final types = [
      for (final type in UploadTypes(widget.types).list)
        switch (type) {
          'image/*' => words.fileUploadAnImage,
          'video/*' => words.fileUploadAVideo,
          'audio/*' => words.fileUploadAnAudioFile,
          _ => type.replaceFirst(RegExp(r'^\.|^.*/'), '').toUpperCase(),
        },
    ];
    return words.fileUploadTypeMessage(name, formats.list(types, or: true));
  }

  String _countMessage(int notAdded) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final count = widget.limits.count ?? 0;
    final limit = words.fileUploadCountLimit(formats.number(count), count);
    return '$limit ${words.fileUploadNotAdded(formats.number(notAdded), notAdded)}';
  }

  /// The limits for the kinds that the field takes, for example "Images up to 15 MB."
  String _limitsText(Set<MonoUploadKind> kinds) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final MonoUploadLimits(:imageBytes, :videoBytes, :videoLength, :fileBytes) = widget.limits;
    final seconds = videoLength?.inSeconds;
    final videos = kinds.contains(MonoUploadKind.video);
    return [
      if (imageBytes != null && kinds.contains(MonoUploadKind.image))
        words.fileUploadImageLimit(formats.fileSize(imageBytes)),
      if (videos && seconds != null && videoBytes != null)
        words.fileUploadVideoTimeAndSizeLimit(formats.number(seconds), seconds, formats.fileSize(videoBytes))
      else if (videos && seconds != null)
        words.fileUploadVideoTimeLimit(formats.number(seconds), seconds)
      else if (videos && videoBytes != null)
        words.fileUploadVideoLimit(formats.fileSize(videoBytes)),
      if (fileBytes != null && kinds.contains(MonoUploadKind.file))
        words.fileUploadFileLimit(formats.fileSize(fileBytes)),
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _shown = [..._order, for (final item in _refused) item.id];
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final MonoFileUpload(:label, :help, :disabledReason, :enabled, :optional, :dropAreaBuilder) = widget;
    final error = shownError;
    final optionalLabel = widget.optionalLabel ?? words.commonOptional;
    final spoken = spokenField(
      context,
      label: optional ? '$label $optionalLabel' : label,
      isRequired: widget.isRequired,
      enabled: enabled,
      error: error,
      help: help,
      disabledReason: disabledReason,
    );
    for (final MapEntry(:key, value: motion) in _motions.entries) {
      motion.animates = !reducedMotionOf(context);
      if (key != _landing) motion.spring = mono.spring.quick;
    }
    final pending = value.where((item) => item.isPending).length;
    final small = textStyleOf(context, MonoTextSize.small, color: mono.color.fg2);
    final Widget field = Semantics(
      container: true,
      explicitChildNodes: true,
      label: spoken.label,
      hint: spoken.hint,
      child: Focus(
        focusNode: _group,
        includeSemantics: false,
        onFocusChange: widget.onFocusChange,
        child: FocusHome(
          focusNode: _home,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: geometry.nameGap,
            children: [
              ExcludeSemantics(
                child: Wrap(
                  spacing: mono.space.x1,
                  children: [
                    DirectedText(label, style: small.copyWith(fontWeight: mono.fontWeight.strong)),
                    if (optional) DirectedText(optionalLabel, style: small.copyWith(color: mono.color.fgMuted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: geometry.sectionGap,
                children: [
                  if (value.isEmpty)
                    _area(context, invalid: error != null)
                  else
                    _files(context, invalid: error != null),
                  if (_refused.isNotEmpty || _notAdded > 0) _problems(context),
                  if (pending > 0)
                    Row(
                      spacing: geometry.areaGap,
                      children: [
                        Spinner(size: geometry.problemIcon, color: mono.color.fg2, delayed: false),
                        Expanded(
                          child: DirectedText(
                            words.fileUploadPending(MonoFormats.of(context).number(pending), pending),
                            style: small,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (error != null || help != null || (!enabled && disabledReason != null))
                MessageLine(error: error, disabledReason: disabledReason, help: help, enabled: enabled),
            ],
          ),
        ),
      ),
    );
    return dropAreaBuilder == null ? field : dropAreaBuilder(context, this, field);
  }

  /// The fill and the line of the place for new files.
  BoxDecoration _placeLook(BuildContext context, {required bool invalid, required Color fill}) {
    final mono = context.mono;
    final color = mono.color;
    return BoxDecoration(
      color: _isOver ? color.accentSoft : fill,
      borderRadius: BorderRadius.circular(mono.radius.lg),
      border: Border.all(
        color: _isOver
            ? color.accent
            : invalid
            ? color.danger
            : color.lineStrong,
        width: FileUploadGeometry(mono).tileRing,
      ),
    );
  }

  /// The place for files while there is no file.
  Widget _area(BuildContext context, {required bool invalid}) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final kinds = UploadTypes(widget.types).kinds;
    final photos = kinds.contains(MonoUploadKind.image);
    final files = kinds.contains(MonoUploadKind.file);
    final both = photos && kinds.contains(MonoUploadKind.video);
    // A phone has no drop and no keys for a paste.
    final isPointer = mono.density == MonoDensity.pointer;
    final title = isPointer && widget.dropAreaBuilder != null
        ? files
              ? words.fileUploadDropFiles
              : both
              ? words.fileUploadDropPhotosAndVideos
              : photos
              ? words.fileUploadDropPhotos
              : words.fileUploadDropVideos
        : files
        ? words.fileUploadAddFiles
        : both
        ? words.fileUploadAddPhotosAndVideos
        : photos
        ? words.fileUploadAddPhotos
        : words.fileUploadAddVideos;
    final limits = _limitsText(kinds);
    // The muted text has a low contrast on the accent fill.
    final muted = _isOver ? color.fg2 : color.fgMuted;
    DirectedText text(String data, MonoTextSize size, Color color, {FontWeight? weight}) => DirectedText(
      data,
      align: TextAlign.center,
      style: textStyleOf(context, size, color: color, weight: weight),
    );
    return SmoothBox(
      decoration: _placeLook(context, invalid: invalid, fill: color.surface),
      child: Padding(
        padding: EdgeInsets.all(geometry.areaPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: geometry.areaGap,
          children: [
            IconSize(
              size: geometry.areaIcon,
              child: MonoIcon(MonoIcons.upload, color: color.fg2),
            ),
            text(title, MonoTextSize.body, color.fgStrong, weight: mono.fontWeight.strong),
            if (limits.isNotEmpty) text(limits, MonoTextSize.small, muted),
            MonoButton(
              size: MonoButtonSize.sm,
              focusNode: _addNode,
              onPressed: widget.enabled ? _pick : null,
              child: Text(words.fileUploadSelect),
            ),
            if (photos && isPointer && widget.onPaste != null) text(words.fileUploadPaste, MonoTextSize.caption, muted),
          ],
        ),
      ),
    );
  }

  Widget _files(BuildContext context, {required bool invalid}) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final sequence = {for (final item in _sequence) item.id: item};
    final order = _built = _order;
    // During a move, the first photo or video in the new sequence. A form for one file has no cover.
    final cover = widget.limits.count == 1
        ? null
        : order.where((id) => sequence[id]!.file.kind != MonoUploadKind.file).firstOrNull;
    final held = _held;
    final top = held?.id ?? _landing;
    return TapRegion(
      // The space next to the tiles is a part of the files, and a scroll of the page is not a tap.
      behavior: HitTestBehavior.opaque,
      onTapOutside: (event) => _downOutside = event.position,
      onTapUpOutside: (event) {
        final down = _downOutside;
        if (down != null && (event.position - down).distance < kTouchSlop) _finish();
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onFocusChange: (hasFocus) {
          if (!hasFocus) _finish();
        },
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.list,
          child: UploadGrid(
            key: _grid,
            tile: geometry.tileSize,
            gap: geometry.tileGap,
            scale: scale,
            overhang: tileOverhang(context),
            revision: _revision,
            children: [
              for (final (i, id) in order.indexed)
                UploadCell(
                  key: ValueKey(id),
                  motion: _motionOf(id),
                  isOnTop: id == top,
                  child: UploadTile(
                    item: sequence[id]!,
                    amount: _queue.amountOf(sequence[id]!),
                    position: i + 1,
                    count: order.length,
                    isCover: id == cover,
                    isPicked: held?.id == id,
                    isLifted: (held != null && held.byPointer && held.id == id) || _landing == id,
                    isDragged: held != null && held.byPointer && held.id == id,
                    enabled: widget.enabled,
                    nodes: _nodes[id] ??= TileNodes(),
                    moves: TileMoves(
                      onSelect: () => _select(id),
                      onKey: (_, event) => _onTileKey(id, event),
                      onStep: (step) => _step(id, step),
                      onDragStart: (position) => _startDrag(id, position),
                      onDragMove: _moveDrag,
                      onDragEnd: _releaseDrag,
                    ),
                    onRetry: () => _retry(id),
                    onRemove: () => _remove(id),
                  ),
                ),
              for (final item in _refused)
                UploadCell(
                  key: ValueKey(item.id),
                  motion: _motionOf(item.id),
                  child: RefusedTile(
                    item: item,
                    nodes: _nodes[item.id] ??= TileNodes(),
                    onRemove: widget.enabled ? () => _remove(item.id) : null,
                  ),
                ),
              if (!_isFull)
                UploadCell(
                  key: const ValueKey('add'),
                  child: _addTile(context, invalid: invalid),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addTile(BuildContext context, {required bool invalid}) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final kinds = UploadTypes(widget.types).kinds;
    final only = kinds.length == 1 ? kinds.first : null;
    final label = switch (only) {
      MonoUploadKind.image => words.fileUploadAddPhoto,
      MonoUploadKind.video => words.fileUploadAddVideo,
      _ => words.fileUploadAddFile,
    };
    final out = tileOverhang(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.listItem,
      child: Padding(
        padding: EdgeInsetsDirectional.only(top: out, end: out),
        child: Pressable(
          source: 'file-upload',
          target: false,
          label: label,
          focusNode: _addNode,
          onPressed: widget.enabled ? _pick : null,
          builder: (context, state) => FocusRing(
            show: state.ring,
            radius: mono.radius.lg,
            child: Opacity(
              opacity: state.enabled ? 1 : mono.opacity.disabled,
              child: SmoothBox(
                decoration: _placeLook(
                  context,
                  invalid: invalid,
                  fill: state.hovered || state.pressed ? color.hover : color.hover.withValues(alpha: 0),
                ),
                child: CenterBetween(
                  top: geometry.tilePadding,
                  bottom: geometry.tilePadding,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: geometry.tilePadding),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: geometry.addGap,
                      children: [
                        IconSize(
                          size: geometry.addIcon,
                          child: MonoIcon(MonoIcons.plus, color: color.fg2),
                        ),
                        DirectedText(
                          label,
                          align: TextAlign.center,
                          style: textStyleOf(context, MonoTextSize.small, color: color.fg2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One line for each refused file, and one for the files that are more than the limit.
  Widget _problems(BuildContext context) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final style = textStyleOf(context, MonoTextSize.small, color: mono.color.dangerText);
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.list,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: geometry.problemGap,
        children: [
          for (final (text, spoken) in [
            for (final item in _refused) (_messageOf(item, isShown: true), _messageOf(item)),
            if (_notAdded > 0) (_countMessage(_notAdded), _countMessage(_notAdded)),
          ])
            Semantics(
              container: true,
              role: SemanticsRole.listItem,
              label: spoken,
              excludeSemantics: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: geometry.addGap,
                children: [
                  SizedBox(
                    height: line,
                    child: Center(
                      child: IconSize(
                        size: geometry.problemIcon,
                        child: MonoIcon(MonoIcons.error, color: mono.color.dangerText),
                      ),
                    ),
                  ),
                  Expanded(child: DirectedText(text, style: style)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
