import 'dart:convert';
import 'dart:io';

/// A JSON object.
typedef Json = Map<String, dynamic>;

// The tests run from the root of the package. They read the pinned IR in the submodule design/.
Json _read(String path) => jsonDecode(File(path).readAsStringSync()) as Json;

/// The version of the pinned design.
final String version = _read('design/package.json')['version'] as String;

/// One file of the pinned IR.
Json irFile(String name) => _read('design/ir/$version/$name');

/// The tokens of the pinned IR, by their paths.
final Json canonical = irFile('canonical.json');

/// The contracts of the pinned IR, by their ids.
final Map<String, Json> contracts = {
  for (final file in Directory('design/ir/$version/contracts').listSync())
    if (file.path.endsWith('.json')) file.uri.pathSegments.last.replaceFirst('.json', ''): _read(file.path),
};
