import 'emit_ir.dart';
import 'emit_names.dart';

/// The text of lib/src/l10n/scripts.g.dart.
String emitScripts(Ir ir) {
  final source = ir.files['scripts.json']!;
  final scripts = (source['scripts'] as List).cast<Json>();
  final other = source['other'] as Json;
  final latin = scripts.singleWhere((s) => s['code'] == 'Latn');
  String member(Json script) => camel(wordsOf(script['id'] as String));
  return '''
${header(ir.version)}

/// The values of the design for the text of one script.
final class ScriptInfo {
  /// The values of the script [id].
  const ScriptInfo({
    required this.id,
    required this.code,
    required this.languages,
    required this.tags,
    required this.font,
    required this.letterSpacing,
    required this.italic,
    required this.lineHeightScale,
    required this.pointerLineHeight,
    required this.touchLineHeight,
  });

  /// The name of the script in the design, for example `chinese-simplified`.
  final String id;

  /// The code of the script in ISO 15924, for example `Hans`. It is empty for [ScriptTable.other], which has many codes.
  final String code;

  /// The languages that usually use the script.
  final List<String> languages;

  /// The languages that use the script in one region, but usually use a different script, for example `uz-AF`.
  final List<String> tags;

  /// The font of the script. It comes after the first font of the text, thus digits and Latin names stay in that font.
  final String font;

  /// True if the script has the letter spacing of the tokens. If not, its letter spacing is 0.
  final bool letterSpacing;

  /// True if the script has an italic form. If not, no text is italic, and an emphasis has the weight strong.
  final bool italic;

  /// The multiple of the line height of each text size. The function `scaledLineHeight` applies it.
  final double lineHeightScale;

  /// The line height of the body text for the density pointer, in logical pixels.
  final double pointerLineHeight;

  /// The line height of the body text for the density touch, in logical pixels.
  final double touchLineHeight;
}

/// The scripts of the design. The function `scriptOf` finds the script of a locale.
abstract final class ScriptTable {
  /// A line height with a scale of more than 1 goes up to the next multiple of this number.
  static const double lineHeightStep = ${number(source['round'] as num)};

  /// Each script with values of its own.
  static const List<ScriptInfo> all = [${scripts.map(member).join(', ')}];

${scripts.map((s) => '  /// ${doc(s['name'] as String)}.\n  static const ScriptInfo ${member(s)} = ${_script(s, s)};').join('\n\n')}

  /// The scripts for which the design has no font and no line height. They have the values of Latin, but no letter spacing.
  static const ScriptInfo other = ${_script({...other, 'id': 'other', 'code': '', 'letterSpacing': false}, latin)};

  /// The codes of the scripts of [other] in ISO 15924.
  static const List<String> otherCodes = ${_texts(other['codes'])};
}
''';
}

String _texts(Object? values) =>
    '[${((values ?? const <Object?>[]) as List).map((v) => text(v as String)).join(', ')}]';

/// The entry [script]. The values that it does not have come from [base].
String _script(Json script, Json base) {
  Object? value(String key) => script[key] ?? base[key];
  final line = value('lineHeight') as Json;
  return 'ScriptInfo${arguments(['id: ${text(script['id'] as String)}', 'code: ${text(script['code'] as String)}', 'languages: ${_texts(script['languages'])}', 'tags: ${_texts(script['tags'])}', 'font: ${text(value('font') as String)}', 'letterSpacing: ${value('letterSpacing') as bool}', 'italic: ${value('italic') as bool}', 'lineHeightScale: ${number(line['scale'] as num)}', 'pointerLineHeight: ${number(line['pointer'] as num)}', 'touchLineHeight: ${number(line['touch'] as num)}'], '  ')}';
}
