import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/toast/toast_queue.dart';

ToastContent _content(String title, {MonoToastTone tone = MonoToastTone.success, bool action = false}) => ToastContent(
  tone: tone,
  title: title,
  action: action ? MonoToastAction(label: 'Undo', onPressed: () {}) : null,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ToastQueue queue;
  setUp(() => queue = ToastQueue());
  tearDown(() => queue.dispose());

  List<String> shown() => [for (final entry in queue.shown) entry.content.title];
  ToastEntry add(String title, {MonoToastTone tone = MonoToastTone.success, bool action = false}) =>
      queue.add(_content(title, tone: tone, action: action));

  test('toast/queue-max toast/queue-full: the oldest toast with a timer goes out for a new one', () {
    add('A', action: true);
    add('B');
    add('C');
    expect(shown(), ['A', 'B', 'C']);
    add('D');
    expect(shown(), ['A', 'C', 'D']);
    expect([for (final entry in queue.items) entry.content.title], ['A', 'B', 'C', 'D'], reason: 'B goes out');
    queue.remove(queue.items[1]);
    expect(queue.items, queue.shown);
  });

  test('toast/queue-full toast/queue-order: with no such toast, the new ones wait and come in their sequence', () {
    final first = add('A', tone: MonoToastTone.danger);
    final second = add('B', tone: MonoToastTone.loading);
    add('C', action: true);
    final fourth = add('D');
    add('E', tone: MonoToastTone.danger);
    add('F');
    expect(shown(), ['A', 'B', 'C']);
    expect(fourth.phase, ToastPhase.waits);
    queue.close(second);
    expect(shown(), ['A', 'C', 'D']);
    queue.close(first);
    expect(shown(), ['C', 'D', 'E']);
    queue.close(fourth);
    expect(shown(), ['C', 'E', 'F']);
  });

  test('toast/queue-order: a toast that waits can change and close', () {
    for (final title in ['A', 'B', 'C']) {
      add(title, action: true);
    }
    final fourth = add('D', tone: MonoToastTone.loading);
    final fifth = add('E');
    queue.update(fourth, _content('D is ready'));
    queue.close(fifth);
    expect(fifth.phase, ToastPhase.gone);
    queue.close(queue.shown.first);
    expect(shown(), ['B', 'C', 'D is ready']);
  });

  test('the same toast does not come again, on the screen and in the queue, but a loading toast does', () {
    final first = add('A', action: true);
    expect(add('A'), first);
    add('B', action: true);
    add('C', action: true);
    final fourth = add('D');
    expect(add('D'), fourth);
    expect(add('A', tone: MonoToastTone.info), isNot(first), reason: 'A different tone');
    final loading = add('Load', tone: MonoToastTone.loading);
    expect(add('Load', tone: MonoToastTone.loading), isNot(loading));
  });

  test('toast/dismiss toast/close-press: only the user gives the message, and a closed toast does not come back', () {
    var count = 0;
    ToastEntry show(String title) =>
        queue.add(ToastContent(tone: MonoToastTone.loading, title: title, onDismiss: () => count++));
    queue.close(show('A'));
    expect(count, 0);
    final entry = show('B');
    queue
      ..dismiss(entry)
      ..dismiss(entry);
    expect(count, 1);
    queue.update(entry, _content('B is ready'));
    expect(shown(), isEmpty);
    expect(entry.content.title, 'B');
  });

  test('closing all empties the queue', () {
    for (final title in ['A', 'B', 'C', 'D', 'E']) {
      add(title, action: true);
    }
    queue.closeAll();
    expect(queue.shown, isEmpty);
    for (final entry in [...queue.items]) {
      queue.remove(entry);
    }
    expect(queue.items, isEmpty);
    add('F');
    expect(shown(), ['F']);
  });
}
