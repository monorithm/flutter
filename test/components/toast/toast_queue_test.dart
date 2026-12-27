import 'package:flutter/foundation.dart';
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
  void build() {
    for (final entry in queue.items) {
      entry.isBuilt = true;
    }
  }

  ToastEntry add(String title, {MonoToastTone tone = MonoToastTone.success, bool action = false}) =>
      queue.add(_content(title, tone: tone, action: action)).entry;

  test('toast/queue-max toast/queue-full: the oldest toast with a timer goes out for a new one', () {
    add('A', action: true);
    add('B');
    add('C');
    expect(shown(), ['A', 'B', 'C']);
    build();
    add('D');
    expect(shown(), ['A', 'C', 'D']);
    expect([for (final entry in queue.items) entry.content.title], ['A', 'B', 'C', 'D'], reason: 'B goes out');
    queue.remove(queue.items[1]);
    expect(queue.items, queue.shown);
  });

  test('toast/queue-full: a toast that goes out before its first build is gone at once', () {
    final first = add('A');
    for (final title in ['B', 'C', 'D']) {
      add(title);
    }
    expect(first.phase, ToastPhase.gone);
    expect(shown(), ['B', 'C', 'D']);
    expect(queue.items, queue.shown);
    build();
    final last = add('Load', tone: MonoToastTone.loading);
    queue.close(last);
    expect(last.phase, ToastPhase.gone);
    queue.closeAll();
    expect([for (final entry in queue.items) entry.phase], everyElement(ToastPhase.leaves));
    expect(queue.items, isNotEmpty);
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
    final fourth = queue.add(_content('D', tone: MonoToastTone.loading));
    final fifth = add('E');
    queue.update(fourth, _content('D is ready'));
    queue.close(fifth);
    expect(fifth.phase, ToastPhase.gone);
    queue.close(queue.shown.first);
    expect(shown(), ['B', 'C', 'D is ready']);
  });

  test('toast/no-repeat: the same toast does not come again, on the screen and in the queue, but a loading toast '
      'does', () {
    final first = add('A');
    expect(add('A'), first);
    queue.closeAll();
    add('A', action: true);
    add('B', action: true);
    add('C', action: true);
    final fourth = add('D');
    expect(add('D'), fourth);
    expect(add('A', tone: MonoToastTone.info), isNot(first), reason: 'A different tone');
    final loading = add('Load', tone: MonoToastTone.loading);
    expect(add('Load', tone: MonoToastTone.loading), isNot(loading));
  });

  test('toast/no-repeat: a different action makes a different toast', () {
    void show() {}
    ToastEntry add(String? label, {VoidCallback? onPressed, String? reason}) => queue
        .add(
          ToastContent(
            tone: MonoToastTone.success,
            title: 'Product hidden',
            action: label == null ? null : MonoToastAction(label: label, onPressed: onPressed, disabledReason: reason),
          ),
        )
        .entry;
    final first = add('Undo', onPressed: show);
    expect(add('Undo', onPressed: show), first, reason: 'The same function');
    expect(add('Undo', onPressed: () {}), isNot(first));
    expect(add('Show', onPressed: show), isNot(first));
    expect(add(null), isNot(first));
    final disabled = add('Undo');
    expect(disabled, isNot(first));
    expect(add('Undo'), disabled);
    expect(add('Undo', reason: 'It is deleted'), isNot(disabled));
  });

  test('toast/no-repeat: a part of the app closes and changes only its own message', () {
    ToastHandle offline() => queue.add(_content('No connection', tone: MonoToastTone.danger));
    final first = offline(), second = offline(), third = offline();
    expect(shown(), ['No connection']);
    queue
      ..release(second)
      ..release(second);
    expect((first.isOpen, second.isOpen, third.isOpen), (true, false, true));
    expect(shown(), ['No connection']);
    queue
      ..update(second, _content('Second is ready'))
      ..update(third, _content('Third is ready'));
    expect(shown(), ['No connection', 'Third is ready'], reason: 'The third one gets a toast of its own');
    queue.update(first, _content('First is ready'));
    expect(shown(), ['First is ready', 'Third is ready'], reason: 'With no other part, it changes in its position');
    queue.release(first);
    expect(shown(), ['Third is ready']);
    expect((first.isOpen, third.isOpen), (false, true));
    // The end of the time, the action, and the user close it for all.
    final other = queue.add(_content('Third is ready'));
    expect(other.entry, third.entry);
    queue.close(third.entry);
    expect((other.isOpen, third.isOpen), (false, false));
    expect(shown(), isEmpty);
  });

  test('toast/no-repeat: a part of the app can change its message to a message that shows, and in the queue', () {
    final first = queue.add(_content('A', action: true));
    add('B', action: true);
    add('C', action: true);
    final fourth = queue.add(_content('D')), fifth = queue.add(_content('D'));
    queue.update(fifth, _content('E'));
    expect(fifth.entry.phase, ToastPhase.waits);
    queue
      ..release(first)
      ..update(fifth, _content('D'));
    expect(shown(), ['B', 'C', 'D']);
    expect(fifth.entry, isNot(fourth.entry), reason: 'A toast of its own changes in its position');
    final sixth = queue.add(_content('D'));
    queue.update(sixth, _content('D'));
    expect(sixth.entry, fourth.entry, reason: 'The same content');
  });

  test('toast/dismiss toast/close-press: only the user gives the message, and a closed toast does not come back', () {
    var count = 0;
    ToastHandle show(String title) => queue.add(_content(title, tone: MonoToastTone.loading), onDismiss: () => count++);
    queue.close(show('A').entry);
    expect(count, 0);
    final handle = show('B');
    queue
      ..dismiss(handle.entry)
      ..dismiss(handle.entry);
    expect(count, 1);
    queue.update(handle, _content('B is ready'));
    expect(shown(), isEmpty);
    expect(handle.entry.content.title, 'B');
  });

  test('toast/dismiss: each part of the app gets one message', () {
    final messages = <String>[];
    void both() => messages.add('both');
    ToastHandle show(VoidCallback? onDismiss) => queue.add(_content('A'), onDismiss: onDismiss);
    show(both);
    show(null);
    show(both);
    final closed = show(() => messages.add('closed'));
    final changed = show(() => messages.add('before'));
    queue
      ..release(closed)
      ..update(changed, _content('A'), onDismiss: () => messages.add('after'))
      ..dismiss(changed.entry);
    expect(messages, ['both', 'after']);
  });

  test('toast/focus-return: the newest call tells the place for the focus', () {
    final first = queue.add(_content('A'), cause: 'first');
    expect(first.entry.cause, 'first');
    final second = queue.add(_content('A'), cause: 'second');
    expect(first.entry.cause, 'second');
    queue.update(second, _content('B'));
    expect(second.entry.cause, 'second');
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
