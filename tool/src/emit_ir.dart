import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The folder of the submodule of the design source.
const _design = 'design';

/// A JSON object.
typedef Json = Map<String, dynamic>;

/// The intermediate form (IR) of one version of the design.
final class Ir {
  /// The IR of the design [version] with its [files].
  const Ir(this.version, this.files);

  /// Reads the IR at the version of the checked-out design source.
  ///
  /// It stops with an error if the IR does not match its manifest: a different version, a checksum that is not correct,
  /// or a file that is only in one of the two.
  factory Ir.read() {
    final package = _decode(File('$_design/package.json').readAsBytesSync());
    final version = package['version'] as String;
    final folder = Directory('$_design/ir/$version');
    final manifest = _decode(File('${folder.path}/manifest.json').readAsBytesSync());
    if (manifest['language'] != version) {
      throw StateError('The IR is design ${manifest['language']}, the source is $version');
    }
    final sums = manifest['files'] as Json;
    for (final file in folder.listSync(recursive: true).whereType<File>()) {
      final name = file.path.substring(folder.path.length + 1).replaceAll(Platform.pathSeparator, '/');
      if (name.endsWith('.json') && name != 'manifest.json' && !sums.containsKey(name)) {
        throw StateError('The IR file $name is not in the manifest');
      }
    }
    return Ir(version, {
      for (final name in sums.keys.toList()..sort())
        name: _decode(_checked(name, File('${folder.path}/$name'), sums[name] as String)),
    });
  }

  /// The design version.
  final String version;

  /// The files of the IR, by their names, for example contracts/button.json.
  final Map<String, Json> files;

  /// The tokens, by their paths.
  Json get canonical => files['canonical.json']!;

  /// The axes, with their contexts and their fallbacks.
  Json get axes => files['axes.json']!;

  /// The contracts, in the order of their names.
  Iterable<Json> get contracts =>
      files.entries.where((file) => file.key.startsWith('contracts/')).map((file) => file.value);

  static Json _decode(List<int> bytes) => jsonDecode(utf8.decode(bytes)) as Json;

  static List<int> _checked(String name, File file, String sum) {
    final bytes = file.readAsBytesSync();
    if (sha256.convert(bytes).toString() != sum) {
      throw StateError('The IR file $name does not match its checksum in the manifest');
    }
    return bytes;
  }
}
