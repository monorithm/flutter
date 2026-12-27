import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';

/// The messages of the announcer, in their sequence.
List<String> listen(WidgetTester tester) {
  final messages = <String>[];
  String? last;
  void read() {
    for (final widget in tester.widgetList<Semantics>(
      find.descendant(
        of: find.byType(AnnouncerHost),
        matching: find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false)),
      ),
    )) {
      final label = widget.properties.label ?? '';
      if (label.isNotEmpty && label != last) messages.add(label);
      if (label.isNotEmpty) last = label;
    }
  }

  void each(Duration _) {
    read();
    WidgetsBinding.instance.addPostFrameCallback(each);
  }

  WidgetsBinding.instance.addPostFrameCallback(each);
  return messages;
}
