import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/src/base/announcer.dart';

/// The messages that a screen reader gets now, one for each announcer. A part of a message can have its own language.
List<AttributedString> messagesNow(WidgetTester tester) => [
  for (final widget in tester.widgetList<Semantics>(
    find.descendant(
      of: find.byType(AnnouncerHost),
      matching: find.byWidgetPredicate((widget) => widget is Semantics && (widget.properties.liveRegion ?? false)),
    ),
  ))
    widget.properties.attributedLabel ?? AttributedString(widget.properties.label ?? ''),
];

/// The parts of [message] with their languages, for example "Deutsch de".
List<String> voicesOf(AttributedString message) => [
  for (final voice in message.attributes.cast<LocaleStringAttribute>())
    '${voice.range.textInside(message.string)} ${voice.locale.toLanguageTag()}',
];

/// The messages of the announcer, in their sequence.
List<String> listen(WidgetTester tester) {
  final messages = <String>[];
  String? last;
  void read() {
    for (final AttributedString(string: label) in messagesNow(tester)) {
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
