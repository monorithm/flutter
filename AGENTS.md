# Rules for agents in this repository

- This repository is the Flutter package of the Monorithm Experience Language, `monorithm_ui`. It is greenfield. Do not copy files or history from an archived repository.
- Write all text in ASD-STE100 Simplified Technical English. Use only ASCII characters. Write each other character as an escape, for example `\u2212`.
- The work is on the board [Monorithm Experience Language](https://github.com/orgs/monorithm/projects/3). Before you start, find the issue of the work, or make one. Write `Closes #<number>` in the text of the pull request. `CONTRIBUTING.md` of `monorithm/design` tells the lifecycle.
- The repository is public. Do not add these items:
  - A private name
  - The ID of a decision or of a private process
  - The name of a canvas board

## The design

- The values come from the design: the submodule `design/` at the commit of one tag of `monorithm/design`. Do not type a value of the design into a widget. Get the tokens with `context.mono`.
- Do not edit the files of `design/`. Change the design source in `monorithm/design`.
- A component emits a moment of the design. It never starts a haptic or a sound directly.

## The generated files

Do not edit these files. Change their source, then start the tool again. CI fails if a file differs from the output of its tool.

| Files | Source | Tool |
| --- | --- | --- |
| Each `*.g.dart` in `lib/` and `test/` | `design/` | `dart run tool/emit.dart` |
| `lib/*.dart` and `example/lib/pages.g.dart` | The folders `lib/src/components/` and `example/lib/pages/`, and the lists in the tool | `dart run tool/exports.dart` |

## The source

- Import only `package:flutter/widgets.dart` and lower layers of Flutter. Do not import `material.dart`, `cupertino.dart`, or `flutter_localizations`.
- In `lib/`, use relative imports. In a test, import `package:monorithm_ui/...`.
- Put a part that more than one component uses in `lib/src/base/`. Look there before you write a new part.
- Put each component in one folder, with snake_case file names. The file `lib/src/components/<name>/<name>.dart` is the public API of the component. The other files of the folder are private.
- Put each text that the package writes in `lib/src/l10n/`. Put the root of the app, the page route, and the window in `lib/src/app/`.
- Use a start side and an end side. A left side is wrong in a language from right to left.
- To measure a text with a `TextPainter`, take its style from `shownStyleOf`. It has the options of the user, for example bold text and more space between the letters.
- `test/tool/source_test.dart` finds these errors in `lib/`: a wrong import, a typed value of the design, a left or a right side, and a measured text without the options of the user. If a place has a good reason, write it at the end of the line: `// ignore-rule: <reason>`.
- Write a documentation comment for each public name.
- Give each component a page in the example app: `example/lib/pages/<name>.dart`.
- To add a Flutter project, use `flutter create`, then edit the files. Do not write the project files by hand.

## The tests

- Each MUST clause and each NEVER clause of a contract has a test. The test fails if the component breaks the clause. `dart run tool/clauses.dart <name>` shows the clauses with no test.
- Each test of a component starts its name with the id of a clause of the contract, for example `button/press`.

## The commits

- The subject of a commit is a line of the public changelog. Write it for a person who uses the package: `feat(button): add the button`, `fix(menu): keep the focus after a selection`.
- The scope is the name of the component. A change with no component has no scope.
- `feat`, `fix`, and `perf` make a version. Each other type, for example `docs` or `test`, makes no version and no line.
- A change that breaks an app has a `!`: `feat(card)!: change the name of the ratio`.
- Do not change the version in `pubspec.yaml`. On `main` it is always 0.0.0. The workflow Release makes the versions (`tool/release.dart`).
