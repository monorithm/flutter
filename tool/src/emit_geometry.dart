import 'emit_ir.dart';
import 'emit_names.dart';
import 'emit_tokens.dart';

/// The name of the class of a contract: icon-button gives IconButtonGeometry.
String geometryClass(String id) => '${pascal(wordsOf(id))}Geometry';

/// The name of an entry: value-label.padding-block gives valueLabelPaddingBlock.
String geometryName(String key) => camel(wordsOf(key));

/// The text of lib/src/tokens/geometry.g.dart.
String emitGeometry(Ir ir) {
  final out = StringBuffer()
    ..writeln(header(ir.version))
    ..writeln()
    ..writeln("import 'tokens.g.dart';");
  for (final contract in ir.contracts) {
    final id = contract['id'] as String;
    final type = geometryClass(id);
    final geometry = contract['geometry'] as Json;
    final names = {'tokens', 'hashCode', 'runtimeType'};
    out
      ..writeln()
      ..writeln('/// The geometry of the contract $id, in logical pixels.')
      ..writeln('final class $type {')
      ..writeln('  /// The geometry for the density of [tokens].')
      ..writeln('  const $type(this.tokens);')
      ..writeln()
      ..writeln('  /// The tokens for the entries that are a multiple of a token.')
      ..writeln('  final MonoTokens tokens;');
    for (final MapEntry(:key, :value) in geometry.entries) {
      final name = geometryName(key);
      if (!names.add(name) || isReserved(name)) {
        throw StateError('$id: the name $name of $key is not free');
      }
      final entry = _entry(ir, '$id $key', value as Json);
      out
        ..writeln()
        ..writeln('  /// $key: ${entry.doc}')
        ..writeln('  double get $name => ${entry.code};');
    }
    out.writeln('}');
  }
  return out.toString();
}

/// The Dart expression of an entry, and the text of its doc comment.
({String code, String doc}) _entry(Ir ir, String where, Json entry) {
  final unknown = entry.keys.toSet().difference(const {
    'value', 'unit', 'of', 'text', //
  });
  if (unknown.isNotEmpty) {
    throw StateError('$where: the emitter does not know ${unknown.join(', ')}');
  }
  final value = entry['value'] as num;
  final factor = number(value);
  if (entry['of'] case final String path) {
    // A geometry is a double. Only a dimension gives a double in logical pixels.
    final token = ir.canonical[path] as Json?;
    if (token?['type'] != 'dimension' || entry.length != 2) {
      throw StateError('$where: $path is not a token with a dimension');
    }
    final getter = 'tokens.${tokenGetter(path)}';
    final growth = const {'font-size', 'line-height'}.contains(groupOf(path))
        ? ' The token is a text size, thus the value follows the text size of the user.'
        : '';
    return switch (value) {
      1 => (code: getter, doc: 'the token $path.$growth'),
      -1 => (code: '-$getter', doc: 'the token $path with a minus sign.$growth'),
      _ => (code: '$factor * $getter', doc: '$factor times the token $path.$growth'),
    };
  }
  if (entry['unit'] != 'px') {
    throw StateError('$where: the emitter knows only px, not ${entry['unit']}');
  }
  return (
    code: factor,
    doc: entry['text'] == true
        ? '$factor px. This is a text size: it follows the text size of the user.'
        : '$factor px.',
  );
}
