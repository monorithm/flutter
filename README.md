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
    version: ^0.1.0
```

2. Get the package: `flutter pub get`.

Flutter 3.50.3 or a newer version is necessary.

Before version 1.0.0, a new second number can bring a change that breaks an app. Thus `^0.1.0` gets only the versions that start with 0.1. The command `flutter pub outdated` shows the newer versions. The command `flutter pub upgrade --major-versions` changes the app to the newest version.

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
- An app with a different root, for example `MaterialApp`, puts a `MonoRoot` in the `builder` of that root.

The colors and the other tokens come only from the design: an app cannot set its own accent color. The settings of the device apply: the dark or the light theme, more contrast, and reduced motion. The density is touch on Android and iOS, and pointer on a computer. To set a value for the full app, give it to `MonoApp`. To set a value for a part of the app, put a `MonoTheme` above that part. A `MonoTheme` keeps each value that it does not set:

```dart
MonoTheme(
  brightness: Brightness.light,
  child: MonoTheme(density: MonoDensity.touch, child: part),
)
```

The tokens are in groups, for example `color`, `size`, `radius`, and `space`. A group is the first part of the token path: `size.control-md` is `mono.size.controlMd`. In the group `color`, the colors of the roles have no prefix: `color.role.surface` is `mono.color.surface`. A name that starts with a digit gets the prefix `x`: `space.4` is `mono.space.x4`.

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

## See the parts of the package

The folder `example/` has an app with one page for each part. Its [README](example/README.md) tells how to start it.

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

The name of each test of a component starts with the id of a rule of its contract, for example `switch/keyboard`.

## The versions

On `main`, the version in `pubspec.yaml` is always 0.0.0. The workflow Release makes a version from the subjects of the commits, and a person starts it. The tag `v<version>` points to a commit with the real version and the full `CHANGELOG.md`. This commit is not on `main`. The header of `tool/release.dart` gives the rules.

## License

Copyright 2026 Harnicode. The Apache License, Version 2.0 applies to this repository (`LICENSE`), but not to the fonts in `lib/fonts/`. Harnicode is the owner of the name Monorithm, the Monorithm icon, and the related branding (`NOTICE`).
