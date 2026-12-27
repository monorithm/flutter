import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/release.dart';

/// The commands of a test use no settings of the computer, and git starts no work in the background.
const _environment = {
  'GIT_CONFIG_GLOBAL': '/dev/null',
  'GIT_CONFIG_NOSYSTEM': '1',
  'GIT_CONFIG_COUNT': '2',
  'GIT_CONFIG_KEY_0': 'gc.auto',
  'GIT_CONFIG_VALUE_0': '0',
  'GIT_CONFIG_KEY_1': 'maintenance.auto',
  'GIT_CONFIG_VALUE_1': 'false',
  'GIT_AUTHOR_NAME': 'Test',
  'GIT_AUTHOR_EMAIL': 'test@example.com',
  'GIT_COMMITTER_NAME': 'Test',
  'GIT_COMMITTER_EMAIL': 'test@example.com',
};

/// A Dart package with the name of this package and no dependency, thus an app gets it with no network.
const _pubspec = '''
name: monorithm_ui
# The version on main.
version: 0.0.0
environment:
  sdk: ^3.14.0
''';

void main() {
  group('release/version', () {
    Version? next(Version? last, List<String> subjects) => nextVersion(last, subjects.map(changeOf).nonNulls);

    test('the first version is 0.1.0', () {
      expect(next(null, ['feat: a']), const Version(0, 1, 0));
      expect(next(null, ['fix: a']), const Version(0, 1, 0));
      expect(next(null, ['feat!: a']), const Version(0, 1, 0));
      expect(next(null, ['docs: a']), isNull);
    });

    test('before 1.0.0, a breaking change changes the second number', () {
      const last = Version(0, 1, 2);
      expect(next(last, ['fix: a']), const Version(0, 1, 3));
      expect(next(last, ['perf: a']), const Version(0, 1, 3));
      expect(next(last, ['fix: a', 'feat: b']), const Version(0, 2, 0));
      expect(next(last, ['fix(b)!: a']), const Version(0, 2, 0));
      expect(next(last, ['refactor!: a']), const Version(0, 2, 0));
    });

    test('after 1.0.0, a breaking change changes the first number', () {
      const last = Version(1, 2, 3);
      expect(next(last, ['fix: a']), const Version(1, 2, 4));
      expect(next(last, ['feat: a']), const Version(1, 3, 0));
      expect(next(last, ['feat!: a', 'fix: b']), const Version(2, 0, 0));
    });

    test('other types and other subjects make no version', () {
      expect(
        next(const Version(0, 1, 0), [
          'docs: a',
          'chore(deps): a',
          'test: a',
          'refactor: a',
          'Add a component',
          'feat:a',
          'feat add a component',
        ]),
        isNull,
      );
    });
  });

  test('release/notes: the notes have groups, and the lines of one scope are '
      'together', () {
    final changes = [
      'feat(card): add the card',
      'fix: read the density of the platform',
      'feat(button)!: change the name of the size',
      'docs: tell how to start',
      'fix(menu): keep the focus',
      'feat(button): add the size xs',
      'perf(card): paint one layer',
      'fix(card): show the ring',
      'feat(card): add the counter',
    ].map(changeOf).nonNulls;
    expect(notesOf(changes), '''
### Breaking changes

- **button:** change the name of the size

### New

- **button:** add the size xs
- **card:** add the card
- **card:** add the counter

### Corrected

- read the density of the platform
- **card:** paint one layer
- **card:** show the ring
- **menu:** keep the focus
''');
  });

  test('release/pubspec: only the version of pubspec.yaml changes', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final result = withVersion(pubspec, const Version(1, 2, 3)).split('\n');
    expect(result, contains('version: 1.2.3'));
    expect(result, [for (final line in pubspec.split('\n')) line.startsWith('version: ') ? 'version: 1.2.3' : line]);
    expect(() => withVersion('name: a\n', const Version(1, 2, 3)), throwsStateError);
  });

  group('release/repository', () {
    late Directory temp;
    late Releases releases;
    late List<List<String>> ghCommands;
    late String ghNotes;
    late bool hasGitHubRelease;

    String git(List<String> args) => releases.git(args);
    String origin(List<String> args) => git(['-C', '../origin.git', ...args]);

    void commit(String subject) {
      File('${releases.root}/changes.txt')
        ..createSync()
        ..writeAsStringSync('$subject\n', mode: FileMode.append);
      git(['add', '--all']);
      git(['commit', '--quiet', '--message', subject]);
      git(['push', '--quiet', 'origin', 'main']);
    }

    /// Makes the next release with no push. Null if there is none.
    Version? release() {
      final plan = releases.plan();
      if (plan != null) releases.make(plan);
      return plan?.version;
    }

    setUp(() {
      temp = Directory.systemTemp.createTempSync('monorithm_ui_release_test_');
      ghCommands = [];
      ghNotes = '';
      hasGitHubRelease = false;
      releases = Releases(
        '${temp.path}/work',
        environment: _environment,
        gh: (args) {
          if (args[1] == 'view') {
            return ProcessResult(0, hasGitHubRelease ? 0 : 1, '', '');
          }
          ghCommands.add(args);
          ghNotes = File(args.last).readAsStringSync();
          hasGitHubRelease = true;
          return ProcessResult(0, 0, '', '');
        },
      );
      Directory(releases.root).createSync();
      git(['init', '--quiet', '--initial-branch=main']);
      git(['init', '--quiet', '--bare', '--initial-branch=main', '../origin.git']);
      git(['remote', 'add', 'origin', '../origin.git']);
      File('${releases.root}/pubspec.yaml').writeAsStringSync(_pubspec);
      File('${releases.root}/CHANGELOG.md').writeAsStringSync('## 0.0.0\n');
      commit('chore: start');
    });

    tearDown(() => temp.deleteSync(recursive: true));

    test('feat: the release commit is a child of main, and main does not '
        'change', () {
      commit('feat(button): add the button');
      final main = git(['rev-parse', 'main']);

      expect(release(), const Version(0, 1, 0));

      expect(git(['rev-parse', 'v0.1.0^']), main);
      expect(git(['rev-parse', 'main']), main);
      expect(git(['status', '--porcelain']), isEmpty);
      expect(git(['log', '-1', '--format=%s|%an', 'v0.1.0']), 'release 0.1.0|github-actions[bot]');
      expect(git(['diff', '--name-only', 'main', 'v0.1.0']), 'CHANGELOG.md\npubspec.yaml');
      expect('${git(['show', 'v0.1.0:pubspec.yaml'])}\n', _pubspec.replaceFirst('version: 0.0.0', 'version: 0.1.0'));
      expect(git(['show', 'v0.1.0:CHANGELOG.md']), '## 0.1.0\n\n### New\n\n- **button:** add the button');
    });

    test('left out: a commit of the list makes no version and has no line', () {
      commit('feat: add the skeleton');
      final skeleton = git(['rev-parse', 'HEAD']);
      final others = Releases(releases.root, environment: releases.environment, leftOut: {skeleton});
      expect(releases.plan()?.version, const Version(0, 1, 0));
      expect(others.plan(), isNull);
      commit('feat(card): add the card');
      expect(others.plan()?.notes, '### New\n\n- **card:** add the card\n');
      expect(leftOut, everyElement(matches(RegExp(r'^[0-9a-f]{40}$'))), reason: 'A short id finds no commit');
    });

    test('new subjects: a commit of the list has the new text in the notes, also if its first subject has no line', () {
      commit('feat: take the tokens of the first version');
      final tokens = git(['rev-parse', 'HEAD']);
      commit('refactor: the sounds start from the components');
      final sounds = git(['rev-parse', 'HEAD']);
      final others = Releases(
        releases.root,
        environment: releases.environment,
        newSubjects: {tokens: 'feat: add the tokens', sounds: 'feat: add the sounds'},
      );
      expect(others.plan()?.notes, '### New\n\n- add the tokens\n- add the sounds\n');
      expect(newSubjects.keys, everyElement(matches(RegExp(r'^[0-9a-f]{40}$'))), reason: 'A short id finds no commit');
      expect(newSubjects.values.map(changeOf), everyElement(isNotNull), reason: 'The subject needs a type');
      expect(newSubjects.keys.toSet().intersection(leftOut), isEmpty, reason: 'A commit is in one of the two lists');
    });

    test('docs only: there is no version and no tag', () {
      commit('docs: tell how to start');
      expect(release(), isNull);
      expect(git(['tag']), isEmpty);

      commit('feat: add a part');
      expect(release(), const Version(0, 1, 0));
      expect(release(), isNull);
      commit('docs: correct a word');
      expect(release(), isNull);
      expect(git(['tag']), 'v0.1.0');
    });

    test('two releases: the second one starts after the first one, and its '
        'changelog has the two versions', () {
      commit('feat(button): add the button');
      release();
      commit('fix(button): keep the focus');
      commit('feat(card)!: change the name of the ratio');
      expect(release(), const Version(0, 2, 0));
      commit('fix: read the density');
      expect(release(), const Version(0, 2, 1));
      expect(git(['show', 'v0.2.1:CHANGELOG.md']), '''
## 0.2.1

### Corrected

- read the density

## 0.2.0

### Breaking changes

- **card:** change the name of the ratio

### Corrected

- **button:** keep the focus

## 0.1.0

### New

- **button:** add the button''');
    });

    test('the last release is the highest version, not the last text', () {
      for (final tag in ['v0.9.0', 'v0.10.0', 'v0.10.1-beta', 'vault']) {
        git(['tag', tag]);
      }
      expect(releases.last, const Version(0, 10, 0));
    });

    test('push: origin gets only the tag, and GitHub gets the notes of this '
        'version', () {
      commit('feat: add a part');
      release();
      commit('fix(card): show the ring');
      release();
      final main = git(['rev-parse', 'main']);

      releases.push();

      expect(origin(['tag']), 'v0.1.1');
      expect(origin(['rev-parse', 'v0.1.1']), git(['rev-parse', 'v0.1.1']));
      expect(origin(['rev-parse', 'main']), main);
      expect(origin(['branch', '--format=%(refname:short)']), 'main');
      expect(ghCommands.single.take(6), ['release', 'create', 'v0.1.1', '--verify-tag', '--title', 'v0.1.1']);
      expect(ghNotes, '### Corrected\n\n- **card:** show the ring\n');

      // The same command again changes nothing.
      releases.push();
      expect(ghCommands, hasLength(1));

      // The tag is there, but the GitHub release is not: the command completes the release.
      hasGitHubRelease = false;
      releases.push();
      expect(ghCommands, hasLength(2));
    });

    test('push: a commit that is not on main of origin stays private', () {
      git(['switch', '--quiet', '--create', 'next']);
      File('${releases.root}/private.txt').writeAsStringSync('private\n');
      git(['add', '--all']);
      git(['commit', '--quiet', '--message', 'feat: add a private part']);
      release();
      expect(releases.push, throwsStateError);
      expect(origin(['tag']), isEmpty);
      expect(ghCommands, isEmpty);
    });

    test('a release does not start from a commit before the last release', () {
      commit('feat: add a part');
      commit('fix: correct the part');
      release();
      git(['switch', '--quiet', '--detach', 'main~1']);
      expect(releases.plan, throwsStateError);
    });

    test('app: an app gets the newest version of its range with tag_pattern', () {
      commit('feat: add a part');
      release();
      releases.push();
      commit('fix: correct the part');
      release();
      releases.push();
      commit('feat!: change the part');
      release();
      releases.push();

      final app = Directory('${temp.path}/app')..createSync();
      File('${app.path}/pubspec.yaml').writeAsStringSync('''
name: app
environment:
  sdk: ^3.14.0
dependencies:
  monorithm_ui:
    git:
      url: ${temp.path}/origin.git
      tag_pattern: v{{version}}
    version: ^0.1.0
''');
      final result = Process.runSync(
        'dart',
        ['pub', 'get', '--offline'],
        workingDirectory: app.path,
        environment: {..._environment, 'PUB_CACHE': '${temp.path}/cache'},
      );
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      final lock = File('${app.path}/pubspec.lock').readAsStringSync();
      expect(lock, contains('version: "0.1.1"'));
      expect(lock, contains(git(['rev-parse', 'v0.1.1'])));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
