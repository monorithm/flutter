import 'emit_geometry.dart';
import 'emit_icons.dart';
import 'emit_ir.dart';
import 'emit_names.dart';
import 'emit_tokens.dart';

/// The text of test/tokens/members.g.dart: the member of each token, of each entry of a geometry, and of each icon. A
/// test cannot find a member by its name, thus it needs this list to compare each value with the IR.
String emitMembers(Ir ir) {
  final icons = (ir.files['icons.json']!['icons'] as List).cast<Json>();
  return '''
${header(ir.version)}
// Only the tests use this file.

import 'package:monorithm_ui/src/icons/icon_data.dart';
import 'package:monorithm_ui/src/icons/icons.g.dart';
import 'package:monorithm_ui/src/tokens/geometry.g.dart';
import 'package:monorithm_ui/src/tokens/tokens.g.dart';

/// The member of each token, by the path of the token. The colors for more contrast have no member.
final Map<String, Object Function(MonoTokens t)> tokenMembers = {
${ir.canonical.keys.where((path) => !isContrast(path)).map((path) => "  '$path': (t) => t.${tokenGetter(path)},").join('\n')}
};

/// The member of each entry of a geometry, by the id of the contract and the key of the entry.
final Map<String, Map<String, double Function(MonoTokens t)>> geometryMembers = {
${ir.contracts.map(_contract).join('\n')}
};

/// The member of each icon, by the name of the icon.
const Map<String, MonoIconData> iconMembers = {
${icons.map((i) => "  '${i['name']}': MonoIcons.${iconName(i['name'] as String)},").join('\n')}
};
''';
}

String _contract(Json contract) {
  final id = contract['id'] as String;
  final entries = (contract['geometry'] as Json).keys.map(
    (key) => "    '$key': (t) => ${geometryClass(id)}(t).${geometryName(key)},\n",
  );
  return "  '$id': {\n${entries.join()}  },";
}
