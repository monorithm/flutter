import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// README.md shows how the root operates in an app with Material.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    show FloatingActionButton, Icons, MaterialApp, Scaffold, Theme, ThemeData, ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

// The examples of README.md, as real code. The first test finds each example of README.md in this file, thus an example that
// does not compile or does not operate fails here. If you change an example, change it at the two places.

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Center(
      child: Container(
        height: mono.size.controlMd,
        padding: EdgeInsets.symmetric(horizontal: mono.space.x4),
        decoration: BoxDecoration(color: mono.color.surface, borderRadius: BorderRadius.circular(mono.radius.md)),
        child: const MonoIcon(MonoIcons.search),
      ),
    );
  }
}

class ShopPage extends StatefulWidget {
  const ShopPage({super.key});

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  final _items = ['Desk lamp', 'Notebook'];

  void _open(String item) => Navigator.push(
    context,
    MonoPageRoute<void>(
      builder: (context) => MonoPageBody(
        appBar: MonoAppBar.detail(title: item),
        child: const MonoText('This item is in stock.'),
      ),
    ),
  );

  Future<void> _add() async {
    final name = await showMonoSheet<String>(
      context: context,
      title: 'New item',
      builder: (context) => MonoForm(
        submitLabel: 'Add',
        onSubmit: (form) async {
          Navigator.pop(context, form['name']);
          return null;
        },
        children: [
          MonoTextField(
            label: 'Name',
            name: 'name',
            isRequired: true,
            validator: MonoValidators.notEmpty('Enter a name'),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;
    setState(() => _items.add(name));
    MonoToasts.of(context).show(title: 'Item added', text: name);
  }

  @override
  Widget build(BuildContext context) => MonoPageBody(
    appBar: MonoAppBar.primary(
      title: 'Shop',
      end: [MonoIconButton(label: 'Add an item', icon: const MonoIcon(MonoIcons.plus), onPressed: _add)],
    ),
    child: MonoList(
      label: 'Items',
      flush: true,
      children: [for (final item in _items) MonoListRow.link(title: item, onPressed: () => _open(item))],
    ),
  );
}

class LeaveGuard extends StatelessWidget {
  const LeaveGuard({super.key, required this.form, required this.child});

  final MonoFormController form;
  final Widget child;

  Future<void> _ask(BuildContext context) async {
    final leaves = await showMonoDialog(
      context: context,
      title: 'Leave the form?',
      description: 'Your changes are not saved.',
      confirmLabel: 'Leave',
      cancelLabel: 'Continue to edit',
      variant: MonoDialogVariant.destructive,
    );
    if (leaves && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: form,
    builder: (context, child) => PopScope(
      canPop: !form.isChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _ask(context);
      },
      child: child!,
    ),
    child: child,
  );
}

class GermanWords extends MonoLocalizations {
  const GermanWords();

  @override
  String get commonClose => 'Schliessen';

  @override
  String comboboxCount(String count, int amount) => amount == 1 ? '$count Ergebnis' : '$count Ergebnisse';
}

class WordsDelegate extends LocalizationsDelegate<MonoLocalizations> {
  const WordsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MonoLocalizations> load(Locale locale) =>
      SynchronousFuture(locale.languageCode == 'de' ? const GermanWords() : const MonoLocalizations());

  @override
  bool shouldReload(WordsDelegate old) => false;
}

Widget buildApp(Widget home) => MonoApp(
  localizationsDelegates: const [WordsDelegate()],
  supportedLocales: const [Locale('en'), Locale('de')],
  home: home,
);

Widget materialApp(ThemeMode themeMode, Widget home) => MaterialApp(
  theme: ThemeData.light(),
  darkTheme: ThemeData.dark(),
  themeMode: themeMode,
  builder: (context, child) => MonoRoot(brightness: Theme.of(context).brightness, child: child!),
  home: home,
);

Widget materialPage(Widget body, VoidCallback onAdd) => MonoSideSheetSpace(
  child: Scaffold(
    body: body,
    floatingActionButton: MonoToastSpace(
      child: FloatingActionButton(onPressed: onAdd, child: const Icon(Icons.add)),
    ),
  ),
);

Widget lightPart(Widget part) => MonoTheme(
  brightness: Brightness.light,
  child: MonoTheme(density: MonoDensity.touch, child: part),
);

Widget feedbackApp({
  required bool haptics,
  required MonoSoundLevel sound,
  MonoSoundPlayer? player,
  required Widget home,
}) =>
    MonoApp(haptics: haptics, sound: sound, soundPlayer: player, onMoment: (event) => debugPrint('$event'), home: home);

class NamePage extends StatefulWidget {
  const NamePage({super.key});

  @override
  State<NamePage> createState() => _NamePageState();
}

class _NamePageState extends State<NamePage> {
  String? _name;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      MonoForm(
        onSubmit: (data) {
          setState(() => _name = data['name']! as String);
          return null;
        },
        children: [
          MonoTextField(
            label: 'Name',
            name: 'name',
            isRequired: true,
            validator: MonoValidators.notEmpty('Enter your name'),
          ),
        ],
      ),
      if (_name case final name?) Text('Hello, $name'),
    ],
  );
}

class OrderPart extends StatelessWidget {
  const OrderPart({super.key, required this.onSave, required this.onDelete});

  final VoidCallback onSave;
  final VoidCallback onDelete;

  Future<void> _delete(BuildContext context) async {
    final isSure = await showMonoDialog(
      context: context,
      title: 'Delete the order?',
      description: 'The customer gets a message.',
      confirmLabel: 'Delete',
      cancelLabel: 'Keep it',
      variant: MonoDialogVariant.destructive,
    );
    if (isSure) onDelete();
  }

  @override
  Widget build(BuildContext context) => MonoCard(
    children: [
      MonoCardHeader(
        title: 'Order 1042',
        headingLevel: 2,
        actions: [
          MonoMenu(
            label: 'More',
            items: [MonoMenuItem(label: 'Print', onSelected: () => debugPrint('Print'))],
            destructive: MonoMenuItem(label: 'Delete', onSelected: () => _delete(context)),
            builder: (context, menu) =>
                MonoIconButton(label: 'More', icon: const MonoIcon(MonoIcons.more), onPressed: menu.toggle),
          ),
        ],
      ),
      MonoCardBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: context.mono.space.x4,
          children: [
            const MonoBadge('Paid', tone: MonoTone.success),
            const MonoTextField(label: 'Name', name: 'name', help: 'As on the parcel'),
            const MonoTextField.multiline(label: 'Note', name: 'note', optional: true),
            const MonoSelect(
              label: 'Size',
              name: 'size',
              initialValue: 'm',
              options: [
                MonoSelectOption(value: 's', label: 'Small'),
                MonoSelectOption(value: 'm', label: 'Medium'),
              ],
            ),
            MonoDatePicker(label: 'Delivery', name: 'delivery', min: MonoDate.of(DateTime.now())),
            const MonoCheckbox(label: 'Gift', name: 'gift'),
            MonoButton(onPressed: onSave, variant: MonoButtonVariant.primary, child: const Text('Save')),
          ],
        ),
      ),
    ],
  );
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final families = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<Object?>;
  for (final family in families.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font in (family['fonts']! as List<Object?>).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
  await testMain();
}

class ShopAreas extends StatefulWidget {
  const ShopAreas({super.key});

  @override
  State<ShopAreas> createState() => _ShopAreasState();
}

class _ShopAreasState extends State<ShopAreas> {
  static const _names = ['Home', 'Orders', 'Account'];
  int _index = 0;

  void _go(int index) => setState(() => _index = index);

  void _open(BuildContext context, String order) => MonoAppShell.openDetail<void>(
    context,
    (context) => MonoPageBody(
      appBar: MonoAppBar.detail(title: order, backTo: 'Orders'),
      child: const MonoText('The customer paid this order.'),
    ),
  );

  @override
  Widget build(BuildContext context) => MonoAppShell(
    label: 'Main',
    groups: const [
      MonoDestinationGroup(
        destinations: [
          MonoDestination(label: 'Home', icon: MonoIcon(MonoIcons.home)),
          MonoDestination(label: 'Orders', icon: MonoIcon(MonoIcons.bag)),
          MonoDestination(label: 'Account', icon: MonoIcon(MonoIcons.user)),
        ],
      ),
    ],
    currentIndex: _index,
    onSelected: _go,
    phoneHeaderBuilder: (context, index) => MonoAppBar.primary(title: _names[index]),
    header: MonoAppBar.header(
      start: const MonoAppShellToggle(),
      child: MonoBreadcrumb(
        items: [
          MonoBreadcrumbItem(label: 'Sample shop', onPressed: () => _go(0)),
          MonoBreadcrumbItem(label: _names[_index]),
        ],
      ),
    ),
    builder: (context, index) => MonoPageBody(
      head: MonoPageHead(title: _names[index]),
      child: index == 1
          ? MonoList(
              label: 'Orders',
              flush: true,
              children: [
                for (final order in ['Order 1042', 'Order 1041'])
                  MonoListRow.link(title: order, onPressed: () => _open(context, order)),
              ],
            )
          : MonoText('This is the area ${_names[index]}.'),
    ),
  );
}

/// The code with no imports, no `main`, no space, and no comma at the end of a list.
String _plain(String code) => code
    .replaceAll(RegExp(r"^import '.*';$", multiLine: true), '')
    .replaceAll(RegExp(r'^void main\(\).*$', multiLine: true), '')
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (match) => match[1]!);

void main() {
  test('each example of README.md is in this file, and each of its imports is a library of the package', () {
    final readme = File('README.md').readAsStringSync();
    final here = _plain(File('test/readme_test.dart').readAsStringSync());
    final examples = [for (final match in RegExp(r'```dart\n(.*?)```', dotAll: true).allMatches(readme)) match[1]!];
    expect(examples, hasLength(13));
    for (final example in examples) {
      expect(here, contains(_plain(example)));
    }
    for (final match in RegExp(r'package:monorithm_ui/(\w+\.dart)').allMatches(readme)) {
      expect(File('lib/${match[1]}').existsSync(), isTrue, reason: match[0]);
    }
  });

  test('README.md names each library of the package', () {
    final readme = File('README.md').readAsStringSync();
    for (final file in Directory('lib').listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      expect(readme, contains('| `$name` |'));
    }
  });

  testWidgets('the first app of README.md shows its icon', (tester) async {
    await tester.pumpWidget(const MonoApp(title: 'Example', home: HomePage()));
    expect(find.byType(MonoIcon), findsOneWidget);
  });

  for (final (name, size) in [
    ('a phone', const Size(390, 844)),
    ('a tablet', const Size(834, 1194)),
    ('a computer', const Size(1280, 800)),
  ]) {
    testWidgets('on $name, an app with more than one area shows each title one time, and an order opens and closes', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MonoApp(home: ShopAreas()));
      await tester.pumpAndSettle();
      for (final area in ['Orders', 'Account', 'Home', 'Orders']) {
        await tester.tap(find.text(area).hitTestable().last);
        await tester.pumpAndSettle();
        final titles = find.semantics.byPredicate(
          (node) => node.label == area && node.getSemanticsData().headingLevel == 1,
        );
        expect(titles, findsOne, reason: area);
      }
      await tester.tap(find.text('Order 1042'));
      await tester.pumpAndSettle();
      expect(find.text('Order 1042').hitTestable(), findsOneWidget);
      expect(find.text('The customer paid this order.'), findsOneWidget);
      expect(find.byType(MonoTabBar).hitTestable(), findsNothing);
      await tester.tap(find.bySemanticsLabel('Back to Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Order 1041').hitTestable(), findsOneWidget);
      expect(find.byType(MonoTabBar).hitTestable(), size.width < 768 ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('in an app with Material, the theme follows the theme of the app, and a toast shows', (tester) async {
    late BuildContext page;
    final home = Builder(
      builder: (context) {
        page = context;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(materialApp(ThemeMode.dark, home));
    expect(page.mono.brightness, Brightness.dark);
    await tester.pumpWidget(materialApp(ThemeMode.light, home));
    await tester.pumpAndSettle();
    expect(page.mono.brightness, Brightness.light);
    MonoToasts.of(page).show(title: 'Changes saved');
    await tester.pumpAndSettle();
    expect(find.text('Changes saved'), findsOneWidget);
  });

  testWidgets('on a phone, a toast shows above the button of a page with Material', (tester) async {
    await tester.pumpWidget(materialApp(ThemeMode.light, materialPage(const Text('Page'), () {})));
    MonoToasts.of(tester.element(find.text('Page'))).show(title: 'Changes saved');
    await tester.pumpAndSettle();
    final button = tester.getRect(find.byType(FloatingActionButton));
    expect(tester.getRect(find.text('Changes saved')).bottom, lessThan(button.top));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('on a computer, a side sheet makes a page with Material smaller, and covers nothing', (tester) async {
    tester.view
      ..physicalSize = const Size(1280, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(materialApp(ThemeMode.light, materialPage(const Text('Page'), () {})));
    expect(tester.getSize(find.byType(Scaffold)).width, 1280);
    unawaited(
      showMonoSheet<void>(
        context: tester.element(find.text('Page')),
        title: 'Details',
        builder: (context) => const Text('Sheet'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(Scaffold)).right, lessThan(tester.getRect(find.text('Sheet')).left));
    expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  test('README.md tells the correct number of texts, and the start of their names', () {
    final readme = File('README.md').readAsStringSync();
    var count = 0;
    for (final file in Directory('lib/src/l10n/words').listSync().whereType<File>()) {
      final words = file.uri.pathSegments.last.replaceFirst('_words.dart', '').split('_');
      final start = [words.first, for (final word in words.skip(1)) word[0].toUpperCase() + word.substring(1)].join();
      final names = RegExp(r'^  String (?:get )?(\w+)', multiLine: true).allMatches(file.readAsStringSync());
      for (final name in names) {
        expect(name[1], startsWith(start));
      }
      count += names.length;
    }
    final told = int.parse(RegExp(r'The package has more than (\d+) texts').firstMatch(readme)![1]!);
    expect(count, inInclusiveRange(told + 1, told + 100));
  });

  testWidgets('the customer saves the name', (tester) async {
    await tester.pumpWidget(const MonoApp(home: NamePage()));
    await tester.enterText(find.widgetWithText(MonoTextField, 'Name'), 'Sam Rivera');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Sam Rivera'), findsOneWidget);
  });

  testWidgets('a test of an app finds each part as README.md tells it', (tester) async {
    final questions = <String>[];
    var pressed = 0;
    await tester.pumpWidget(
      MonoApp(
        home: Column(
          children: [
            const MonoTextField(label: 'Name', isRequired: true),
            const MonoTextField(label: 'Note', optional: true),
            const MonoMoneyField(label: 'Price', currency: 'EUR'),
            const MonoSelect(
              label: 'Size',
              options: [MonoSelectOption(value: 's', label: 'Small')],
            ),
            const MonoCard(
              children: [MonoCardStat(label: 'Sales', value: 'EUR 774.00', headingLevel: 2)],
            ),
            MonoIconButton(label: 'Add an item', icon: const MonoIcon(MonoIcons.plus), onPressed: () => pressed++),
            MonoCombobox<String>(
              label: 'City',
              onSearch: (query, canceled) async {
                questions.add(query);
                return const [MonoComboboxOption(value: 'lyon', label: 'Lyon')];
              },
            ),
          ],
        ),
      ),
    );
    for (final (label, name) in [('Name', 'Name, Required'), ('Note', 'Note (optional)')]) {
      expect(find.widgetWithText(MonoTextField, label), findsOneWidget);
      expect(find.bySemanticsLabel(label), findsNothing);
      expect(tester.semantics.find(find.bySemanticsLabel(RegExp('^$label'))).label, name);
    }
    await tester.enterText(find.widgetWithText(MonoMoneyField, 'Price'), '12');
    expect(find.widgetWithText(MonoSelect<String>, 'Size'), findsOneWidget);
    expect(find.text('EUR 774.00'), findsNothing);
    expect(find.textContaining('774.00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Add an item'));
    expect(pressed, 1);
    await tester.tap(find.bySemanticsLabel(RegExp('^City')));
    await tester.pumpAndSettle();
    questions.clear();
    await tester.enterText(find.byType(EditableText).last, 'Ly');
    await tester.pump(const Duration(milliseconds: 190));
    expect(questions, isEmpty);
    await tester.pump(const Duration(milliseconds: 10));
    expect(questions, ['Ly']);
    await tester.pumpAndSettle();
    expect(find.text('Lyon'), findsOneWidget);
  });

  testWidgets('a test finds the Back button of a bar and the close button of a sheet with the finders of Flutter', (
    tester,
  ) async {
    await tester.pumpWidget(const MonoApp(home: ShopPage()));
    await tester.tap(find.text('Notebook'));
    await tester.pumpAndSettle();
    await tester.tap(find.backButton());
    await tester.pumpAndSettle();
    expect(find.text('This item is in stock.'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Add an item'));
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsOneWidget);
    await tester.tap(find.closeButton());
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsNothing);
  });

  testWidgets('a test finds a row of a data table after a search, and the controls of the row', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MonoApp(
        home: SingleChildScrollView(
          child: Column(
            children: [
              MonoChip.menu(label: 'Size', value: 'Medium', onPressed: () {}),
              MonoDataTable<(int, String)>(
                label: 'Orders',
                rows: const [(1042, 'Sam Rivera'), (1043, 'Kofi Boateng')],
                rowId: (row) => '${row.$1}',
                selectable: true,
                searchable: true,
                columns: [
                  MonoDataTableColumn.text(id: 'id', header: 'Order', value: (row) => '${row.$1}'),
                  MonoDataTableColumn.text(id: 'name', header: 'Client', value: (row) => row.$2),
                ],
                rowActions: (row) => MonoDataTableRowActions(
                  items: [MonoMenuItem(label: 'Open', onSelected: () {})],
                ),
                empty: const MonoDataTableMessage(title: 'No orders'),
              ),
            ],
          ),
        ),
      ),
    );
    expect([find.text('Size: Medium').evaluate(), find.textContaining('Medium').evaluate()], [isEmpty, hasLength(1)]);
    await tester.enterText(find.byType(EditableText), 'Riv');
    await tester.pumpAndSettle();
    expect(find.text('Kofi Boateng'), findsNothing);
    expect(find.text('Sam Rivera'), findsNothing);
    expect(find.text('Sam Rivera', findRichText: true), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Select 1042'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 selected', findRichText: true), findsWidgets);
    expect(find.bySemanticsLabel('Actions for 1042'), findsOneWidget);
  });

  testWidgets('the code of README.md loads the fonts of an app', (tester) async {
    var isStarted = false;
    await tester.runAsync(() => testExecutable(() => isStarted = true));
    expect(isStarted, isTrue);
  });

  testWidgets('the button of a form shows its activity in the third frame', (tester) async {
    await tester.pumpWidget(
      MonoApp(
        home: MonoForm(
          onSubmit: (_) => Future.delayed(const Duration(seconds: 1), () => null),
          children: const [MonoTextField(label: 'Name', name: 'name')],
        ),
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Saving'), findsNothing);
    await tester.pump();
    expect(find.text('Saving'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('the translation of README.md gives German texts, and English for each other text', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('de', 'DE')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    late MonoLocalizations words;
    await tester.pumpWidget(
      buildApp(
        Builder(
          builder: (context) {
            words = MonoLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect([words.commonClose, words.comboboxCount('2', 2), words.commonBack], ['Schliessen', '2 Ergebnisse', 'Back']);
  });

  testWidgets('the card of the most used parts operates on a phone, and its menu asks before it deletes', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    var deleted = 0;
    var saved = 0;
    await tester.pumpWidget(
      MonoApp(
        home: MonoPageBody(
          child: OrderPart(onSave: () => saved++, onDelete: () => deleted++),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete the order?'), findsOneWidget);
    await tester.tap(find.widgetWithText(MonoButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
    await tester.tap(find.text('Save'));
    expect(saved, 1);
  });

  testWidgets('an app with the haptics off and a sound player gets each moment', (tester) async {
    final lines = <String?>[];
    final before = debugPrint;
    debugPrint = (text, {wrapWidth}) => lines.add(text);
    try {
      await tester.pumpWidget(
        feedbackApp(
          haptics: false,
          sound: MonoSoundLevel.alerts,
          home: Center(
            child: MonoSwitch(label: 'Wi-Fi', value: false, onChanged: (_) {}),
          ),
        ),
      );
      await tester.tap(find.byType(MonoSwitch));
      await tester.pumpAndSettle();
    } finally {
      debugPrint = before;
    }
    expect(lines, contains('switch toggle on'));
  });

  for (final (name, size) in const [('a phone', Size(390, 844)), ('a wide window', Size(1280, 800))]) {
    testWidgets('on $name, the page opens an item, and a form adds one, but not with an empty name', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MonoApp(home: ShopPage()));
      await tester.tap(find.text('Notebook'));
      await tester.pumpAndSettle();
      expect(find.text('This item is in stock.'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MonoIconButton));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MonoButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(MonoTextField), matching: find.text('Enter a name')), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'Water bottle');
      await tester.tap(find.widgetWithText(MonoButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(MonoListRow, 'Water bottle'), findsOneWidget);
      expect(find.text('Item added'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  }

  group('a form with unsaved changes asks before the user leaves it:', () {
    late MonoFormController form;
    setUp(() => form = MonoFormController());
    tearDown(() => form.dispose());

    Widget guarded(Widget Function(MonoForm form) page) => LeaveGuard(
      form: form,
      child: page(
        MonoForm(
          controller: form,
          onSubmit: (_) => null,
          children: const [MonoTextField(label: 'Name', name: 'name')],
        ),
      ),
    );

    /// Leaves with no change, then with one: the user continues to edit, then leaves. After a send, no question comes.
    Future<void> examine(WidgetTester tester, VoidCallback open, {required Future<void> Function() leave}) async {
      final question = find.text('Leave the form?');
      open();
      await tester.pumpAndSettle();
      await leave();
      await tester.pumpAndSettle();
      expect([question.evaluate(), find.byType(MonoForm).evaluate()], [isEmpty, isEmpty]);

      open();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Sam');
      await tester.pump();
      await leave();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.tap(find.text('Continue to edit'));
      await tester.pumpAndSettle();
      expect([question.evaluate(), find.text('Sam').evaluate()], [isEmpty, hasLength(1)]);
      await leave();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect([question.evaluate(), find.byType(MonoForm).evaluate()], [isEmpty, isEmpty]);

      open();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'Sam');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await leave();
      await tester.pumpAndSettle();
      expect([question.evaluate(), find.byType(MonoForm).evaluate()], [isEmpty, isEmpty]);
    }

    testWidgets('a page, with the button of the app bar and with the back button of the device', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MonoApp(navigatorKey: navigator, home: const SizedBox()));
      void open() => navigator.currentState!.push(
        MonoPageRoute<void>(
          builder: (_) => guarded(
            (form) => MonoPageBody(
              appBar: const MonoAppBar.detail(title: 'Edit the name'),
              scrolls: false,
              child: form,
            ),
          ),
        ),
      );
      await examine(tester, open, leave: () => tester.tap(find.bySemanticsLabel('Back')));
      await examine(tester, open, leave: tester.binding.handlePopRoute);
    });

    testWidgets('a sheet, with a press outside of it and with its close button', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MonoApp(navigatorKey: navigator, home: const SizedBox()));
      void open() => showMonoSheet<void>(
        context: navigator.currentContext!,
        title: 'Edit the name',
        builder: (_) => guarded((form) => form),
      );
      Future<void> close() =>
          tester.tap(find.byWidgetPredicate((widget) => widget is MonoIconButton && widget.label == 'Close'));
      tester.view.physicalSize = const Size(390, 844);
      await examine(tester, open, leave: () => tester.tapAt(const Offset(195, 60)));
      await examine(tester, open, leave: close);
      tester.view.physicalSize = const Size(1280, 800);
      await examine(tester, open, leave: close);
    });
  });

  test('the list of the components has each component one time, with a link to its file', () {
    final readme = File('README.md').readAsStringSync();
    final links = [
      for (final link in RegExp(r'\[`(\w+)`\]\(lib/src/components/([a-z_]+)/([a-z_]+)\.dart\)').allMatches(readme))
        (name: link[1]!, folder: link[2]!, file: link[3]!),
    ];
    final folders = [
      for (final folder in Directory('lib/src/components').listSync().whereType<Directory>())
        folder.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    ];
    expect(links.map((link) => link.folder), unorderedEquals(folders));
    expect(readme, contains('The package has all ${folders.length} components of the design.'));
    for (final (:name, :folder, :file) in links) {
      expect(file, folder);
      final code = [
        for (final file in Directory('lib/src/components/$folder').listSync().whereType<File>())
          file.readAsStringSync(),
      ].join();
      expect(code, matches(RegExp('(class|Future<[\\w?]+>) $name\\b')), reason: name);
    }
  });

  testWidgets('a part of an app has its own theme', (tester) async {
    late MonoTokens mono;
    await tester.pumpWidget(
      lightPart(
        Builder(
          builder: (context) {
            mono = context.mono;
            return const SizedBox();
          },
        ),
      ),
    );
    expect([mono.brightness, mono.density], [Brightness.light, MonoDensity.touch]);
  });
}
