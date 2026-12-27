import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import '../../tool/clauses.dart' show commentOrText;

/// The arguments of a call, and the code from the start of its function to the end of the call.
typedef _Call = ({List<String> arguments, String function});

/// A rule of AGENTS.md for the files in `lib/` that the analysis does not know.
///
/// A place with a good reason has a comment, for example `// ignore-rule: the sides of the device`. It is at the end of the
/// first or the last line of the place, or above it.
class _Rule {
  _Rule(String pattern, this.help, {this.isWrong, required this.bad, required this.good})
    : pattern = RegExp(pattern, multiLine: true);

  /// The code to find. When it ends with a parenthesis, it is a call.
  final RegExp pattern;

  /// What is wrong, and what is correct.
  final String help;

  /// Examines the call. Null: each place is wrong.
  final bool Function(_Call call)? isWrong;

  /// Samples for the test of this rule.
  final List<String> bad, good;
}

final _rules = [
  _Rule(
    r"^(?:im|ex)port 'package:flutter(?:/material|/cupertino|_localizations/)",
    'An import with the look of one system. Import package:flutter/widgets.dart, and write the texts in lib/src/l10n/.',
    bad: [
      "import 'package:flutter/material.dart';",
      "import 'package:flutter/cupertino.dart' show CupertinoIcons;",
      "import 'package:flutter_localizations/flutter_localizations.dart';",
    ],
    good: ["import 'package:flutter/widgets.dart';", "import '../material.dart';"],
  ),
  _Rule(
    r'\bColor\((?=0x|\d)|\bColor\.from(?:ARGB|RGBO)\(',
    'A typed color. Use a color of the design, for example context.mono.color.accent.',
    bad: ['const Color(0xff3366cc)', 'Color.fromARGB(255, 0, 0, 0)', 'Color.fromRGBO(\n  0, 0, 0, 0.5,\n)'],
    good: ['context.mono.color.accent', 'mono.color.fgStrong.withValues(alpha: opacity)', 'Color(value)'],
  ),
  _Rule(
    r'\bfontSize:\s*(?:[^,()]*[?:]\s*)?\d',
    'A typed font size. Use a size of the design with textStyleOf.',
    bad: ['TextStyle(fontSize: 14)', 'style.copyWith(fontSize: isLarge ? 16 : 14)'],
    good: ['TextStyle(fontSize: size)', 'textStyleOf(context, MonoTextSize.body)'],
  ),
  _Rule(
    r'\bFontWeight\.w\d',
    'A typed font weight. Use a weight of the design, for example context.mono.fontWeight.strong.',
    bad: ['TextStyle(fontWeight: FontWeight.w600)'],
    good: ['TextStyle(fontWeight: mono.fontWeight.strong)'],
  ),
  _Rule(
    r'\bDuration\(',
    'A typed time. Use a time of the design, for example context.mono.duration.fast.',
    isWrong: (call) => call.arguments.any(RegExp('^(?:milli)?seconds: (?:[^()]*[?:] )?[1-9]').hasMatch),
    bad: [
      'const Duration(milliseconds: 150)',
      'Duration(\n  seconds: 5,\n)',
      'Duration(milliseconds: isShort ? 90 : 150)',
    ],
    good: ['mono.duration.fast', 'Duration.zero', 'Duration(milliseconds: time.round())', 'const Duration(minutes: 1)'],
  ),
  _Rule(
    r'\blerp:\s*(?:Color|Decoration|BoxDecoration|BoxBorder|Border|BorderSide)\.lerp\b',
    'A change between two colors that does not look at their opacity: a fill that comes from nothing can flash. Use '
        'mixColor or mixBox.',
    bad: ['Smooth<Color>(value: color, lerp: Color.lerp, builder: build)', 'lerp:\n        BoxDecoration.lerp,'],
    good: ['Smooth<Color>(value: color, lerp: mixColor, builder: build)', 'final half = Color.lerp(a, b, 0.5);'],
  ),
  _Rule(
    r'\b(?:HapticFeedback|SystemSound)\.',
    'A direct haptic or a direct sound. Emit a moment of the design with emitMoment.',
    bad: ['HapticFeedback.selectionClick();', 'SystemSound.play(SystemSoundType.click);'],
    good: ['emitMoment(context, MonoMoment.select);'],
  ),
  _Rule(
    r'\bIconSize\(',
    'A color in an IconSize. An Icon of Flutter then has the color of the text around the part. Put the DefaultTextStyle '
        'around the IconSize.',
    isWrong: (call) => call.arguments.any(RegExp(r'^child: DefaultTextStyle\b').hasMatch),
    bad: ['IconSize(\n  size: size,\n  child: DefaultTextStyle.merge(style: style, child: icon),\n)'],
    good: ['DefaultTextStyle.merge(\n  style: style,\n  child: IconSize(size: size, child: icon),\n)'],
  ),
  _Rule(
    r'\bEdgeInsets\.(?:only|fromLTRB)\(|\bPositioned(?:\.fill)?\(|\bBorderRadius\.(?:only|horizontal)\(|\bBorder\(',
    'A left or a right side, which is wrong in a language from right to left. Use start and end: EdgeInsetsDirectional, '
        'PositionedDirectional, BorderRadiusDirectional, or BorderDirectional.',
    isWrong: (call) => _hasSides(call.arguments),
    bad: [
      'EdgeInsets.only(left: 8)',
      'EdgeInsets.fromLTRB(8, 0, 4, 0)',
      'Positioned(\n  top: 0,\n  right: 0,\n  child: child,\n)',
      'Positioned.fill(left: 8, child: child)',
      'BorderRadius.only(topLeft: radius, bottomRight: radius)',
      'BorderRadius.horizontal(right: radius)',
      'Border(left: line)',
    ],
    good: [
      'EdgeInsetsDirectional.only(start: 8)',
      'EdgeInsets.only(top: 8, bottom: isLast ? 0 : 8)',
      // Equal sides are correct in each language, and also the sides of the device.
      'EdgeInsets.fromLTRB(\n  side,\n  0,\n  side,\n  8,\n)',
      'EdgeInsets.fromLTRB(math.max(gap, safe.left), 0, math.max(gap, safe.right), 0)',
      'Positioned(left: 0, right: 0, bottom: 0, child: Row(children: [left, right]))',
      'BorderRadius.only(topLeft: radius, topRight: radius)',
      'Border(top: line)',
    ],
  ),
  _Rule(
    r'\bAlignment\.(?:center|top|bottom)(?:Left|Right)\b',
    'A left or a right side, which is wrong in a language from right to left. Use AlignmentDirectional.',
    bad: ['Align(alignment: Alignment.centerLeft, child: child)', 'Alignment.bottomRight'],
    good: ['Alignment.topCenter', 'AlignmentDirectional.centerStart'],
  ),
  _Rule(
    r'\bTextAlign\.(?:left|right)\b',
    'A left or a right side, which is wrong in a language from right to left. Use DirectedText.',
    bad: ['Text(name, textAlign: TextAlign.right)'],
    good: ['DirectedText(name, align: TextAlign.end)', 'TextAlign.center'],
  ),
  _Rule(
    r'\bTextPainter\(',
    'A measured text without the options of the user, for example bold text and more space between the letters. Take its '
        'style from shownStyleOf.',
    isWrong: (call) => !call.function.contains('shownStyleOf('),
    bad: [
      'TextPainter(text: TextSpan(text: name, style: style))..layout();',
      // The function that measures the text does not know the style of a different function.
      'class A {\n  Size a() {\n    return b(shownStyleOf(context, style));\n  }\n\n'
          '  Size b() {\n    return TextPainter(text: span);\n  }\n}',
    ],
    good: [
      'TextPainter(text: TextSpan(text: name, style: shownStyleOf(context, style)))',
      'class A {\n  Size a() {\n    final shown = shownStyleOf(context, style);\n    return TextPainter(text: span(shown));\n  }\n}',
      'Size a() {\n  final shown = shownStyleOf(context, style);\n  return TextPainter(text: span(shown));\n}',
    ],
  ),
];

/// True when the left side and the right side are different.
bool _hasSides(List<String> arguments) {
  final sides = {
    for (final (index, argument) in arguments.indexed)
      if (RegExp(r'^\w*(?:left|right|Left|Right): ').hasMatch(argument))
        argument
      // The arguments of EdgeInsets.fromLTRB have no names.
      else if (index.isEven && !RegExp(r'^\w+: ').hasMatch(argument))
        '${index == 0 ? 'left' : 'right'}: $argument',
  };
  const other = {'left': 'right', 'right': 'left', 'Left': 'Right', 'Right': 'Left'};
  final mirror = {
    for (final side in sides) side.replaceAllMapped(RegExp(other.keys.join('|')), (word) => other[word[0]]!),
  };
  return !sides.containsAll(mirror);
}

/// The arguments of the call whose first parenthesis is at [start], and the place of its last parenthesis.
({List<String> arguments, int end}) _callAt(String code, int start) {
  final arguments = <String>[];
  var from = start + 1;
  var depth = 0;
  for (var i = start; i < code.length; i++) {
    if ('([{'.contains(code[i])) depth++;
    if (')]}'.contains(code[i])) depth--;
    if (depth == 0 || depth == 1 && code[i] == ',') {
      final argument = code.substring(from, i).replaceAll(RegExp(r'\s+'), ' ').trim();
      // Nothing comes after the last comma of a long call.
      if (argument.isNotEmpty) arguments.add(argument);
      from = i + 1;
    }
    if (depth == 0) return (arguments: arguments, end: i);
  }
  return (arguments: arguments, end: code.length - 1);
}

/// The code from the start of the function, or of the member of a class, that has the place [start], to [end]. The formatter
/// writes a member after two spaces.
String _functionAt(String code, int start, int end) {
  final top = math.max(0, code.lastIndexOf(RegExp(r'^\w', multiLine: true), start));
  final isClass = RegExp(r'(?:\w+ )*(?:class|enum|extension|mixin)\b').matchAsPrefix(code, top) != null;
  final member = isClass ? code.lastIndexOf(RegExp(r'^  \w', multiLine: true), start) : top;
  return code.substring(math.max(top, member), end);
}

/// What is wrong in a file, with the number of the line.
List<String> _problemsIn(String path, String text) {
  // A word in a comment or in a text is not code. The other characters keep their places.
  final code = text.replaceAllMapped(
    commentOrText,
    (match) => match[0]!.startsWith("'package:") ? match[0]! : match[0]!.replaceAll(RegExp('.'), ' '),
  );
  final lines = text.split('\n');
  int lineAt(int place) => '\n'.allMatches(text.substring(0, place)).length;
  bool hasReason(int line) => RegExp(r'\bignore-rule: \S').hasMatch(lines[line]);
  final problems = <(int, String)>[];
  for (final rule in _rules) {
    for (final match in rule.pattern.allMatches(code)) {
      final call = match[0]!.endsWith('(') ? _callAt(code, match.end - 1) : null;
      if (rule.isWrong case final isWrong?) {
        final function = _functionAt(code, match.start, call!.end);
        if (!isWrong((arguments: call.arguments, function: function))) continue;
      }
      final line = lineAt(match.start);
      var above = line - 1;
      while (above >= 0 && lines[above].trimLeft().startsWith('//') && !hasReason(above)) {
        above--;
      }
      final isAbove = above >= 0 && lines[above].trimLeft().startsWith('//');
      if (isAbove || hasReason(line) || hasReason(lineAt(call?.end ?? match.end))) continue;
      problems.add((line, '$path:${line + 1}: ${rule.help}\n    ${lines[line].trim()}'));
    }
  }
  return [for (final (_, problem) in problems..sort((a, b) => a.$1.compareTo(b.$1))) problem];
}

void main() {
  test('source/files: each file in lib/ obeys the rules, or it has a comment with the reason', () {
    final files = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !file.path.endsWith('.g.dart')) file.path,
    ]..sort();
    final problems = [for (final path in files) ..._problemsIn(path, File(path).readAsStringSync())];
    if (problems.isEmpty) return;
    fail(
      '${problems.join('\n')}\n\nIf a place has a good reason, write it at the end of the line: // ignore-rule: <reason>',
    );
  });

  test('source/samples: each rule finds its bad samples, and no rule finds a good sample', () {
    for (final rule in _rules) {
      for (final sample in rule.bad) {
        expect(_problemsIn('lib/a.dart', sample), [contains(': ${rule.help}\n')], reason: sample);
      }
      for (final sample in rule.good) {
        expect(_problemsIn('lib/a.dart', sample), isEmpty, reason: sample);
      }
    }
  });

  test('source/line: the message has the line of the file, in the sequence of the file', () {
    const text = 'final a = 1;\nfinal b = Alignment.topLeft;\n\nfinal c = [\n  const Color(0xff3366cc),\n];\n';
    expect(_problemsIn('lib/a.dart', text), [
      startsWith('lib/a.dart:2: A left'),
      startsWith('lib/a.dart:5: A typed color'),
    ]);
    expect(_problemsIn('lib/a.dart', text).last, endsWith('\n    const Color(0xff3366cc),'));
  });

  test('source/comment: a word in a comment or in a text is not code', () {
    for (final sample in [
      '/// For example `Color(0xff3366cc)`.',
      '/* Alignment.topLeft */',
      "final help = 'Do not use TextAlign.left // or FontWeight.w600';",
      "Positioned(left: 0, child: Text('a) b, c'), right: 0)",
    ]) {
      expect(_problemsIn('lib/a.dart', sample), isEmpty, reason: sample);
    }
  });

  test('source/reason: a comment with a reason is in the first line, in the last line, or above', () {
    for (final (sample, isPermitted) in [
      ('const Duration(seconds: 1); // ignore-rule: a time of the input', true),
      ('const Duration(\n  seconds: 1,\n); // ignore-rule: a time of the input', true),
      ('// ignore-rule: a time of the input\nconst Duration(seconds: 1);', true),
      ('  // ignore-rule: a time of the input,\n  // and not a motion\n  const Duration(seconds: 1);', true),
      ('const Duration(seconds: 1); // ignore-rule', false),
      ('const Duration(seconds: 1); // ignore-rule: ', false),
      ('// The time of the input\nconst Duration(seconds: 1);', false),
      ('final a = Duration.zero; // ignore-rule: no time\nconst Duration(seconds: 1);', false),
    ]) {
      expect(_problemsIn('lib/a.dart', sample), hasLength(isPermitted ? 0 : 1), reason: sample);
    }
  });
}
