// The emitter of monorithm_ui. It reads only the intermediate form (IR) of the design: ir/<version>/ of the
// submodule design/ (monorithm/design at a tag), at the version of that checkout. It writes:
//   lib/src/tokens/tokens.g.dart       the tokens as Dart constants (tool/src/emit_tokens.dart)
//   lib/src/tokens/geometry.g.dart     the geometry of each contract (tool/src/emit_geometry.dart)
//   lib/src/icons/icons.g.dart         the drawings of the icons (tool/src/emit_icons.dart)
//   lib/src/l10n/scripts.g.dart        the fonts and the line heights of the scripts (tool/src/emit_scripts.dart)
//   lib/src/feedback/feedback.g.dart   the moments, the haptics, and the sounds (tool/src/emit_feedback.dart)
//   test/tokens/members.g.dart         the list of all members, for the tests (tool/src/emit_members.dart)
//
//   dart run tool/emit.dart           write the files
//   dart run tool/emit.dart --check   fail if a committed file differs from the output (the drift check of CI)
//
// The two commands fail if a file of the IR does not match its checksum in the manifest. Data that the emitter does not
// know, for example a token of a new type, is always an error: the emitter leaves out nothing without a message.
import 'dart:io';

import 'src/emit_feedback.dart';
import 'src/emit_geometry.dart';
import 'src/emit_icons.dart';
import 'src/emit_ir.dart';
import 'src/emit_members.dart';
import 'src/emit_scripts.dart';
import 'src/emit_tokens.dart';

/// The generated files, with the function that gives the text of each one.
const outputs = <String, String Function(Ir ir)>{
  'lib/src/tokens/tokens.g.dart': emitTokens,
  'lib/src/tokens/geometry.g.dart': emitGeometry,
  'lib/src/icons/icons.g.dart': emitIcons,
  'lib/src/l10n/scripts.g.dart': emitScripts,
  'lib/src/feedback/feedback.g.dart': emitFeedback,
  'test/tokens/members.g.dart': emitMembers,
};

void main(List<String> args) {
  if (args.any((arg) => arg != '--check')) {
    stderr.writeln('emit: the only option is --check');
    exitCode = 64;
    return;
  }
  final ir = Ir.read();
  final texts = outputs.map((path, emit) => MapEntry(path, emit(ir)));
  if (args.contains('--check')) {
    final different = [
      for (final MapEntry(key: path, value: text) in texts.entries)
        if (!File(path).existsSync() || File(path).readAsStringSync() != text) path,
    ];
    if (different.isNotEmpty) {
      stderr.writeln(
        'emit: ${different.join(', ')} differs from the output of the emitter. Run: dart run tool/emit.dart',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln(
      'emit: the IR of design ${ir.version} matches its manifest, and ${texts.length} files match the IR.',
    );
    return;
  }
  texts.forEach(
    (path, text) => File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(text),
  );
  stdout.writeln('emit: wrote ${texts.keys.join(', ')}');
}
