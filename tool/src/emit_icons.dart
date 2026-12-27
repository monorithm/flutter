import 'emit_ir.dart';
import 'emit_names.dart';
import 'emit_path.dart';

/// The name of an icon in MonoIcons, in camelCase: chevron-right gives chevronRight. A name that is a word of Dart gets
/// the suffix Icon.
String iconName(String name) {
  final member = camel(wordsOf(name));
  return isReserved(member) ? '${member}Icon' : member;
}

/// The text of lib/src/icons/icons.g.dart.
String emitIcons(Ir ir) {
  final source = ir.files['icons.json']!;
  final icons = (source['icons'] as List).cast<Json>();
  final names = [for (final i in icons) iconName(i['name'] as String)];
  if (names.toSet().length != names.length) {
    throw StateError('Two icons have the same name');
  }
  final out = StringBuffer()
    ..writeln(header(ir.version))
    ..writeln()
    ..writeln("import 'icon_data.dart';")
    ..writeln()
    ..writeln('/// The grid of the drawings in [MonoIcons].')
    ..writeln('abstract final class MonoIconGrid {')
    ..writeln('  /// The width and the height of the grid.')
    ..writeln('  static const double size = ${number(source['grid'] as num)};')
    ..writeln()
    ..writeln(
      '  /// The width and the height of the live area in the center of the grid. Each end point of a line is in it.',
    )
    ..writeln('  static const double live = ${number(source['live'] as num)};')
    ..writeln()
    ..writeln('  /// The width of the line on the grid. It becomes larger and smaller with the size of the icon.')
    ..writeln('  static const double stroke = ${number(source['stroke'] as num)};')
    ..writeln('}')
    ..writeln()
    ..writeln(
      '/// The icons of the design. The name of an icon tells the object that it shows, and the comment tells its meaning.',
    )
    ..writeln('abstract final class MonoIcons {')
    ..writeln(icons.map(_icon).join('\n\n'))
    ..writeln('}')
    ..writeln()
    ..writeln(
      '/// The list of all icons, for example for a gallery. An app that uses it gets the drawing of each icon.',
    )
    ..writeln('abstract final class MonoIconCatalog {')
    ..writeln('  /// Each icon of [MonoIcons], in the order of the design.')
    ..writeln('  static const List<MonoIconData> all = [')
    ..writeln(names.map((name) => '    MonoIcons.$name,').join('\n'))
    ..writeln('  ];')
    ..writeln('}');
  return out.toString();
}

String _icon(Json icon) {
  final name = icon['name'] as String;
  final unknown = icon.keys.toSet().difference(const {
    'name', 'group', 'meaning', 'mirror', 'path', 'fill', 'cut', 'rtlPath', //
  });
  if (unknown.isNotEmpty) {
    throw StateError('The icon $name: the emitter does not know ${unknown.join(', ')}');
  }
  String ops(String key) => '[${pathOps(icon[key] as String).map(number).join(', ')}]';
  final mirror = icon['mirror'] as String;
  final redraw = icon.containsKey('rtlPath');
  if (!const {'no', 'yes', 'redraw'}.contains(mirror) || redraw != (mirror == 'redraw')) {
    throw StateError('The icon $name has the mirror $mirror');
  }
  final arguments = [
    text(name),
    ops('path'),
    if (mirror == 'yes') 'mirror: true',
    if (icon['fill'] == true) 'fill: true',
    if (icon.containsKey('cut')) 'cut: ${ops('cut')}',
    if (redraw) 'rtlOps: ${ops('rtlPath')}',
  ];
  return '  /// ${doc(icon['meaning'] as String)}\n'
      '  static const MonoIconData ${iconName(name)} = MonoIconData(${arguments.join(', ')});';
}
