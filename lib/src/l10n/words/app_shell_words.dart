import 'common_words.dart';

/// The words of the app shell. The state of the sidebar is [commonOpen] or [commonClosed].
mixin AppShellWords on CommonWords {
  /// The link that goes to the content.
  /// English: `Skip to content`.
  String get appShellSkip => 'Skip to content';

  /// The name of the button that opens and closes the sidebar.
  /// English: `Sidebar`.
  String get appShellSidebar => 'Sidebar';
}
