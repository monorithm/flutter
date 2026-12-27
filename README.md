# monorithm_ui

The Flutter package of the Monorithm Experience Language. It gives the components of the design as Flutter widgets, with the tokens and the icons of the design.

The package uses only the widgets layer of Flutter. It does not use Material or Cupertino.

## Get the package

The package is not on pub.dev. Each version is a tag of this repository. The page of the [releases](https://github.com/monorithm/flutter/releases) shows the versions and the changes of each one.

1. Add the package to the `pubspec.yaml` of the app. Use the newest version of the releases:

```yaml
dependencies:
  monorithm_ui:
    git:
      url: https://github.com/monorithm/flutter.git
      tag_pattern: v{{version}}
    version: ^0.2.0
```

2. Get the package: `flutter pub get`.

Flutter 3.50.3 or a newer version is necessary.

Before version 1.0.0, a new second number can bring a change that breaks an app. Thus `^0.2.0` gets only the versions that start with 0.2. The command `flutter pub outdated` shows the newer versions. The command `flutter pub upgrade --major-versions` changes the app to the newest version.

## Start an app

`MonoApp` is the root of an app. `context.mono` gives the tokens to a widget:

```dart
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

void main() => runApp(const MonoApp(title: 'Example', home: HomePage()));

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Center(
      child: Container(
        height: mono.size.controlMd,
        padding: EdgeInsets.symmetric(horizontal: mono.space.x4),
        decoration: BoxDecoration(
          color: mono.color.surface,
          borderRadius: BorderRadius.circular(mono.radius.md),
        ),
        child: const MonoIcon(MonoIcons.search),
      ),
    );
  }
}
```

- An app with a router uses `MonoApp.router`.
- An app with a different root, for example `MaterialApp`, puts a `MonoRoot` in the `builder` of that root, and gives it the brightness of its own theme:

```dart
MaterialApp(
  theme: ThemeData.light(),
  darkTheme: ThemeData.dark(),
  themeMode: themeMode,
  builder: (context, child) => MonoRoot(brightness: Theme.of(context).brightness, child: child!),
  home: home,
)
```

With no `brightness`, a `MonoRoot` follows the setting of the device, and not the `themeMode` of the `MaterialApp`. The components also show with no `MonoRoot`. But the toasts, the tooltips, the haptics, the sounds, and the messages for a screen reader need it.

The colors and the other tokens come only from the design: an app cannot set its own accent color. The settings of the device apply: the dark or the light theme, more contrast, and reduced motion. The density is touch on Android and iOS, and pointer on a computer. To set a value for the full app, give it to `MonoApp`. To set a value for a part of the app, put a `MonoTheme` above that part. A `MonoTheme` keeps each value that it does not set:

```dart
MonoTheme(
  brightness: Brightness.light,
  child: MonoTheme(density: MonoDensity.touch, child: part),
)
```

The tokens are in groups, for example `color`, `size`, `radius`, and `space`. A group is the first part of the token path: `size.control-md` is `mono.size.controlMd`. In the group `color`, the colors of the roles have no prefix: `color.role.surface` is `mono.color.surface`. A name that starts with a digit gets the prefix `x`: `space.4` is `mono.space.x4`.

## Make a page

`MonoPageBody` is a page that scrolls, with its app bar. This page has a list. A press on an item opens its page. The button in the app bar opens a sheet with a form, and a toast tells the result:

```dart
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
```

The property `isRequired` of a field adds no check: only a screen reader tells that the field is necessary. The `validator` stops the form and gives the text of the error. Use the two together. `MonoValidators.notEmpty` operates for each type of field.

The form knows only the fields of this package. Put a field that you draw, or a field of a different package, for example a `TextFormField`, into a `MonoFormField`: the form then examines it, sends its value, and resets it, the same as each other field.

## An app with more than one area

An app with more than one area, for example Home, Orders, and Account, puts its pages into a `MonoAppShell`. The shell shows a tab bar on a phone, a rail on a tablet, and a sidebar on a computer. Each area keeps its state, its scroll position, and its detail pages:

```dart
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
```

The shell and the page share the bars and the title. Thus the title shows one time in each window:

| Part | On a phone | From 768 px |
| --- | --- | --- |
| `phoneHeaderBuilder` | The app bar of the area, with its title | Does not show |
| `header` | Does not show | The app bar above the full window. The toggle of the sidebar shows from 1024 px |
| `MonoPageBody.head` | Its text and its actions. The app bar has the title | The title, the text, and the actions |
| `MonoPageBody.appBar` of a detail page | The bar with Back. It covers the tab bar and moves with the page | The bar with Back, above the content |

Do not give an `appBar` to the first page of an area: the shell has the bar. Only a detail page has a bar of its own.

With a router, for example a `Navigator` with pages, use `MonoAppShell.router`. The router opens the detail page, and you tell the shell with `detail`. While `detail` is true, set `phoneHeader` to null, else a phone shows two bars. If the breadcrumb of the `header` also has a level for the detail page, give the page a `head` with the same title as this last level: from 768 px, the page then shows no second bar. With a different last level, the bar with Back shows.

## The most used parts

This card shows the first lines of the parts that most apps use. The comment of each class tells the rest, thus your editor shows it:

```dart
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
```

The names of the parameters are the same in all components:

| Name | Meaning |
| --- | --- |
| `label` | The name of a control. A screen reader reads it, also when only an icon shows |
| `title` and `text` | The heading and the sentence of a message, a row, or a page. A dialog and an option have a `description` |
| `help` and `error` | The text below a field. The app writes each error |
| `value` and `onChanged` | With `value`, the app keeps the value and builds the component again. With `initialValue`, or with no value, the component keeps it |
| `isRequired` | A screen reader tells that the field is necessary. It adds no check: give the field a `validator` |
| `start` and `end` | The place before and after the content. In a language that a person reads from right to left, the two change their sides |
| `actions` | The buttons at the end side of a header |
| `variant`, `size`, and `tone` | The look. No component has a parameter for a color |

## Use it together with Material

An app can use widgets of Material and components of this package on the same page, for example when it changes to the design step by step. `MonoRoot` goes into the `builder` of the `MaterialApp`, as in [Start an app](#start-an-app). Then two widgets keep the page free:

```dart
MonoSideSheetSpace(
  child: Scaffold(
    body: body,
    floatingActionButton: MonoToastSpace(
      child: FloatingActionButton(onPressed: onAdd, child: const Icon(Icons.add)),
    ),
  ),
)
```

These parts have the same work as the widgets of Material that you know:

| Material | This package |
| --- | --- |
| `Scaffold` with an `AppBar` | `MonoPageBody` with a `MonoAppBar` |
| `NavigationBar`, `NavigationRail`, `NavigationDrawer` | `MonoAppShell`: the width of the window selects one of the three |
| `showDialog` with an `AlertDialog` | `showMonoDialog` |
| `showModalBottomSheet` | `showMonoSheet` |
| `SnackBar` | `MonoToasts.of(context).show(...)` |
| `ListTile` | `MonoListRow` in a `MonoList` |
| `MenuAnchor`, `PopupMenuButton` | `MonoMenu` |
| `DropdownMenu` | `MonoSelect`, or `MonoCombobox` with a search |
| `Form` with `TextFormField` | `MonoForm` with `MonoTextField` |
| `showDatePicker`, `showDateRangePicker` | `MonoDatePicker`, `MonoDateRangePicker` |
| `FilterChip`, `InputChip` | `MonoChip` |
| `PaginatedDataTable` | `MonoDataTable` |

- **Sheets:** on a computer, `showMonoSheet` opens the sheet at the end side of the window. `MonoSideSheetSpace` makes the page smaller while the sheet is open. A page of a `MonoPageRoute` does this without the widget.
- **Toasts:** `MonoToastSpace` keeps the toasts above a control at the bottom edge.
- **Pages:** `MonoPageRoute` gives a page the motion of the design. For named routes, make it in `onGenerateRoute` with `MonoPageRoute<void>(settings: settings, builder: ...)`. `Navigator.pop` closes a page of a `MonoPageRoute` or a `MonoPage` together with a popover, a menu, or a select that is open on it. On a `MaterialPageRoute`, a pop with no result closes only the open part: close this part before the page.
- **Widgets of Material on a page of this package:** the page has no `Material`. Put a `Material` with `type: MaterialType.transparency` around a widget that needs one, for example a `TextFormField`.
- **Forms:** `MonoFormField.raw` puts a field of Material, or of a different package, into a `MonoForm`.
- **Fonts:** the components use the fonts of the design, and not the font of the `ThemeData`. To use Inter in all widgets, [add the fonts](#add-the-fonts) and give `fontFamily: 'Inter'` to the `ThemeData`.

## Ask before the user leaves a form

`MonoFormController.isChanged` is true while a form has unsaved changes. This widget then asks a question before the page closes, for each way back: the button in the app bar, the back gesture, and the back button of the device:

```dart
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
```

Put it around the page, and give the same controller to the `LeaveGuard` and to the `MonoForm`. For a form in a sheet, put it into the `builder` of `showMonoSheet`: it then asks before the sheet closes.

## The libraries of the package

| Library | Contents |
| --- | --- |
| `monorithm_ui.dart` | The theme, the tokens, the root of an app, and each component that is not in a different library |
| `icons.dart` | The icons of the design, for example `MonoIcons.search`. An app gets only the drawings of the icons that it uses |
| `charts.dart` | The chart: `MonoChart`, `MonoChartShare`, and `MonoChartSparkline` |
| `rich_text.dart` | The rich text editor and the long text |
| `media.dart` | The audio, the video, the photos, and the documents, for example `MonoGallery` |

Import each library with the name of the package, for example `import 'package:monorithm_ui/charts.dart';`. The package does not play a media file and does not record a sound. For these components, the app connects a package of its choice.

## The size in an app

An app gets only the components, the icons, and the data that it uses. In a release build for the web, compressed with gzip, `MonoApp` with one button adds 73 KB to a Flutter app, and a page that also has a form, a text field, a select, a sheet, and a toast adds 268 KB. A component with much data or many parts adds more to that page: the date picker 60 KB, the chart 71 KB, the rich text editor 73 KB, the locale picker 85 KB, the phone field 100 KB, and the address field, which contains a phone field, 123 KB.

## Translate the texts

The package has some texts of its own, for example the name of a close button for a screen reader. They are in English until the app gives a translation. To translate them, extend `MonoLocalizations` and give your class to the app with a delegate:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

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
```

The package has more than 450 texts, but an app needs only the texts of the components that it uses. The name of each text starts with the name of its component, for example `comboboxCount`. The texts that more than one component uses start with `common`. The comment of each text shows its meaning and its English words, thus you see them in the editor. The folder [`lib/src/l10n/words/`](lib/src/l10n/words) has one file for each component.

A text that you do not translate stays in English, and no message tells it. A screen reader then reads two languages. Thus translate all the texts of a component that the app uses, and the texts that start with `common`. A component can have a different component in it: a date picker on a phone also uses the texts of the sheet. To see all the texts, write `implements` in place of `extends` for a short time. The analyzer then lists each text that has no translation.

The names of the countries in a `MonoPhoneField` and in a `MonoAddressField` are also English. Give the names in `phoneFieldCountryName`. With the parameter `countries`, a `MonoPhoneField` shows only the countries that the app needs.

In a language that a person reads from right to left, the layout, the icons, and the swipes change their side. The app does nothing for it: `Locale('ar')` in `supportedLocales` is sufficient.

The numbers, the dates, and the amounts of money have the format of the locale. For a different format, extend `MonoIntlFormats` and put a `MonoFormatsScope` above the app.

## Turn on the haptics and the sounds

A component tells the app each of its moments, for example a new state of a switch, or an error. `MonoApp` then starts the haptic and the sound that the design gives to this moment:

```dart
MonoApp(
  haptics: haptics,
  sound: sound,
  soundPlayer: player,
  onMoment: (event) => debugPrint('$event'),
  home: home,
)
```

| Parameter | Effect |
| --- | --- |
| `haptics` | The haptics of a phone and of a tablet. They are on when the app gives no value. `false` is the choice of a user for no haptics |
| `soundPlayer` | The player of the short sounds. The package makes the sounds, but it cannot play them. Thus the app gives a `MonoSoundPlayer`, which uses the audio package of the app. With no player, there is no sound |
| `sound` | The sounds that the user wants: `MonoSoundLevel.off`, `alerts` (the results, the calls, and the new notifications), or `all` (also the short sounds of the controls). An app that gives no value has `alerts` |
| `isRecording` | `true` while the app records or has a call. Then no haptic and no sound starts |
| `onMoment` | Gets each moment, for example to count it. The haptics and the sounds do not need it |

The file `example/lib/media/gallery_sounds.dart` is the sound player of the example app for iOS and Android, and its page "Haptics and sound" plays each moment.

`MonoRoot` has the same parameters. The settings of the device always win: an app cannot start a haptic that the user turned off in the system.

An Android app needs one permission for the haptics. The system does not ask the user for it. Without it, some phones play no haptic. Add it to `android/app/src/main/AndroidManifest.xml`, before `<application`:

```xml
<uses-permission android:name="android.permission.VIBRATE" />
```

## Test an app

This page has a form with one field:

```dart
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
```

A test finds a button by its text, and a field by its type and its label:

```dart
testWidgets('the customer saves the name', (tester) async {
  await tester.pumpWidget(const MonoApp(home: NamePage()));
  await tester.enterText(find.widgetWithText(MonoTextField, 'Name'), 'Sam Rivera');
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
  expect(find.text('Hello, Sam Rivera'), findsOneWidget);
});
```

- The type and the label find each field, also a necessary or an optional field. A field for a type of value needs this type: `find.widgetWithText(MonoSelect<String>, 'Size')`.
- For a screen reader, the label of a necessary field also has the word "Required", and the label of an optional field has "(optional)". After a form with an error, the summary has the labels again. Thus `find.bySemanticsLabel` is not the first choice for a field.
- A tab, a destination, an option, and a step also have their text: `find.text('Orders')`.
- An icon button has its name only for a screen reader: `find.bySemanticsLabel('Add an item')`. For the Back button of an app bar and the close button of a sheet, use `find.backButton()` and `find.closeButton()`.
- Some texts have marks for the direction of the text, and you do not see them. Examples are an amount of money, the value of a stat card or of a row, and a chip with a value. Look for a part of the text: `find.textContaining('774.00')`.
- After a search in a data table, the letters that the search found have a different style: `find.text('Sam Rivera', findRichText: true)`.
- In a data table, the checkbox and the menu of a row have the name of the row, but only for a screen reader: `find.bySemanticsLabel('Select 1042')` and `find.bySemanticsLabel('Actions for 1042')`.
- `pumpAndSettle` does not come to an end while a spinner turns. For a component that loads, use `pump` with a time. The button of a form shows its activity in the third frame after the press.
- A combobox with `onSearch` starts the search 200 ms after the last letter: `await tester.pump(const Duration(milliseconds: 200))`.

The font of the tests has a square for each letter. A text is then wider than on a device, and some actions can go into a menu. To load the fonts of the app, add this file as `test/flutter_test_config.dart`:

```dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
```

## Prepare Android for the back gesture

On Android, the page follows the finger during the back gesture. On Android 13, 14, and 15, the system does this only for an app that asks for it. Add this line to the element `application` in `android/app/src/main/AndroidManifest.xml`:

```xml
android:enableOnBackInvokedCallback="true"
```

From Android 16, the line is not necessary for an app with the target SDK 36 or higher. On Android 13 and 14, the motion shows only with the developer option for predictive back animations. With no line, Back operates, but the page does not follow the finger.

## Add the fonts

The design uses Inter for text and JetBrains Mono for code. The package has the files of the two fonts, but it does not declare them. Thus an app that uses different fonts does not become larger. If an app does not declare the fonts, the font of the system applies.

To use the fonts, add these lines to the `pubspec.yaml` of the app. The four files have a size of 2.2 MB:

```yaml
flutter:
  fonts:
    - family: Inter
      fonts:
        - asset: packages/monorithm_ui/fonts/Inter.ttf
        - asset: packages/monorithm_ui/fonts/Inter-Italic.ttf
          style: italic
    - family: JetBrains Mono
      fonts:
        - asset: packages/monorithm_ui/fonts/JetBrainsMono.ttf
        - asset: packages/monorithm_ui/fonts/JetBrainsMono-Italic.ttf
          style: italic
```

Each file has all weights. The license of the fonts is the SIL Open Font License 1.1. The license page of an app shows its text.

## The components

The package has all 67 components of the design. The folder `example/` has an app with one page for each component. Its [README](example/README.md) tells how to start it.

| Group | Components |
| --- | --- |
| Actions | [`MonoActionBar`](lib/src/components/action_bar/action_bar.dart), [`MonoButton`](lib/src/components/button/button.dart), [`MonoChip`](lib/src/components/chip/chip.dart), [`MonoIconButton`](lib/src/components/icon_button/icon_button.dart), [`MonoMenu`](lib/src/components/menu/menu.dart) |
| Fields and options | [`MonoAddressField`](lib/src/components/address_field/address_field.dart), [`MonoCheckbox`](lib/src/components/checkbox/checkbox.dart), [`MonoCodeEntry`](lib/src/components/code_entry/code_entry.dart), [`MonoCombobox`](lib/src/components/combobox/combobox.dart), [`MonoComposer`](lib/src/components/composer/composer.dart), [`MonoDatePicker`](lib/src/components/date_picker/date_picker.dart), [`MonoDateRangePicker`](lib/src/components/date_range_picker/date_range_picker.dart), [`MonoForm`](lib/src/components/form/form.dart), [`MonoLocalePicker`](lib/src/components/locale_picker/locale_picker.dart), [`MonoMultiCombobox`](lib/src/components/multi_combobox/multi_combobox.dart), [`MonoOptionGroup`](lib/src/components/option_group/option_group.dart), [`MonoPhoneField`](lib/src/components/phone_field/phone_field.dart), [`MonoRadioGroup`](lib/src/components/radio_group/radio_group.dart), [`MonoRichTextEditor`](lib/src/components/rich_text_editor/rich_text_editor.dart), [`MonoSegmentedControl`](lib/src/components/segmented_control/segmented_control.dart), [`MonoSelect`](lib/src/components/select/select.dart), [`MonoSlider`](lib/src/components/slider/slider.dart), [`MonoStepper`](lib/src/components/stepper/stepper.dart), [`MonoSwitch`](lib/src/components/switch/switch.dart), [`MonoTextField`](lib/src/components/text_field/text_field.dart) |
| Navigation | [`MonoAppBar`](lib/src/components/app_bar/app_bar.dart), [`MonoAppShell`](lib/src/components/app_shell/app_shell.dart), [`MonoBreadcrumb`](lib/src/components/breadcrumb/breadcrumb.dart), [`MonoNavigationRail`](lib/src/components/navigation_rail/navigation_rail.dart), [`MonoPagination`](lib/src/components/pagination/pagination.dart), [`MonoSidebar`](lib/src/components/sidebar/sidebar.dart), [`MonoSteps`](lib/src/components/steps/steps.dart), [`MonoTabBar`](lib/src/components/tab_bar/tab_bar.dart), [`MonoTabs`](lib/src/components/tabs/tabs.dart) |
| Surfaces above the page | [`showMonoSheet`](lib/src/components/bottom_sheet/bottom_sheet.dart), [`MonoCommandMenu`](lib/src/components/command_menu/command_menu.dart), [`showMonoDialog`](lib/src/components/dialog/dialog.dart), [`MonoNotificationList`](lib/src/components/notification_list/notification_list.dart), [`MonoPopover`](lib/src/components/popover/popover.dart), [`MonoTooltip`](lib/src/components/tooltip/tooltip.dart) |
| Results and progress | [`MonoAlert`](lib/src/components/alert/alert.dart), [`MonoProgressBar`](lib/src/components/progress/progress.dart), [`MonoToasts`](lib/src/components/toast/toast.dart) |
| Contents | [`MonoAccordion`](lib/src/components/accordion/accordion.dart), [`MonoAvatar`](lib/src/components/avatar/avatar.dart), [`MonoBadge`](lib/src/components/badge/badge.dart), [`MonoCard`](lib/src/components/card/card.dart), [`MonoChart`](lib/src/components/chart/chart.dart), [`MonoDataTable`](lib/src/components/data_table/data_table.dart), [`MonoDeadlineNotice`](lib/src/components/deadline_notice/deadline_notice.dart), [`MonoEmptyState`](lib/src/components/empty_state/empty_state.dart), [`MonoIdentityLine`](lib/src/components/identity_line/identity_line.dart), [`MonoKeyValueList`](lib/src/components/key_value_list/key_value_list.dart), [`MonoListRow`](lib/src/components/list_row/list_row.dart), [`MonoMeter`](lib/src/components/meter/meter.dart), [`MonoProse`](lib/src/components/prose/prose.dart), [`MonoText`](lib/src/components/text/text.dart), [`MonoTimeline`](lib/src/components/timeline/timeline.dart) |
| Media | [`MonoAudioPlayer`](lib/src/components/audio_player/audio_player.dart), [`MonoAudioRecorder`](lib/src/components/audio_recorder/audio_recorder.dart), [`MonoDocumentRow`](lib/src/components/document_row/document_row.dart), [`showMonoDocumentViewer`](lib/src/components/document_viewer/document_viewer.dart), [`MonoFeedVideo`](lib/src/components/feed_video/feed_video.dart), [`MonoFileUpload`](lib/src/components/file_upload/file_upload.dart), [`MonoGallery`](lib/src/components/gallery/gallery.dart), [`MonoImageFrame`](lib/src/components/image_frame/image_frame.dart), [`MonoVideoPlayer`](lib/src/components/video_player/video_player.dart) |

## How the package gets the design

The design source is the git submodule `design/`. It is `github.com/monorithm/design` at the commit of one tag. The emitter reads `design/ir/<version>/`. The version is the version in `design/package.json`.

| Step | Command |
| --- | --- |
| Get the design | `git submodule update --init` |
| Change the version | `git -C design fetch --tags`, then `git -C design checkout v<version>`, then `git add design` |
| Write the generated files | `dart run tool/emit.dart` |

Do not edit a generated file (`*.g.dart`). Change the design source in `monorithm/design`, tag a version, then change the version here and start the emitter again.

## The layout of the source

| Path | Contents |
| --- | --- |
| `lib/*.dart` | The libraries of the package. `tool/exports.dart` writes them |
| `lib/fonts/` | The fonts and their licenses |
| `lib/src/app/` | The root of an app, the page route, and the window |
| `lib/src/base/` | The parts that more than one component uses |
| `lib/src/components/<name>/` | One component. The file `<name>.dart` is its public API |
| `lib/src/feedback/` | The moments of the design, for haptics and sounds |
| `lib/src/icons/` | The icons |
| `lib/src/l10n/` | The texts of the package and the rules of each script |
| `lib/src/theme/` | The widget `MonoTheme` and the extension `context.mono` |
| `lib/src/tokens/` | The tokens |
| `tool/` | The tools of this repository |
| `test/` | The tests |
| `example/` | The example app |
| `design/` | The submodule of the design source |

## The checks

CI does these checks on each pull request and on each push to `main`:

| Check | Command |
| --- | --- |
| The generated files match the design | `dart run tool/emit.dart --check` |
| The libraries match the folders | `dart run tool/exports.dart --check` |
| The format | `dart format`, for all files that are not generated |
| The analysis of the package and of the example app | `flutter analyze` |
| The tests | `flutter test`, also in `example/` |
| The package archive | `flutter pub publish --dry-run`. A dry run does not upload the package |
| The lowest version of Flutter in `pubspec.yaml` | `flutter analyze lib test` and `flutter test`, with this version |

The name of each test of a component starts with the id of a rule of its contract, for example `switch/keyboard`.

## The versions

On `main`, the version in `pubspec.yaml` is always 0.0.0. The workflow Release makes a version from the subjects of the commits, and a person starts it. The tag `v<version>` points to a commit with the real version and the full `CHANGELOG.md`. This commit is not on `main`. The header of `tool/release.dart` gives the rules.

## License

Copyright 2026 Harnicode. The Apache License, Version 2.0 applies to this repository (`LICENSE`), but not to the fonts in `lib/fonts/`. Harnicode is the owner of the name Monorithm, the Monorithm icon, and the related branding (`NOTICE`).
