import 'package:flutter_test/flutter_test.dart';

import '../../tool/clauses.dart';

void main() {
  // No component has this id: the tool reads this file too.
  const rules = [
    {'id': 'sample/press', 'level': 'MUST', 'text': 'A press runs the action.'},
    {'id': 'sample/press-scale', 'level': 'MUST', 'text': 'A press makes the button smaller.'},
    {'id': 'sample/two-actions', 'level': 'NEVER', 'text': 'A button has two actions.'},
    {'id': 'sample/label', 'level': 'SHOULD', 'text': 'The label starts with a verb.'},
  ];
  const file = 'test/components/sample/sample_test.dart';

  List<String> problems(Map<String, String> tests) =>
      problemsOf('sample', rules, {for (final MapEntry(:key, :value) in tests.entries) key: rulesIn(value)});

  /// The rules with no test when the test file of the component has [text].
  List<String> missing(String text) => [
    for (final problem in problems({file: text})) problem.split(' ').first,
  ];

  test('clauses/missing: a MUST rule and a NEVER rule with no test, but not a SHOULD rule', () {
    expect(problems({file: 'void main() {}'}), [
      'sample/press has no test and no reason: A press runs the action.',
      'sample/press-scale has no test and no reason: A press makes the button smaller.',
      'sample/two-actions has no test and no reason: A button has two actions.',
    ]);
  });

  test('clauses/name: the id is in the name of a test, of a group, or of a common test', () {
    for (final start in ['testWidgets(', 'test(\n    ', 'group(', 'targetTests(', 'for (final (name, size) in [(']) {
      expect(missing("$start'sample/press sample/two-actions: the text', () {});"), [
        'sample/press-scale',
      ], reason: start);
    }
    // A long name has more than one text, and a comment can be between them.
    expect(
      missing("""
      test(
        // The two forms.
        'sample/press, sample/press-scale: a press '
        "also names sample/two-actions",
        () {},
      );
    """),
      isEmpty,
    );
  });

  test('clauses/name: a rule does not count for a different rule with a longer id', () {
    expect(missing("test('sample/press-scale: smaller', () {});"), ['sample/press', 'sample/two-actions']);
  });

  test('clauses/comment: a comment, a reason, and a different text do not count', () {
    expect(
      missing('''
      import 'package:app/sample/press.dart';
      // sample/press
      /* test('sample/press: old', () {}); */
      test('a press // it is short', () {
        expect(presses, 1, reason: 'sample/press-scale');
        final rules = ['sample/two-actions'];
      });
    '''),
      ['sample/press', 'sample/press-scale', 'sample/two-actions'],
    );
  });

  test('clauses/other-folder: a test of a shared part can name the rule', () {
    expect(
      problems({
        'test/base/press_test.dart': '''
      test('sample/press: a press', () {});
      test("sample/press-scale sample/two-actions: two", () {});
      // n/a menu/tv: a line of a different component.
    ''',
      }),
      isEmpty,
    );
  });

  test('clauses/reason: a line with a reason takes the place of a test', () {
    expect(
      missing('''
      // n/a sample/press: The system does it.
        // n/a sample/press-scale:
      // n/a sample/two-actions
    '''),
      ['sample/press-scale', 'sample/two-actions'],
    );
  });

  test('clauses/unknown: a line with a rule that the contract does not have', () {
    expect(
      problems({
        file:
            "test('sample/press sample/press-scale sample/two-actions: all', () {});\n\n"
            '// n/a sample/tv: There is no app for a TV.\n'
            '// n/a sample/label: A SHOULD rule is a rule too.\n',
      }),
      ['$file:3: the contract has no rule sample/tv, thus remove this n/a line'],
    );
  });
}
