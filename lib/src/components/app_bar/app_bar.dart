import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/status_bar_style.dart';
import '../../base/bar_facts.dart';
import '../../base/bar_text.dart';
import '../../base/directed_text.dart';
import '../../base/shell_scope.dart';
import '../../base/text_style.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../breadcrumb/path_end.dart';
import '../icon_button/icon_button.dart';
import 'bar_layout.dart';

export 'app_bar_switcher.dart';

enum _Variant { header, primary, account, detail, cover }

/// The bar at the top edge of the screen. It adds the top safe area to its height, and its fill continues behind the status
/// bar.
///
/// The text of the bar grows with the text size of the user to 130 %, and the height does not change. A title takes 60 % of
/// the change.
///
/// ```dart
/// MonoAppBar.detail(
///   title: 'Order 1047',
///   backTo: 'Orders',
///   end: [MonoIconButton(label: 'More actions', icon: const MonoIcon(MonoIcons.more), onPressed: showMore)],
/// )
/// ```
class MonoAppBar extends StatelessWidget {
  /// The header of a wide window: the control of the sidebar and the mark of the product at the start, then the breadcrumb,
  /// then search and the account at the end.
  const MonoAppBar.header({super.key, this.start, this.brand, this.child, this.end = const []})
    : _variant = _Variant.header,
      title = null,
      headingLevel = 1,
      switcher = null,
      onBack = null,
      backTo = null;

  /// The bar of a primary screen on a phone: a large title, and one or two actions.
  const MonoAppBar.primary({super.key, required String this.title, this.headingLevel = 1, this.end = const []})
    : _variant = _Variant.primary,
      start = null,
      brand = null,
      child = null,
      switcher = null,
      onBack = null,
      backTo = null;

  /// The bar of the first screen of an account on a phone. Put the title of the screen in its content.
  const MonoAppBar.account({super.key, required Widget this.switcher, this.end = const []})
    : _variant = _Variant.account,
      title = null,
      headingLevel = 1,
      start = null,
      brand = null,
      child = null,
      onBack = null,
      backTo = null;

  /// The bar of a detail screen on a phone: Back, a title at the center, and the actions.
  const MonoAppBar.detail({
    super.key,
    required String this.title,
    this.headingLevel = 1,
    this.onBack,
    this.backTo,
    this.end = const [],
  }) : _variant = _Variant.detail,
       start = null,
       brand = null,
       child = null,
       switcher = null;

  /// The bar of a screen that covers the page before, for example a sign-in: Close at the start, a title at the center if the
  /// screen has none in its content, and one action at the end, for example a text link.
  const MonoAppBar.cover({super.key, this.title, this.headingLevel = 1, VoidCallback? onClose, this.end = const []})
    : _variant = _Variant.cover,
      onBack = onClose,
      start = null,
      brand = null,
      child = null,
      switcher = null,
      backTo = null;

  final _Variant _variant;

  /// The name of the screen. It is the main heading.
  final String? title;

  /// The level of the heading for a screen reader, from 1 to 6.
  final int headingLevel;

  /// The control of the sidebar. A line separates it from the content.
  final Widget? start;

  /// The mark of the product with its name. A long name ends with an ellipsis, and the breadcrumb keeps a quarter of the bar.
  /// In a [Row], put the name in a [Flexible], else it cannot become shorter:
  ///
  /// ```dart
  /// Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [mark, Flexible(child: Text('Sample shop'))])
  /// ```
  final Widget? brand;

  /// The breadcrumb of a header, or a text. A text stays on one line.
  final Widget? child;

  /// The control that changes the account, a `MonoAppBarSwitcher`.
  final Widget? switcher;

  /// The action of Back and of Close. Null goes back to the page before.
  final VoidCallback? onBack;

  /// The name of the place that Back goes to, for example Orders. A screen reader then reads "Back to Orders".
  final String? backTo;

  /// The actions at the end side. On a phone, show two or less, and put the other ones in a menu.
  final List<Widget> end;

  /// True when the title of the bar is the main heading of the screen. The head of a page then shows no title on a phone.
  bool get hasMainHeading => title != null && headingLevel == 1;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AppBarGeometry(mono);
    final safe = MediaQuery.viewPaddingOf(context);
    final isHeader = _variant == _Variant.header;
    final hasLine = isHeader || _variant == _Variant.detail;
    final gap = isHeader ? geometry.headerGap : geometry.phoneGap;
    // In a wide window, the title or the icon of Back is in line with the content of the page.
    final margin = isHeader ? null : BarMargin.maybeOf(context);
    final aroundIcon = (mono.size.controlMd - mono.size.iconNav) / 2;
    final padding = EdgeInsetsDirectional.only(
      start: switch (_variant) {
        _Variant.header => geometry.headerPadding,
        _Variant.primary || _Variant.account => margin ?? geometry.primaryPaddingStart,
        _Variant.detail || _Variant.cover => margin == null ? geometry.detailPaddingStart : margin - aroundIcon,
      },
      end: switch (margin) {
        null => isHeader ? geometry.headerPadding : geometry.phonePaddingEnd,
        final margin => margin - aroundIcon,
      },
    );
    final start = _start(context, gap);
    final content = _content(context);
    Widget row = CustomMultiChildLayout(
      delegate: BarLayout(
        gap: gap,
        centers: _variant == _Variant.detail || _variant == _Variant.cover,
        direction: Directionality.of(context),
      ),
      children: [
        if (start != null) LayoutId(id: BarPart.start, child: start),
        if (brand case final brand?)
          LayoutId(
            id: BarPart.brand,
            child: _OneLine(child: brand),
          ),
        if (content != null) LayoutId(id: BarPart.content, child: content),
        if (end.isNotEmpty)
          LayoutId(
            id: BarPart.end,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: gap,
              children: [
                // In a page, the icon of an icon button is in line with the content, and also the edge of a wider control. Each
                // action has the same widget around it, thus a field keeps its text when a different action comes after it.
                for (final (index, action) in end.indexed)
                  BarEndAction(
                    key: switch (action.key) {
                      null => null,
                      final key => ValueKey(key),
                    },
                    iconWidth: mono.size.controlMd,
                    space: margin == null || index < end.length - 1 ? 0 : aroundIcon,
                    child: action,
                  ),
              ],
            ),
          ),
      ],
    );
    // On a phone, the actions have a larger icon.
    if (!isHeader) row = IconSize(size: mono.size.iconNav, child: row);
    final bar = AnnotatedRegion<SystemUiOverlayStyle>(
      // The signs of the status bar show on the fill of the bar.
      value: statusBarStyle(mono.brightness),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: DecoratedBox(
          // The line is in the height of the bar.
          decoration: BoxDecoration(
            color: mono.color.bg,
            border: hasLine
                ? Border(
                    bottom: BorderSide(color: mono.color.lineSubtle, width: geometry.line),
                  )
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(safe.left, safe.top, safe.right, 0), // ignore-rule: sides of the device
            child: SizedBox(
              height: isHeader ? mono.size.header : geometry.phoneHeight,
              child: Padding(
                padding: padding,
                child: BarText(child: row),
              ),
            ),
          ),
        ),
      ),
    );
    return BarTeller(hasMainHeading: hasMainHeading, pathEnd: pathEndOf(child), child: bar);
  }

  Widget? _start(BuildContext context, double gap) {
    final mono = context.mono;
    final geometry = AppBarGeometry(mono);
    if (_variant == _Variant.detail) {
      final words = MonoLocalizations.of(context);
      return MonoIconButton(
        // Thus find.backButton() of a test finds it.
        key: StandardComponentType.backButton.key,
        label: backTo == null ? words.appBarBack : words.appBarBackTo(backTo!),
        icon: MonoIcon(MonoIcons.back, size: mono.size.iconNav),
        onPressed: onBack ?? () => Navigator.maybePop(context),
      );
    }
    if (_variant == _Variant.cover) {
      return MonoIconButton(
        key: StandardComponentType.closeButton.key,
        label: MonoLocalizations.of(context).commonClose,
        icon: MonoIcon(MonoIcons.close, size: mono.size.iconNav),
        onPressed: onBack ?? () => Navigator.maybePop(context),
      );
    }
    if (start == null) return null;
    if (start case final WindowPart part when !part.showsIn(context)) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        start!,
        SizedBox(
          width: geometry.separatorWidth,
          height: geometry.separatorHeight,
          child: ColoredBox(color: mono.color.line),
        ),
      ],
    );
  }

  Widget? _content(BuildContext context) {
    final title = this.title;
    if (title == null) return switcher ?? (child == null ? null : _OneLine(child: child!));
    final mono = context.mono;
    return Semantics(
      headingLevel: headingLevel,
      // Android reads the name of a new page. iOS reads the heading.
      namesRoute: switch (defaultTargetPlatform) {
        TargetPlatform.iOS || TargetPlatform.macOS => null,
        _ => true,
      },
      child: DirectedText(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textStyleOf(
          context,
          _variant == _Variant.primary ? MonoTextSize.title2 : MonoTextSize.title3,
          color: mono.color.fgStrong,
          weight: mono.fontWeight.strong,
        ),
        // [context] is above [BarText], thus the title takes its part of the full text size of the user.
        textScaler: titleScalerOf(context).clamp(maxScaleFactor: mono.ratio.barTextMax),
      ),
    );
  }
}

class _OneLine extends StatelessWidget {
  const _OneLine({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: textStyleOf(context, MonoTextSize.body),
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    child: child,
  );
}
