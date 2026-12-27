import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_gallery/gallery.dart';
import 'package:monorithm_gallery/home.dart';
import 'package:monorithm_gallery/pages.g.dart';
import 'package:monorithm_gallery/settings.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'walk.dart';

/// The samples show what their texts and their titles tell.
void main() {
  setUpAll(loadWalkFonts);

  for (final density in MonoDensity.values) {
    testWidgets('the fields of one section have the gap of a form (${density.name})', (tester) async {
      final defects = <String>[];
      for (final page in pages.where((page) => !page.hasOwnBar)) {
        await _open(tester, page.title, density: density);
        for (final section in find.byType(GallerySection, skipOffstage: false).evaluate()) {
          final fields = <Element>[];
          void visit(Element element) =>
              _isField(element.widget) ? fields.add(element) : element.visitChildElements(visit);
          section.visitChildElements(visit);
          final gap = section.mono.space.fieldGap;
          for (var i = 1; i < fields.length; i++) {
            final before = _rectOf(fields[i - 1]), after = _rectOf(fields[i]);
            // The fields can also be next to each other.
            if (after.top < before.bottom - 1) continue;
            final space = after.top - before.bottom;
            if (space < gap - 0.5) defects.add('${page.title}, ${fields[i].widget.runtimeType}: $space, and not $gap');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      }
      expect(defects, isEmpty, reason: defects.join('\n'));
    });
  }
}

const _fields = [
  'MonoAddressField',
  'MonoCheckbox',
  'MonoCodeEntry',
  'MonoCombobox',
  'MonoComposer',
  'MonoDatePicker',
  'MonoDateRangePicker',
  'MonoFileUpload',
  'MonoLocalePicker',
  'MonoMoneyField',
  'MonoMultiCombobox',
  'MonoOptionGroup',
  'MonoPhoneField',
  'MonoRadioGroup',
  'MonoRichTextEditor',
  'MonoSelect',
  'MonoSlider',
  'MonoSliderRange',
  'MonoStepper',
  'MonoSwitch',
  'MonoTextField',
];

/// The nested options of a checkbox are a part of its group.
bool _isField(Widget widget) =>
    _fields.contains('${widget.runtimeType}'.split('<').first) && !(widget is MonoCheckbox && widget.nested);

Rect _rectOf(Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Opens the page [title] in a high window, thus all its samples have a layout.
Future<void> _open(WidgetTester tester, String title, {double width = 390, MonoDensity? density}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, 4000);
  addTearDown(tester.view.reset);
  final settings = GallerySettings();
  addTearDown(settings.dispose);
  await tester.pumpWidget(
    MonoApp(
      key: UniqueKey(),
      haptics: false,
      reducedMotion: true,
      density: density,
      builder: (context, navigator) => GallerySettingsScope(settings: settings, child: navigator!),
      home: PageScreen(pages.singleWhere((page) => page.title == title)),
    ),
  );
  // Some pages have a motion with no end, thus the time has a limit.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
