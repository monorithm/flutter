import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the fonts of the design before each test file. The font of the tests has a square for each letter, thus a text
/// would be too wide.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    _load('Inter', ['Inter.ttf', 'Inter-Italic.ttf']),
    _load('JetBrains Mono', ['JetBrainsMono.ttf', 'JetBrainsMono-Italic.ttf']),
  ]);
  await testMain();
}

Future<void> _load(String family, List<String> files) {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(File('lib/fonts/$file').readAsBytes().then(ByteData.sublistView));
  }
  return loader.load();
}
