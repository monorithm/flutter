import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/src/base/media_button.dart';
import 'package:monorithm_ui/src/base/message_line.dart';
import 'package:monorithm_ui/src/base/pressable.dart';
import 'package:monorithm_ui/src/base/spinner.dart';
import 'package:monorithm_ui/src/base/text_entry.dart';
import 'package:monorithm_ui/src/base/value_track.dart';
import 'package:monorithm_ui/src/components/file_upload/upload_grid.dart';
import 'package:monorithm_ui/src/components/file_upload/upload_tile.dart';

import '../../common/common_tests.dart';
import '../../common/sample_image.dart';

// n/a file-upload/forced-colors: Flutter has no forced colors. The colors for more contrast come from the tokens.

/// The app: it gives the files and sends them when the test tells.
class _App {
  List<MonoUploadFile> next = const [];
  final List<MonoPickRequest> requests = [];
  final Map<String, (MonoUploadControls, Completer<MonoUploadResult?>)> uploads = {};
  final List<String> started = [];
  List<MonoUploadItem> items = const [];
  int changes = 0;

  Future<List<MonoUploadFile>> pick(MonoPickRequest request) async {
    requests.add(request);
    return next;
  }

  Future<MonoUploadResult?> upload(MonoUploadFile file, MonoUploadControls controls) {
    started.add(file.name);
    final end = Completer<MonoUploadResult?>();
    uploads[file.name] = (controls, end);
    return end.future;
  }

  void changed(List<MonoUploadItem> items) {
    changes++;
    this.items = items;
  }

  void progress(String name, double fraction) => uploads[name]!.$1.progress(fraction);

  void ready(String name, {Object? value}) => uploads[name]!.$2.complete(MonoUploadResult(value: value ?? name));

  void fail(String name) => uploads[name]!.$2.completeError(const _NoConnection());

  List<Object> get ids => [for (final item in items) item.id];

  MonoFileUpload field({
    Key? key,
    String label = 'Photos',
    List<MonoUploadItem>? files,
    List<MonoUploadItem>? value,
    MonoUploadLimits limits = const MonoUploadLimits(),
    List<String> types = const ['image/*', 'video/*'],
    bool enabled = true,
    String? help,
    String? error,
    Future<Duration?> Function(MonoUploadFile file)? readVideoLength,
    Future<List<MonoUploadFile>> Function()? onPaste,
    Widget Function(BuildContext context, MonoDropTarget target, Widget child)? dropArea,
    String? name,
  }) => MonoFileUpload(
    key: key,
    label: label,
    onPick: pick,
    onUpload: upload,
    onChanged: changed,
    initialValue: files,
    value: value,
    limits: limits,
    types: types,
    enabled: enabled,
    help: help,
    error: error,
    readVideoLength: readVideoLength,
    onPaste: onPaste,
    dropArea: dropArea,
    name: name,
  );
}

class _NoConnection implements Exception {
  const _NoConnection();
}

MonoUploadFile _file(String name, {int? size, Duration? length}) =>
    MonoUploadFile(name: name, size: size, length: length, data: name);

MonoUploadItem _item(String name, {MonoUploadState state = MonoUploadState.ready, bool picture = false}) =>
    MonoUploadItem(
      id: name,
      file: MonoUploadFile(
        name: name,
        data: name,
        preview: picture ? SampleImage(name.length, width: 40, height: 40) : null,
      ),
      state: state,
      value: name,
    );

List<MonoUploadItem> _items(int count) => [for (var i = 0; i < count; i++) _item('${'abcdefgh'[i]}.jpg')];

const _refused = MonoUploadItem(
  id: 'large',
  file: MonoUploadFile(name: 'large.jpg', size: 18000000),
  state: MonoUploadState.refused,
  problem: MonoUploadProblem.tooLarge(15000000),
);

void main() {
  late _App app;
  setUp(() => app = _App());

  Finder tile(String name) => find.byWidgetPredicate(
    (widget) =>
        widget is UploadTile && widget.item.file.name == name || widget is RefusedTile && widget.item.file.name == name,
  );
  Finder handle(String name) => find.descendant(
    of: tile(name),
    matching: find.byWidgetPredicate((widget) => widget is Pressable && !widget.target),
  );
  Finder remove(String name) => find.descendant(of: tile(name), matching: find.byType(MediaButton));
  Finder text(Pattern value) => find.textContaining(value, findRichText: true);
  final add = find.byWidgetPredicate((widget) => widget is Pressable && widget.label == 'Add file');
  final select = find.widgetWithText(MonoButton, 'Select files');
  // The files in the sequence that shows, from the places on the screen.
  List<String> shown(WidgetTester tester) => [
    for (final item in tester.widgetList<UploadTile>(find.byType(UploadTile))) item.item.file.name,
  ];
  String? focused() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<UploadTile>()?.item.file.name ??
        context?.findAncestorWidgetOfExactType<RefusedTile>()?.item.file.name ??
        context?.findAncestorWidgetOfExactType<Pressable>()?.label;
  }

  Finder items() =>
      find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.listItem);

  Future<void> pick(WidgetTester tester, List<MonoUploadFile> files) async {
    app.next = files;
    await tester.tap(select.evaluate().isEmpty ? add : select);
    await tester.pump();
    await tester.pump();
  }

  // The spinner has no end, thus a file that is not complete never settles.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('file-upload/role: a group with its name, and a list of the files with their positions', (tester) async {
    await tester.pumpMono(app.field(files: _items(3), help: 'Four photos are better.'));
    final group = tester.semanticsOf(find.byType(MonoFileUpload));
    expect(group.label, 'Photos');
    expect(group.hint, 'Four photos are better.');
    expect(
      find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.role == SemanticsRole.list),
      findsOneWidget,
    );
    // Three files and the action that adds one.
    expect(items(), findsNWidgets(4));
    for (final (i, name) in ['a.jpg', 'b.jpg', 'c.jpg'].indexed) {
      expect(tester.semanticsOf(handle(name)).label, '$name, ${i + 1} of 3');
    }
    expect(text('Photos'), findsOneWidget);
    await tester.pumpMono(app.field(key: UniqueKey()));
    expect(text('Photos'), findsOneWidget);
  });

  group('file-upload/add:', () {
    testWidgets('the picker of the app gives the files', (tester) async {
      final moments = await tester.pumpMono(app.field(limits: const MonoUploadLimits(count: 4), files: _items(1)));
      await pick(tester, [_file('front.jpg'), _file('back.jpg')]);
      expect(app.requests.single.room, 3);
      expect(app.requests.single.multiple, isTrue);
      expect(app.requests.single.types, ['image/*', 'video/*']);
      expect(moments.first, moment(MonoMoment.press, 'file-upload'));
      expect(shown(tester), ['a.jpg', 'front.jpg', 'back.jpg']);
      expect(app.started, ['front.jpg', 'back.jpg']);
      expect(app.items.last.state, MonoUploadState.uploading);
      await pick(tester, const []);
      expect(shown(tester), hasLength(3), reason: 'The user selected no file');
    });

    testWidgets('a drop goes to the field, and the place for files has the accent colors', (tester) async {
      late MonoDropTarget target;
      Widget drop(BuildContext context, MonoDropTarget to, Widget child) {
        target = to;
        return child;
      }

      const pointer = Around(size: Windows.desktop, density: MonoDensity.pointer);
      await tester.pumpMono(app.field(dropArea: drop), around: pointer);
      final color = tester.monoAt(find.byType(MonoFileUpload)).color;
      BoxDecoration look() => tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((box) => box.border != null);
      expect(text('Drag photos and videos here'), findsOneWidget);
      expect((look().border! as Border).top.color, color.lineStrong);
      target.enter();
      await tester.pumpAndSettle();
      expect(look().color, color.accentSoft);
      expect((look().border! as Border).top.color, color.accent);
      target.leave();
      await tester.pumpAndSettle();
      expect(look().color, color.surface);
      target
        ..enter()
        ..drop([_file('front.jpg')]);
      await tester.pump();
      expect(shown(tester), ['front.jpg']);
      await tester.pumpMono(
        app.field(key: UniqueKey(), dropArea: drop, enabled: false),
        around: pointer,
      );
      target
        ..enter()
        ..drop([_file('front.jpg')]);
      await tester.pump();
      expect(shown(tester), isEmpty, reason: 'A disabled field takes no file');
    });

    testWidgets('a paste goes to the field with the focus, or to the first one that can use an image', (tester) async {
      final pasted = <String>[];
      Future<List<MonoUploadFile>> paste(String field) async {
        pasted.add(field);
        return const [];
      }

      Future<void> keys() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
      }

      final controller = TextEditingController();
      final node = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(node.dispose);
      await tester.pumpMono(
        Column(
          children: [
            TextEntry(controller: controller, focusNode: node),
            app.field(label: 'Files', types: ['.pdf'], onPaste: () => paste('files')),
            app.field(onPaste: () => paste('photos')),
            app.field(label: 'More', onPaste: () => paste('more')),
          ],
        ),
        around: const Around(size: Size(600, 1600), density: MonoDensity.pointer),
      );
      expect(text('You can also paste an image.'), findsNWidgets(2));
      await keys();
      expect(pasted, ['photos']);
      Focus.of(tester.element(find.descendant(of: select.last, matching: find.text('Select files')))).requestFocus();
      await tester.pump();
      await keys();
      expect(pasted, ['photos', 'more']);
      node.requestFocus();
      await tester.pump();
      await keys();
      expect(pasted, ['photos', 'more'], reason: 'The text field takes the paste');
      node.unfocus();
      final context = tester.element(find.byType(MonoFileUpload).first);
      unawaited(Navigator.of(context).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox.expand())));
      await tester.pumpAndSettle();
      await keys();
      expect(pasted, ['photos', 'more'], reason: 'The field is behind a different page');
    });
  });

  group('file-upload/refuse:', () {
    testWidgets('a file with a problem has no upload, and its message has the name, the problem, and the limit', (
      tester,
    ) async {
      final moments = await tester.pumpMono(app.field(types: ['image/*', 'video/*', '.pdf']));
      await pick(tester, [
        _file('back.jpg', size: 18000000),
        _file('tour.mp4', length: const Duration(seconds: 75)),
        _file('film.mov', size: 120000000),
        _file('notes.txt'),
        _file('front.jpg', size: 15000000),
      ]);
      expect(app.started, ['front.jpg']);
      expect(app.items.first.file.name, 'front.jpg', reason: 'The refused files are the last ones');
      expect(app.items.where((item) => item.isRefused), hasLength(4));
      String plain(String value) => value.replaceAll(RegExp('[\u2068\u2069]'), '').replaceAll('\u00a0', ' ');
      final messages = [for (final line in tester.spoken()) plain(line)];
      expect(messages, contains('back.jpg is 18 MB. The limit for an image is 15 MB.'));
      expect(messages, contains('tour.mp4 is 75 seconds. The limit for a video is 60 seconds.'));
      expect(messages, contains('film.mov is 120 MB. The limit for a video is 100 MB.'));
      expect(messages, contains('notes.txt has a type that you cannot use. Use an image, a video, or PDF.'));
      for (final problem in ['Too large', 'Too long', 'Wrong type']) {
        expect(text(problem), findsWidgets);
      }
      expect(moments.where((event) => event.moment == MonoMoment.error), hasLength(1));
      expect(messages, contains('front.jpg, 1 of 1'), reason: 'A refused file has no position');
    });

    testWidgets('the app reads the length of a video, and a video with no answer starts after 4 seconds', (
      tester,
    ) async {
      final lengths = {'long.mp4': Completer<Duration?>(), 'slow.mp4': Completer<Duration?>()};
      await tester.pumpMono(app.field(readVideoLength: (file) => lengths[file.name]!.future));
      await pick(tester, [_file('long.mp4'), _file('slow.mp4')]);
      expect(app.started, isEmpty);
      lengths['long.mp4']!.complete(const Duration(seconds: 61));
      await tester.pump();
      await tester.pump();
      expect(app.items.last.problem, const MonoUploadProblem.tooLong(Duration(seconds: 60)));
      await tester.pump(const Duration(milliseconds: 3900));
      expect(app.started, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(app.started, ['slow.mp4']);
    });

    testWidgets('files that are more than the limit get one message and no tile', (tester) async {
      await tester.pumpMono(app.field(limits: const MonoUploadLimits(count: 2)));
      await pick(tester, [
        for (final name in ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg']) _file(name),
      ]);
      expect(shown(tester), ['a.jpg', 'b.jpg']);
      expect(text('The limit is 2 files. 2 files were not added.'), findsOneWidget);
      expect(add, findsNothing);
      await tester.tap(remove('a.jpg'));
      await tester.pump();
      expect(text('The limit is'), findsNothing);
      expect(add, findsOneWidget);
    });
  });

  group('file-upload/progress:', () {
    testWidgets('a bar and a percentage for each file, then Processing, then ready', (tester) async {
      final moments = await tester.pumpMono(app.field());
      await pick(tester, [_file('front.jpg'), _file('back.jpg')]);
      moments.clear();
      final changes = app.changes;
      app
        ..progress('front.jpg', 0.649)
        ..progress('back.jpg', 0.2);
      await tester.pump();
      expect(find.text('64%'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);
      final bar = tester.widget<Semantics>(
        find.descendant(
          of: tile('front.jpg'),
          matching: find.byWidgetPredicate(
            (widget) => widget is Semantics && widget.properties.role == SemanticsRole.progressBar,
          ),
        ),
      );
      expect(bar.properties.label, 'Uploading front.jpg');
      expect(bar.properties.value, '64%');
      app.progress('front.jpg', 0.9999);
      await tester.pump();
      expect(find.text('99%'), findsOneWidget);
      expect(app.changes, changes, reason: 'A percentage is not a change of the files');
      expect(text('Processing 2 files.'), findsOneWidget);
      app.progress('front.jpg', 1);
      await tester.pump();
      expect(app.items.first.state, MonoUploadState.processing);
      expect(find.descendant(of: tile('front.jpg'), matching: find.byType(Spinner)), findsOneWidget);
      expect(find.descendant(of: tile('front.jpg'), matching: text('Processing')), findsOneWidget);
      expect(find.descendant(of: tile('front.jpg'), matching: find.byType(ValueTrack)), findsNothing);
      app.ready('front.jpg', value: 7);
      await wait(tester);
      expect(app.items.first.value, 7);
      expect(text('Processing 1 file.'), findsOneWidget);
      expect(moments, isEmpty, reason: 'A file is not complete');
      app.ready('back.jpg');
      await tester.pumpAndSettle();
      expect(text('Processing'), findsNothing);
      expect(MonoUploadItem.areComplete(app.items), isTrue);
      expect(moments, [moment(MonoMoment.success, 'file-upload')]);
    });

    testWidgets('three files at the same time, and the others wait', (tester) async {
      await tester.pumpMono(app.field());
      await pick(tester, [
        for (final name in ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg', 'e.jpg']) _file(name),
      ]);
      expect(app.started, ['a.jpg', 'b.jpg', 'c.jpg']);
      app.ready('b.jpg');
      await tester.pump();
      expect(app.started.last, 'd.jpg');
    });

    testWidgets('a field that comes back starts each upload that stopped', (tester) async {
      await tester.pumpMono(app.field());
      await pick(tester, [_file('front.jpg'), _file('back.jpg')]);
      app.progress('back.jpg', 1);
      final (controls, _) = app.uploads['front.jpg']!;
      var ended = false;
      unawaited(controls.canceled.then((_) => ended = true));
      final saved = app.items;
      await tester.pumpMono(const SizedBox(), settle: false);
      await tester.pump();
      expect(controls.isCanceled, isTrue);
      expect(ended, isTrue);
      app.started.clear();
      await tester.pumpMono(app.field(files: saved), settle: false);
      await tester.pump();
      expect(app.started, ['front.jpg', 'back.jpg']);
      expect(find.text('0%'), findsNWidgets(2));
    });

    testWidgets('a file with no data is on the server only: it does not start', (tester) async {
      const item = MonoUploadItem(
        id: 1,
        file: MonoUploadFile(name: 'a.jpg'),
        state: MonoUploadState.uploading,
        progress: 0.4,
      );
      await tester.pumpMono(app.field(files: const [item]), settle: false);
      await tester.pump();
      expect(app.started, isEmpty);
      expect(find.text('40%'), findsOneWidget);
    });

    testWidgets('with a larger text, two larger tiles have space next to each other', (tester) async {
      await tester.pumpMono(
        app.field(files: _items(3)),
        around: const Around(size: Windows.phone),
      );
      expect(tester.getSize(handle('a.jpg')), const Size(120, 120));
      await tester.pumpMono(
        app.field(files: _items(3)),
        around: const Around(size: Windows.phone, textSize: 2),
      );
      final first = tester.getRect(handle('a.jpg'));
      expect(first.width, greaterThan(150));
      expect(tester.getRect(handle('b.jpg')).top, first.top);
      expect(tester.getRect(handle('c.jpg')).top, greaterThan(first.top));
    });
  });

  testWidgets('file-upload/failed: the file stays in its position with its name, and Try again keeps the focus on it', (
    tester,
  ) async {
    final moments = await tester.pumpMono(app.field());
    await pick(tester, [_file('front.jpg'), _file('back.jpg')]);
    moments.clear();
    app
      ..progress('front.jpg', 0.5)
      ..fail('front.jpg');
    await tester.pump();
    await tester.pump();
    expect(moments, [moment(MonoMoment.error, 'file-upload')]);
    expect(shown(tester), ['front.jpg', 'back.jpg']);
    expect(find.descendant(of: tile('front.jpg'), matching: text('Not uploaded')), findsOneWidget);
    expect(find.descendant(of: tile('front.jpg'), matching: text('front.jpg')), findsWidgets);
    final again = find.widgetWithText(MonoButton, 'Try again');
    expect(tester.semanticsOf(again).label, 'Try again: front.jpg');
    app.started.clear();
    await tester.tap(again);
    await wait(tester);
    expect(app.started, ['front.jpg']);
    expect(focused(), 'front.jpg');
    expect(find.text('0%'), findsNWidgets(2));
    app
      ..ready('back.jpg')
      ..ready('front.jpg');
    await tester.pumpAndSettle();
    expect(moments.last, moment(MonoMoment.success, 'file-upload'));
    expect([for (final item in app.items) item.state], everyElement(MonoUploadState.ready));
  });

  testWidgets('file-upload/failed: with no data, the file cannot start again', (tester) async {
    const item = MonoUploadItem(
      id: 1,
      file: MonoUploadFile(name: 'a.jpg'),
      state: MonoUploadState.failed,
    );
    await tester.pumpMono(app.field(files: const [item]));
    expect(text('Not uploaded'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  group('file-upload/remove:', () {
    testWidgets('a remove cancels the upload, and the focus goes to the next file', (tester) async {
      await tester.pumpMono(app.field(files: [..._items(2), _refused]));
      await pick(tester, [_file('front.jpg')]);
      final (controls, _) = app.uploads['front.jpg']!;
      expect(tester.semanticsOf(remove('front.jpg')).label, 'Cancel the upload of front.jpg');
      expect(tester.semanticsOf(remove('a.jpg')).label, 'Remove a.jpg');
      await tester.tap(remove('front.jpg'));
      await tester.pumpAndSettle();
      expect(controls.isCanceled, isTrue);
      app.ready('front.jpg');
      await tester.pump();
      expect(shown(tester), ['a.jpg', 'b.jpg'], reason: 'A late answer does nothing');
      expect(focused(), 'large.jpg');
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(focused(), 'b.jpg');
      await tester.tap(remove('a.jpg'));
      await tester.pumpAndSettle();
      expect(focused(), 'b.jpg', reason: 'One file has no sequence: its action gets the focus');
      expect(handle('b.jpg'), findsNothing);
      await tester.tap(remove('b.jpg'));
      await tester.pumpAndSettle();
      expect(select, findsOneWidget);
      expect(tester.widget<MonoButton>(select).focusNode!.hasFocus, isTrue);
    });

    testWidgets('the focus stays in the field when its control goes away', (tester) async {
      await tester.pumpMono(app.field(limits: const MonoUploadLimits(count: 1)));
      app.next = [_file('front.jpg')];
      await tester.tab();
      expect(tester.widget<MonoButton>(select).focusNode!.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await wait(tester);
      expect(app.requests.single.multiple, isFalse);
      expect(focused(), 'front.jpg');
    });
  });

  testWidgets('file-upload/cover: the first photo or video, not a document, and none in a field for one file', (
    tester,
  ) async {
    final files = [_item('order.pdf'), _item('a.jpg'), _item('b.jpg')];
    await tester.pumpMono(app.field(files: files, types: const []));
    expect(text('Cover'), findsOneWidget);
    expect(find.descendant(of: tile('a.jpg'), matching: text('Cover')), findsOneWidget);
    await tester.pumpMono(
      app.field(key: UniqueKey(), files: [_item('a.jpg')], limits: const MonoUploadLimits(count: 1)),
    );
    expect(text('Cover'), findsNothing);
  });

  group('file-upload/drag:', () {
    testWidgets('a mouse moves the file 1 : 1 after 8 px, and the others make space', (tester) async {
      const around = Around(size: Windows.tablet, density: MonoDensity.pointer);
      final moments = await tester.pumpMono(app.field(files: _items(4)), around: around);
      final start = tester.getRect(handle('a.jpg'));
      final second = tester.getRect(handle('b.jpg'));
      final mouse = await tester.startGesture(start.center, kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(7, 0));
      await tester.pump();
      expect(moments, isEmpty);
      await mouse.moveBy(const Offset(3, 0));
      await tester.pump();
      expect(moments, [moment(MonoMoment.dragStart, 'file-upload')]);
      await mouse.moveBy(const Offset(50, 6));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(handle('a.jpg')).center - start.center, const Offset(50, 6));
      expect(moments, hasLength(1));
      await mouse.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(moments.last, moment(MonoMoment.select, 'file-upload'));
      expect(shown(tester), ['b.jpg', 'a.jpg', 'c.jpg', 'd.jpg']);
      expect(tester.getRect(handle('a.jpg')).center - start.center, const Offset(90, 6), reason: 'It follows 1 : 1');
      expect(tester.getRect(handle('b.jpg')).left, second.left, reason: 'The motion starts at the old place');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(handle('b.jpg')).left, inExclusiveRange(start.left, second.left));
      await wait(tester);
      expect(tester.getRect(handle('b.jpg')), start);
      expect(app.changes, 0);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(app.changes, 1);
      expect(app.ids, ['b.jpg', 'a.jpg', 'c.jpg', 'd.jpg']);
      expect(tester.getRect(handle('a.jpg')), second);
      expect(moments.last, moment(MonoMoment.snap, 'file-upload'));
      expect(tester.widget<UploadTile>(tile('a.jpg')).isPicked, isFalse, reason: 'The release is not a selection');
    });

    testWidgets('a finger holds the file first, and a finger that moves before the hold scrolls the page', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final moments = await tester.pumpMono(
        SingleChildScrollView(
          controller: scroll,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 1200),
            child: app.field(files: _items(4)),
          ),
        ),
        around: const Around(size: Windows.phone),
        alignment: null,
      );
      final place = tester.getCenter(handle('a.jpg'));
      var finger = await tester.startGesture(place);
      await tester.pump(const Duration(milliseconds: 100));
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -60));
      await tester.pump();
      expect(scroll.offset, greaterThan(30));
      await finger.up();
      await tester.pumpAndSettle();
      expect(moments, isEmpty);
      scroll.jumpTo(0);
      await tester.pump();

      finger = await tester.startGesture(place);
      await tester.pump(const Duration(milliseconds: 260));
      expect(moments, [moment(MonoMoment.dragStart, 'file-upload')]);
      await finger.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 200));
      expect((tester.getCenter(handle('a.jpg')) - place - const Offset(0, 40)).distance, lessThan(0.01));
      expect(scroll.offset, 0);
      final other = await tester.startGesture(tester.getCenter(handle('b.jpg')), pointer: 9);
      await other.moveBy(const Offset(0, -80));
      await other.up();
      await tester.pump();
      expect(
        (tester.getCenter(handle('a.jpg')) - place - const Offset(0, 40)).distance,
        lessThan(0.01),
        reason: 'A second finger does nothing',
      );
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.getCenter(handle('a.jpg')), place);
      expect(app.changes, 0);
    });

    testWidgets('the page scrolls during a drag, and the file stays at the pointer', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpMono(
        SingleChildScrollView(
          controller: scroll,
          child: Padding(
            padding: const EdgeInsets.only(top: 100, bottom: 1200),
            child: app.field(files: _items(8)),
          ),
        ),
        around: const Around(size: Windows.phone, density: MonoDensity.pointer),
        alignment: null,
      );
      final place = tester.getCenter(handle('a.jpg'));
      final mouse = await tester.startGesture(place, kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 200));
      final held = tester.getCenter(handle('a.jpg'));
      await tester.sendEventToBinding(
        PointerScrollEvent(position: place, scrollDelta: const Offset(0, 132), device: 7),
      );
      await wait(tester);
      expect(scroll.offset, 132);
      expect((tester.getCenter(handle('a.jpg')) - held).distance, lessThan(0.01));
      expect(shown(tester).indexOf('a.jpg'), 3, reason: 'The place below the pointer is one row lower');
      await mouse.up();
      await tester.pumpAndSettle();
      expect(app.ids.indexOf('a.jpg'), 3);
    });

    testWidgets('Escape and a canceled pointer put the file back', (tester) async {
      await tester.pumpMono(
        app.field(files: _items(3)),
        around: const Around(size: Windows.tablet),
      );
      final start = tester.getRect(handle('a.jpg'));
      for (final escape in [true, false]) {
        final mouse = await tester.startGesture(start.center, kind: PointerDeviceKind.mouse);
        await mouse.moveBy(const Offset(10, 0));
        await mouse.moveBy(const Offset(200, 0));
        await wait(tester);
        expect(shown(tester).first, 'b.jpg');
        escape ? await tester.sendKeyEvent(LogicalKeyboardKey.escape) : await mouse.cancel();
        await tester.pumpAndSettle();
        expect(shown(tester), ['a.jpg', 'b.jpg', 'c.jpg']);
        expect(tester.getRect(handle('a.jpg')), start);
        if (escape) {
          await mouse.moveBy(const Offset(200, 0));
          await tester.pump();
          expect(tester.getRect(handle('a.jpg')), start);
          await mouse.up();
          await tester.pumpAndSettle();
        }
      }
      expect(app.changes, 0);
      expect(find.byWidgetPredicate((widget) => widget is UploadTile && widget.isPicked), findsNothing);
    });

    testWidgets('a file that goes away during a drag stops the drag', (tester) async {
      Widget page(List<MonoUploadItem> items) => app.field(value: items);
      await tester.pumpMono(page(_items(3)));
      final mouse = await tester.startGesture(tester.getCenter(handle('a.jpg')), kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(10, 0));
      await mouse.moveBy(const Offset(60, 0));
      await tester.pump();
      await tester.pumpMono(page([_item('a.jpg'), _item('c.jpg')]));
      await tester.pumpAndSettle();
      expect(shown(tester), ['a.jpg', 'c.jpg']);
      await mouse.moveBy(const Offset(60, 0));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(app.changes, 0);
    });
  });

  group('file-upload/tap:', () {
    fingerAndMouse('the user selects a file and then its position', (tester, press) async {
      final moments = await tester.pumpMono(
        app.field(files: _items(4)),
        around: const Around(size: Windows.tablet),
      );
      await press(handle('a.jpg'));
      expect(tester.widget<UploadTile>(tile('a.jpg')).isPicked, isTrue);
      expect(tester.semanticsOf(handle('a.jpg')).flagsCollection.isSelected, Tristate.isTrue);
      await press(handle('c.jpg'));
      await tester.pumpAndSettle();
      expect(app.ids, ['b.jpg', 'c.jpg', 'a.jpg', 'd.jpg']);
      expect(moments, [moment(MonoMoment.dragStart, 'file-upload'), moment(MonoMoment.snap, 'file-upload')]);
      expect(focused(), 'a.jpg');
      expect(find.byWidgetPredicate((widget) => widget is UploadTile && widget.isPicked), findsNothing);
    });

    testWidgets('Space picks up the file, the arrows move it, and Space puts it in its position', (tester) async {
      final moments = await tester.pumpMono(
        app.field(files: _items(5)),
        around: const Around(size: Windows.narrow),
      );
      await tester.tab();
      expect(focused(), 'a.jpg');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      for (final (key, place) in [
        (LogicalKeyboardKey.arrowRight, 1),
        (LogicalKeyboardKey.arrowDown, 3),
        (LogicalKeyboardKey.arrowLeft, 2),
        (LogicalKeyboardKey.arrowUp, 0),
        (LogicalKeyboardKey.arrowUp, 0),
        (LogicalKeyboardKey.arrowDown, 2),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        debugPrint(
          '${tester.renderObject<RenderUploadGrid>(find.byType(UploadGrid)).slots} ${tester.view.physicalSize}',
        );
        expect(shown(tester).indexOf('a.jpg'), place, reason: key.debugName);
        expect(focused(), 'a.jpg');
      }
      expect(app.changes, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(app.ids, ['b.jpg', 'c.jpg', 'a.jpg', 'd.jpg', 'e.jpg']);
      expect(moments.map((event) => event.moment), [
        MonoMoment.dragStart,
        for (var i = 0; i < 5; i++) MonoMoment.select,
        MonoMoment.snap,
      ]);
    });

    testWidgets('Escape puts it back, and the page behind does not get the key', (tester) async {
      var escapes = 0;
      await tester.pumpMono(
        Focus(
          canRequestFocus: false,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) escapes++;
            return KeyEventResult.ignored;
          },
          child: app.field(files: _items(3)),
        ),
      );
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(shown(tester).first, 'b.jpg');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(shown(tester).first, 'a.jpg');
      expect(escapes, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(escapes, 1);
      expect(app.changes, 0);
    });

    testWidgets('a user that leaves the files keeps the position that shows', (tester) async {
      await tester.pumpMono(app.field(files: _items(2)));
      await tester.tab();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(app.ids, ['b.jpg', 'a.jpg']);
    });

    testWidgets('a screen reader moves a file with its actions', (tester) async {
      await tester.pumpMono(app.field(files: _items(3)));
      List<String?> actions(String name) => [
        for (final id in tester.semanticsOf(handle(name)).customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(actions('a.jpg'), ['Move to the next position']);
      expect(actions('b.jpg'), unorderedEquals(['Move to the previous position', 'Move to the next position']));
      expect(actions('c.jpg'), ['Move to the previous position']);
      tester.semantics.customAction(
        find.semantics.byPredicate((node) => node == tester.nodeOf(handle('a.jpg'))),
        const CustomSemanticsAction(label: 'Move to the next position'),
      );
      await tester.pumpAndSettle();
      expect(app.ids, ['b.jpg', 'a.jpg', 'c.jpg']);
    });
  });

  testWidgets('file-upload/form: the error replaces the help text, and the place for files has the danger color', (
    tester,
  ) async {
    await tester.pumpMono(app.field(help: 'Four photos are better.', error: 'Add a photo.'));
    expect(text('Four photos'), findsNothing);
    expect(find.descendant(of: find.byType(MessageLine), matching: find.byType(MonoIcon)), findsOneWidget);
    final color = tester.monoAt(find.byType(MonoFileUpload)).color;
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            ((widget.decoration as BoxDecoration).border as Border?)?.top.color == color.danger,
      ),
      findsOneWidget,
    );
  });

  testWidgets('file-upload/form: a disabled field keeps its files, and an upload in it continues', (tester) async {
    await tester.pumpMono(app.field());
    await pick(tester, [_file('front.jpg'), _file('back.jpg')]);
    await tester.pumpMono(app.field(enabled: false), settle: false);
    await tester.pump();
    expect(find.byType(MediaButton), findsNothing);
    expect(handle('front.jpg'), findsNothing);
    expect(tester.semanticsOf(add).flagsCollection.isEnabled, Tristate.isFalse);
    app
      ..ready('front.jpg')
      ..ready('back.jpg');
    await tester.pumpAndSettle();
    expect(app.items.every((item) => item.state == MonoUploadState.ready), isTrue);
    expect(text('Processing'), findsNothing);
  });

  testWidgets('file-upload/announce: each refused file, each result, and each new position, but not the percentage', (
    tester,
  ) async {
    final heard = <String>[];
    Future<List<String>> listen() async {
      heard.clear();
      for (var i = 0; i < 80; i++) {
        final region = tester.widget<Semantics>(
          find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false)).last,
        );
        final label = region.properties.label ?? '';
        if (label.isNotEmpty && heard.lastOrNull != label) heard.add(label);
        await tester.pump(const Duration(milliseconds: 50));
      }
      return heard;
    }

    await tester.pumpMono(app.field(files: _items(2)));
    await pick(tester, [_file('front.jpg'), _file('back.jpg', size: 18000000)]);
    expect(await listen(), [startsWith('back.jpg is 18')]);
    app.progress('front.jpg', 0.5);
    expect(await listen(), isEmpty);
    app.ready('front.jpg');
    await tester.pump();
    expect(await listen(), ['front.jpg is ready.']);
    await tester.tap(handle('a.jpg'));
    expect(await listen(), ['a.jpg is selected. Position 1 of 3. Select its new position.']);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(await listen(), ['a.jpg, position 2 of 3.']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(await listen(), ['a.jpg is back at its first position.']);
    await tester.tap(handle('a.jpg'));
    await listen();
    await tester.tap(handle('b.jpg'));
    expect(await listen(), ['a.jpg is at position 2 of 3.']);
  });

  testWidgets('file-upload/direction: from right to left, the sequence starts at the right', (tester) async {
    await tester.pumpMono(
      app.field(files: _items(3)),
      around: const Around(direction: TextDirection.rtl),
    );
    final field = tester.getRect(find.byType(MonoFileUpload));
    expect(tester.getRect(handle('a.jpg')).right, field.right);
    expect(tester.getRect(handle('b.jpg')).right, field.right - 132);
    await tester.tab();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(shown(tester), ['b.jpg', 'a.jpg', 'c.jpg']);
  });

  group('file-upload/motion:', () {
    double scaleOf(WidgetTester tester, String name) => tester
        .widget<Transform>(find.descendant(of: tile(name), matching: find.byType(Transform)).first)
        .transform
        .storage[0];
    bool hasShadow(WidgetTester tester, String name) => tester.widget<UploadTile>(tile(name)).isLifted;

    testWidgets('a file that the user drags grows to 1.03 and gets a shadow in 150 ms', (tester) async {
      await tester.pumpMono(app.field(files: _items(3)));
      final mouse = await tester.startGesture(tester.getCenter(handle('a.jpg')), kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(scaleOf(tester, 'a.jpg'), 1);
      expect(hasShadow(tester, 'a.jpg'), isTrue);
      await tester.pump(const Duration(milliseconds: 75));
      expect(scaleOf(tester, 'a.jpg'), inExclusiveRange(1, 1.03));
      await tester.pump(const Duration(milliseconds: 80));
      expect(scaleOf(tester, 'a.jpg'), moreOrLessEquals(1.03));
      await mouse.moveBy(const Offset(0, 40));
      await mouse.up();
      await tester.pump();
      final released = tester.getCenter(handle('a.jpg'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getCenter(handle('a.jpg')).dy, lessThan(released.dy));
      await tester.pumpAndSettle();
      expect(scaleOf(tester, 'a.jpg'), 1);
      expect(hasShadow(tester, 'a.jpg'), isFalse);
    });

    testWidgets('with reduced motion, it does not grow, and each file goes to its position at once', (tester) async {
      const around = Around(size: Windows.tablet, reducedMotion: true);
      await tester.pumpMono(app.field(files: _items(3)), around: around);
      final first = tester.getRect(handle('a.jpg'));
      final second = tester.getRect(handle('b.jpg'));
      final mouse = await tester.startGesture(first.center, kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(10, 0));
      await mouse.moveBy(const Offset(100, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(scaleOf(tester, 'a.jpg'), 1);
      expect(tester.getCenter(handle('a.jpg')), first.center + const Offset(100, 0));
      expect(tester.getRect(handle('b.jpg')), first);
      await mouse.up();
      await tester.pump();
      expect(tester.getRect(handle('a.jpg')), second);
    });

    testWidgets('a new size of the window moves nothing', (tester) async {
      await tester.pumpMono(
        app.field(files: _items(5)),
        around: const Around(size: Windows.phone),
      );
      await tester.pumpMono(
        app.field(files: _items(5)),
        around: const Around(size: Windows.desktop),
        settle: false,
      );
      final place = tester.getRect(handle('e.jpg'));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getRect(handle('e.jpg')), place);
    });
  });

  testWidgets('file-upload/moment: the error of the form gives one moment', (tester) async {
    final moments = await tester.pumpMono(app.field());
    await tester.pumpMono(app.field(error: 'Add a photo.'), moments: moments);
    await tester.pumpMono(app.field(error: 'Add two photos.'), moments: moments);
    expect(moments, [moment(MonoMoment.error, 'file-upload')]);
  });

  testWidgets('file-upload/no-direct-feedback: a move and a refused file only emit moments', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        return null;
      });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final moments = await tester.pumpMono(app.field(files: _items(3)));
    await tester.tap(handle('a.jpg'));
    await tester.pump();
    await tester.tap(handle('b.jpg'));
    await tester.pumpAndSettle();
    await pick(tester, [_file('notes.txt')]);
    expect(moments.map((event) => event.moment), [
      MonoMoment.dragStart,
      MonoMoment.snap,
      MonoMoment.press,
      MonoMoment.error,
    ]);
    expect(calls.where((call) => call.startsWith('HapticFeedback') || call.startsWith('SystemSound')), isEmpty);
  });

  testWidgets('a picture that does not load gives its place to the sign and the name', (tester) async {
    await tester.pumpMono(app.field(files: [_item('a.jpg', picture: true), _item('b.jpg')]));
    expect(find.descendant(of: tile('a.jpg'), matching: text('a.jpg')), findsNothing);
    expect(find.descendant(of: tile('b.jpg'), matching: text('b.jpg')), findsWidgets);
    expect(find.byType(UploadGrid), findsOneWidget);
  });

  final all = [
    _item('front.jpg', picture: true),
    for (final state in [MonoUploadState.uploading, MonoUploadState.processing])
      MonoUploadItem(
        id: state,
        file: MonoUploadFile(name: '${state.name}.jpg'),
        state: state,
        progress: 0.64,
      ),
    _item('side-of-the-item.jpg', state: MonoUploadState.failed),
    _item('registration-certificate-2026.pdf'),
    const MonoUploadItem(
      id: 'clip',
      file: MonoUploadFile(name: 'clip.mp4', length: Duration(seconds: 42)),
    ),
    _refused,
  ];
  final samples = <String, WidgetBuilder>{
    'empty': (_) => _App().field(help: 'Four photos are better.'),
    'files': (_) => _App().field(files: all, error: 'Add one more photo.'),
    'failed cover': (_) => _App().field(files: [_item('a-long-name-of-a-file.jpg', state: MonoUploadState.failed)]),
    'disabled': (_) => _App().field(files: all.sublist(3), enabled: false),
  };
  sizeTests('file-upload', samples);
  // file-upload/target
  targetTests('file-upload', samples);
  contrastTests('file-upload', samples);
  endTests(
    'file-upload',
    build: (_) => _App().field(files: _items(3)),
    act: (tester) async {
      final mouse = await tester.startGesture(tester.getCenter(handle('a.jpg')), kind: PointerDeviceKind.mouse);
      await mouse.moveBy(const Offset(10, 0));
      await mouse.moveBy(const Offset(100, 0));
      await tester.pump();
      await mouse.up();
    },
  );
}
