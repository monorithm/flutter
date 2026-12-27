// The release tool of monorithm_ui. On main, the version in pubspec.yaml is always 0.0.0. A release is one commit that is
// not on main: a child of a commit of main, with the real version in pubspec.yaml and the full CHANGELOG.md. Only the
// tag v<version> points to it. An app finds the versions of the package with these tags.
//
//   dart tool/release.dart --dry-run   print the version and the notes, and change nothing
//   dart tool/release.dart --local     make the release commit and its tag, with no push and no GitHub release
//   dart tool/release.dart --push      push the last tag and make its GitHub release, if they are not there
//
// The workflow Release uses --local, examines the release commit, and then uses --push. If --push stops in the middle,
// start it again.
//
// The subjects of the commits (Conventional Commits) give the next version:
//   a breaking change, for example feat!: or fix(button)!:   0.1.0 -> 0.2.0, and after 1.0.0: 1.0.0 -> 2.0.0
//   feat                                                     0.1.0 -> 0.2.0
//   fix, perf                                                0.1.0 -> 0.1.1
//   each other type                                          no version
// The last release is the highest tag v<version>. Its parent is the commit of main where the next release starts. With
// no tag, the next release starts at the first commit, and its version is 0.1.0. The commits in [leftOut] make no version
// and have no line in the notes. The commits in [newSubjects] have a line with a different text.
import 'dart:io';

/// A version of the package: three numbers.
final class Version implements Comparable<Version> {
  const Version(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  /// The version of the tag [tag], for example v0.1.0. Null if [tag] is not the tag of a release.
  static Version? ofTag(String tag) {
    final match = RegExp(r'^v(\d+)\.(\d+)\.(\d+)$').firstMatch(tag);
    if (match == null) return null;
    int part(int i) => int.parse(match[i]!);
    return Version(part(1), part(2), part(3));
  }

  String get tag => 'v$this';

  @override
  int compareTo(Version other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  @override
  bool operator ==(Object other) => other is Version && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// The parts of the subject of a commit: `feat(button)!: add the button`.
typedef Change = ({String type, String? scope, bool breaking, String text});

/// The parts of [subject]. Null if [subject] does not obey the rules of Conventional Commits.
Change? changeOf(String subject) {
  final match = RegExp(r'^(\w+)(?:\(([^()]+)\))?(!)?: +(\S.*)$').firstMatch(subject);
  if (match == null) return null;
  return (type: match[1]!, scope: match[2], breaking: match[3] != null, text: match[4]!.trim());
}

/// The groups of the notes, in their order. A change goes into the first group that fits.
final _groups = <String, bool Function(Change)>{
  'Breaking changes': (change) => change.breaking,
  'New': (change) => change.type == 'feat',
  'Corrected': (change) => change.type == 'fix' || change.type == 'perf',
};

String? _groupOf(Change change) =>
    _groups.entries.where((group) => group.value(change)).map((group) => group.key).firstOrNull;

/// The version after [last] for [changes]. With no [last], it is 0.1.0. Null if no change makes a version.
Version? nextVersion(Version? last, Iterable<Change> changes) {
  final groups = {for (final change in changes) ?_groupOf(change)};
  if (groups.isEmpty) return null;
  if (last == null) return const Version(0, 1, 0);
  if (groups.contains('Breaking changes') && last.major > 0) {
    return Version(last.major + 1, 0, 0);
  }
  if (groups.contains('Breaking changes') || groups.contains('New')) {
    return Version(last.major, last.minor + 1, 0);
  }
  return Version(last.major, last.minor, last.patch + 1);
}

/// The notes of [changes]: one line for each change that makes a version, in groups. In a group, the lines of one scope
/// are together.
String notesOf(Iterable<Change> changes) {
  final sections = <String>[];
  for (final title in _groups.keys) {
    final group = changes.where((change) => _groupOf(change) == title);
    if (group.isEmpty) continue;
    final scopes = {for (final change in group) change.scope ?? ''}.toList()..sort();
    sections.add(
      [
        '### $title\n',
        for (final scope in scopes)
          for (final change in group)
            if ((change.scope ?? '') == scope) '- ${scope.isEmpty ? '' : '**$scope:** '}${change.text}',
      ].join('\n'),
    );
  }
  return '${sections.join('\n\n')}\n';
}

/// [pubspec] with the version [version].
String withVersion(String pubspec, Version version) {
  final line = RegExp(r'^version: .*$', multiLine: true);
  if (line.allMatches(pubspec).length != 1) {
    throw StateError('pubspec.yaml must have one line with the version');
  }
  return pubspec.replaceFirst(line, 'version: $version');
}

/// The commits of main that have no line in the notes. Their subjects have a type that makes a line, but they tell an app
/// nothing: a later commit tells the same, or only the other components use the change. The history of main does not
/// change, thus the tool leaves them out.
const leftOut = {
  '4afac62a12d4968b733664351bdeb238e5e4bdf5', // The skeleton of the package. The tokens and the root have their own lines.
  '42bc49386322f6ba4074a35f1e8c91545332a09e', // The button. Its second line has the last names.
  '65df96cacbb7347e283e05eecc53e53271f936f0', // The size of an icon in a bar.
  '5ca55ec145dd90688208f5a7ec723ec8c75461cc', // The size of a text in a bar.
  '97ce93c2e762597677821828d28a88cd7b6875bd', // The height of the actions in a column.
  '7d513af976e27ed8b547801aa6b6147235487fa1', // The accordion in a form. It is a part of the two components.
  '8da95f538cff96e96ac3d55facfc6a599979458c', // A page of the example app.
};

/// The commits of main with a different subject in the notes: a later commit changed what the first subject tells, or the
/// subject has a type that makes no line, but an app must know the change.
const newSubjects = {
  'd8c245f93cd42070feabe0c0b3763c45aacdcf75': 'feat: add the tokens, the 143 icons, and the moments of design 0.16.0',
  '9b4e406a63d30d3f23dd2aeaf18069fbc33a810a': 'feat: add the haptics and the sounds, which start from the components',
  '5127d1f23def5f2c13f3dc25a463a3c5d28fac1b':
      'feat(data-table): add the records in a table with a search, a sort, and a selection, and in a list on a phone',
  '7fd5e68899e2594112d68b63a776a78d180caaca':
      'feat(multi-combobox): add the field with a search for more than one value, each with its chip',
  '40cba090438db2a6d10a005e37f888d7a5c06632':
      'feat(command-menu): add the menu that finds a page or an action with a search',
  '52d4cedf4b30a18d25845bd31c3fc21c4cf6d51d':
      'feat(pagination): add the end of a long list, with pages in a wide window and Load more on a phone',
  'da921272dc28b2a20425e46e2978f283bffb8db7': 'feat(steps): add the position in a flow of two to five steps',
  'c93da8d90bc34325a480488b17637ddd1ba9be2f': 'feat(breadcrumb): add the path from the area to the page',
  '0f37e633f119be604f61c8a4f831549e002e2d3b':
      'feat(locale-picker): add the choice of the language and the region, with a preview of the formats',
};

/// The notes of the first version in [changelog], without its title.
String firstNotes(String changelog) {
  final sections = changelog.split(RegExp('^## ', multiLine: true));
  if (sections.length < 2) throw StateError('CHANGELOG.md has no version');
  final section = sections[1];
  return '${section.substring(section.indexOf('\n') + 1).trim()}\n';
}

/// A release that is not made yet.
typedef Plan = ({Version version, Version? last, String notes});

/// Runs the program gh with [args].
typedef Gh = ProcessResult Function(List<String> args);

/// The releases of the git repository in the folder [root].
final class Releases {
  Releases(this.root, {this.environment = const {}, this.leftOut = const {}, this.newSubjects = const {}, Gh? gh}) {
    this.gh = gh ?? (args) => _run('gh', args);
  }

  final String root;

  /// More environment variables for each command.
  final Map<String, String> environment;

  /// The full ids of the commits that make no version and have no line in the notes.
  final Set<String> leftOut;

  /// The full ids of the commits that have a different subject in the notes, with this subject.
  final Map<String, String> newSubjects;

  late final Gh gh;

  /// The author of a release commit. Without it, git uses the name of the person who starts the tool.
  static const _author = 'github-actions[bot]';
  static const _email = '41898282+github-actions[bot]@users.noreply.github.com';

  /// The variables that a git hook sets. With them, a command uses the repository of the hook and not [root].
  static const _hookVariables = {
    'GIT_DIR',
    'GIT_WORK_TREE',
    'GIT_INDEX_FILE',
    'GIT_OBJECT_DIRECTORY',
    'GIT_COMMON_DIR',
    'GIT_PREFIX',
  };

  ProcessResult _run(String program, List<String> args, [Map<String, String> more = const {}]) => Process.runSync(
    program,
    args,
    workingDirectory: root,
    includeParentEnvironment: false,
    environment: {
      for (final MapEntry(:key, :value) in Platform.environment.entries)
        if (!_hookVariables.contains(key)) key: value,
      ...environment,
      ...more,
    },
  );

  /// The output of git with [args]. Stops with an error if git fails.
  String git(List<String> args, [Map<String, String> more = const {}]) {
    final result = _run('git', args, more);
    if (result.exitCode != 0) {
      throw StateError('git ${args.join(' ')} failed: ${(result.stderr as String).trim()}');
    }
    return (result.stdout as String).trimRight();
  }

  bool _isBefore(String commit, String other) =>
      _run('git', ['merge-base', '--is-ancestor', commit, other]).exitCode == 0;

  /// The last release: the highest tag `v<version>`.
  Version? get last {
    final versions = git(['tag', '--list', 'v*']).split('\n').map(Version.ofTag).nonNulls.toList()..sort();
    return versions.lastOrNull;
  }

  /// The next release for the commits up to HEAD. Null if no commit after the last release makes a version.
  Plan? plan() {
    final last = this.last;
    if (last != null && !_isBefore('${last.tag}^', 'HEAD')) {
      throw StateError('The last release $last does not start from a commit before HEAD');
    }
    final log = git(['log', '--reverse', '--format=%H %s', last == null ? 'HEAD' : '${last.tag}^..HEAD']).split('\n');
    final changes = [
      for (final line in log)
        if (line.split(' ').first case final id when !leftOut.contains(id))
          ?changeOf(newSubjects[id] ?? line.substring(line.indexOf(' ') + 1)),
    ];
    final version = nextVersion(last, changes);
    if (version == null) return null;
    return (version: version, last: last, notes: notesOf(changes));
  }

  /// Makes the release commit of [plan] and its tag. The work folder, the index, and the branch do not change.
  void make(Plan plan) {
    final temp = Directory.systemTemp.createTempSync('monorithm_ui_release_');
    try {
      final index = {'GIT_INDEX_FILE': '${temp.path}/index'};
      git(['read-tree', 'HEAD'], index);
      final changelog = [
        '## ${plan.version}\n\n${plan.notes}',
        if (plan.last case final last?) '${git(['show', '${last.tag}:CHANGELOG.md'])}\n',
      ].join('\n');
      final pubspec = withVersion('${git(['show', 'HEAD:pubspec.yaml'])}\n', plan.version);
      for (final (path, text) in [('CHANGELOG.md', changelog), ('pubspec.yaml', pubspec)]) {
        final file = File('${temp.path}/$path')..writeAsStringSync(text);
        final blob = git(['hash-object', '-w', '--no-filters', file.path]);
        git(['update-index', '--add', '--cacheinfo', '100644,$blob,$path'], index);
      }
      final commit = git(
        [
          'commit-tree',
          git(['write-tree'], index),
          '-p',
          'HEAD',
          '-m',
          'release ${plan.version}',
        ],
        {
          'GIT_AUTHOR_NAME': _author,
          'GIT_AUTHOR_EMAIL': _email,
          'GIT_COMMITTER_NAME': _author,
          'GIT_COMMITTER_EMAIL': _email,
        },
      );
      // The empty text is the old value: the command fails if the tag is there.
      git(['update-ref', 'refs/tags/${plan.version.tag}', commit, '']);
    } finally {
      temp.deleteSync(recursive: true);
    }
  }

  /// Pushes the tag of the last release and makes its GitHub release, if they are not there. A push of a tag also pushes
  /// the commits before it. Thus this step stops if the release does not start from a commit of main on the remote.
  void push() {
    final last = this.last;
    if (last == null) return;
    final tag = last.tag;
    git(['fetch', '--quiet', 'origin', 'refs/heads/main']);
    if (!_isBefore('$tag^', 'FETCH_HEAD')) {
      throw StateError('$tag does not start from a commit of main on origin');
    }
    final remote = git(['ls-remote', 'origin', 'refs/tags/$tag']);
    if (remote.isEmpty) {
      git(['push', '--quiet', 'origin', 'refs/tags/$tag']);
    } else if (remote.split('\t').first != git(['rev-parse', tag])) {
      throw StateError('origin has a different commit for $tag');
    }
    if (gh(['release', 'view', tag]).exitCode == 0) return;
    final temp = Directory.systemTemp.createTempSync('monorithm_ui_release_');
    try {
      final notes = File('${temp.path}/notes.md')..writeAsStringSync(firstNotes(git(['show', '$tag:CHANGELOG.md'])));
      final result = gh(['release', 'create', tag, '--verify-tag', '--title', tag, '--notes-file', notes.path]);
      if (result.exitCode != 0) {
        throw StateError('gh failed: ${(result.stderr as String).trim()}');
      }
    } finally {
      temp.deleteSync(recursive: true);
    }
  }
}

void main(List<String> args) {
  final releases = Releases('.', leftOut: leftOut, newSubjects: newSubjects);
  try {
    switch (args) {
      case ['--dry-run']:
        _print(releases.plan());
      case ['--local']:
        final plan = releases.plan();
        _print(plan);
        if (plan == null) return;
        releases.make(plan);
        // The next steps of the workflow use the tag.
        if (Platform.environment['GITHUB_OUTPUT'] case final path?) {
          File(path).writeAsStringSync('tag=${plan.version.tag}\n', mode: FileMode.append);
        }
      case ['--push']:
        releases.push();
        stdout.writeln(switch (releases.last) {
          final last? => 'release: ${last.tag} is on GitHub.',
          null => 'release: there is no release.',
        });
      default:
        stderr.writeln('release: use --dry-run, --local, or --push.');
        exitCode = 64;
    }
  } on StateError catch (error) {
    stderr.writeln('release: ${error.message}');
    exitCode = 1;
  }
}

void _print(Plan? plan) =>
    stdout.writeln(plan == null ? 'release: no commit makes a new version.' : '${plan.version.tag}\n\n${plan.notes}');
