import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/components/code_entry/code_boxes.dart';

void main() {
  const hidden = '\u200b';
  CodeBoxes boxes(String value, int position) => CodeBoxes.of(value, 6).at(position);
  TextEditingValue text(String text, [int? caret]) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: caret ?? text.length),
  );
  void expectBoxes(CodeBoxes? result, String value, int position) {
    expect(result?.value, value);
    expect(result?.position, position);
  }

  test('the text of the system has one hidden character, and it selects the digit of the box', () {
    expect(boxes('', 0).text, text(hidden));
    expect(boxes('12', 2).text, text('${hidden}12'));
    expect(boxes('12', 5).text, text('${hidden}12   '));
    expect(
      boxes('123', 1).text,
      const TextEditingValue(text: '${hidden}123', selection: TextSelection(baseOffset: 2, extentOffset: 3)),
    );
    expect(boxes('1 3', 1).text, text('${hidden}1 3', 2));
  });

  test('a digit goes into the box and replaces its digit', () {
    expectBoxes(boxes('', 0).edit(text('${hidden}4')), '4', 1);
    expectBoxes(boxes('1 3', 1).edit(text('${hidden}12 3', 3)), '123', 2);
    expectBoxes(boxes('123', 1).edit(text('${hidden}193', 3)), '193', 2);
    expectBoxes(boxes('123456', 5).edit(text('${hidden}123459')), '123459', 5);
    // The same digit: the text stays, and the caret moves.
    expectBoxes(boxes('123', 1).edit(text('${hidden}123', 3)), '123', 2);
    expect(boxes('123', 1).edit(text('${hidden}123', 2)), isNull);
    expect(boxes('', 0).edit(text('${hidden}a')), isNull);
    expect(boxes('', 0).edit(text('$hidden-')), isNull);
  });

  test('Backspace and Delete', () {
    expectBoxes(boxes('123', 2).edit(text('${hidden}12')), '12', 2);
    expectBoxes(boxes('12', 2).edit(text('${hidden}1')), '1', 1);
    expectBoxes(boxes('1 3', 1).edit(text('$hidden 3', 1)), '  3', 0);
    expectBoxes(boxes('1', 4).edit(text('${hidden}1  ')), '1', 3);
    expect(boxes('', 0).edit(text('')), isNull);
    expect(boxes(' 2', 0).edit(text(' 2', 0)), isNull);
    // Delete in an empty box.
    expect(boxes('1 3', 1).edit(text('${hidden}13', 2)), isNull);
    // The removal of a word, and of the full text before the caret.
    expectBoxes(boxes('123', 3).edit(text(hidden)), '', 0);
    expectBoxes(boxes('123', 3).edit(text('')), '', 0);
  });

  test('quick keys, before the system has the text of the boxes', () {
    // The system adds each key to its own text of before.
    CodeBoxes? quick(CodeBoxes start, TextEditingValue last, List<TextEditingValue> texts) {
      CodeBoxes? now = start;
      for (final next in texts) {
        now = (now ?? start).edit(next, last: last) ?? now;
        last = next;
      }
      return now;
    }

    expectBoxes(
      quick(boxes('123456', 0), boxes('123456', 0).text, [
        text('${hidden}923456', 2),
        text('${hidden}9823456', 3),
        text('${hidden}98723456', 4),
      ]),
      '987456',
      3,
    );
    // The same digit two times in the last box.
    expectBoxes(
      quick(boxes('12345', 5), boxes('12345', 5).text, [text('${hidden}123456'), text('${hidden}1234566')]),
      '123456',
      5,
    );
    // The boxes keep the digits after an empty box, and the system does not know the space for it.
    expectBoxes(
      quick(boxes('123456', 2), boxes('123456', 2).text, [text('${hidden}12456', 3), text('${hidden}1456', 2)]),
      '1  456',
      1,
    );
    // A quick letter changes nothing.
    expectBoxes(
      quick(boxes('123456', 0), boxes('123456', 0).text, [text('${hidden}923456', 2), text('${hidden}9a23456', 3)]),
      '923456',
      1,
    );
    // A code goes into all boxes.
    expectBoxes(
      quick(boxes('99', 1), boxes('99', 1).text, [text('${hidden}98', 3), text('${hidden}98123456')]),
      '123456',
      5,
    );
  });

  test('a code from a paste, from the system, or from an undo', () {
    for (final typed in ['123456', '123 456', '123-456', 'Code: 1234567', '\u0661\u0662\u0663\u0664\u0665\u0666']) {
      final result = boxes('99', 2).edit(text('${hidden}99$typed'));
      expectBoxes(result, '123456', 5);
      expect(result!.isCode, isTrue);
      expect(boxes('99', 2).edit(text(typed))?.value, '123456');
    }
    expectBoxes(boxes('123456', 5).edit(text('123')), '123', 3);
    expectBoxes(boxes('123456', 5).edit(text('${hidden}1 3', 3)), '1 3', 2);
    expectBoxes(boxes('123456', 5).edit(text('')), '', 0);
  });

  test('the value has a space for an empty box before a digit', () {
    expect(CodeBoxes.digitsOf('1x\u0663', 4), ['1', '', '3', '']);
    expect(boxes('1 3', 0).code, '');
    expect(boxes('123456789', 0).code, '123456');
    expect(CodeBoxes.of('123456', 6).position, 5);
    expect(CodeBoxes.of('1 3', 6).position, 1);
  });
}
