import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'gallery.dart';
import 'pages.g.dart';
import 'settings.dart';

/// The control that opens the panel of the settings. It is on each screen.
class _SettingsButton extends StatelessWidget {
  const _SettingsButton();

  @override
  Widget build(BuildContext context) => MonoIconButton(
    label: 'Settings',
    icon: const MonoIcon(MonoIcons.settings),
    onPressed: GallerySettings.of(context).toggle,
  );
}

/// The first screen: a search, and the pages in their groups.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final margin = MonoWindow.of(context).pageMargin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MonoAppBar.primary(title: 'Gallery', end: [_SettingsButton()]),
        Padding(
          padding: EdgeInsets.fromLTRB(margin, mono.space.x3, margin, mono.space.x2),
          child: MonoTextField(label: 'Search the pages', type: MonoTextFieldType.search, controller: _query),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _query,
            builder: (context, _) => _PageList(query: _query.text, margin: margin),
          ),
        ),
      ],
    );
  }
}

class _PageList extends StatelessWidget {
  const _PageList({required this.query, required this.margin});

  final String query;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = query.toLowerCase().split(' ').where((word) => word.isNotEmpty);
    final found = [
      for (final page in pages)
        if (words.every('${page.title} ${page.group.title}'.toLowerCase().contains)) page,
    ];
    if (found.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(margin),
        child: const MonoText('No page has this name.', color: MonoTextColor.muted),
      );
    }
    return ListView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom + mono.space.x6,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        for (final group in GalleryGroup.values)
          if (found.where((page) => page.group == group).toList() case final members when members.isNotEmpty) ...[
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(margin, mono.space.x4, margin, mono.space.x1),
              child: Semantics(
                headingLevel: 2,
                child: MonoText(group.title, size: MonoTextSize.small, color: MonoTextColor.muted),
              ),
            ),
            for (final page in members) _PageRow(page, margin: margin),
          ],
      ],
    );
  }
}

/// The screen of one page: its title in a bar, and its samples.
class PageScreen extends StatelessWidget {
  const PageScreen(this.page, {super.key});

  final GalleryPage page;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final margin = MonoWindow.of(context).pageMargin;
    final padding = MediaQuery.paddingOf(context);
    final content = Builder(builder: page.builder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.detail(title: page.title, backTo: 'Gallery', end: const [_SettingsButton()]),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: page.fillsScreen
                ? content
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      margin,
                      mono.space.x5,
                      margin,
                      mono.space.x6 + padding.bottom + MediaQuery.viewInsetsOf(context).bottom,
                    ),
                    child: content,
                  ),
          ),
        ),
      ],
    );
  }
}

/// A row that opens a page.
class _PageRow extends StatefulWidget {
  const _PageRow(this.page, {required this.margin});

  final GalleryPage page;
  final double margin;

  @override
  State<_PageRow> createState() => _PageRowState();
}

class _PageRowState extends State<_PageRow> {
  bool _isPressed = false;
  bool _isActive = false;

  void _open() => Navigator.pushNamed(context, widget.page.route);

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Semantics(
      button: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _isActive = value),
        onShowHoverHighlight: (value) => setState(() => _isActive = value),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _open())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapCancel: () => setState(() => _isPressed = false),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTap: _open,
          child: ColoredBox(
            color: _isPressed
                ? mono.color.pressed
                : _isActive
                ? mono.color.hover
                : mono.color.bg,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: mono.size.targetMin),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: widget.margin, vertical: mono.space.x2),
                child: Row(
                  spacing: mono.space.x3,
                  children: [
                    Expanded(child: MonoText(widget.page.title)),
                    MonoIcon(MonoIcons.chevronRight, color: mono.color.fgFaint),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
