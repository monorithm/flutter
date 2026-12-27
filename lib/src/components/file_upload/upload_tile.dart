import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/directed_text.dart';
import '../../base/file_name.dart';
import '../../base/focus_ring.dart';
import '../../base/image_states.dart';
import '../../base/media_button.dart';
import '../../base/motion.dart';
import '../../base/pressable.dart';
import '../../base/spinner.dart';
import '../../base/text_style.dart';
import '../../base/value_track.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import 'tile_drag.dart';
import 'upload_grid.dart';
import 'upload_model.dart';

/// The focus nodes of a tile: the full tile, which the user moves, and the action that removes it.
class TileNodes {
  /// The tile.
  final FocusNode handle = FocusNode(debugLabel: 'file');

  /// The action.
  final FocusNode remove = FocusNode(debugLabel: 'remove file');

  /// Removes the nodes.
  void dispose() {
    handle.dispose();
    remove.dispose();
  }
}

/// How the user moves a tile.
@immutable
final class TileMoves {
  /// Describes the moves.
  const TileMoves({
    required this.onSelect,
    required this.onKey,
    required this.onStep,
    required this.onDragStart,
    required this.onDragMove,
    required this.onDragEnd,
  });

  /// A press on the tile.
  final VoidCallback onSelect;

  /// A key while the tile has the focus.
  final FocusOnKeyEventCallback onKey;

  /// A screen reader moves the tile by one position.
  final ValueChanged<int> onStep;

  /// The drag starts. False: the tile cannot move now.
  final bool Function(Offset position) onDragStart;

  /// The pointer moved.
  final ValueChanged<Offset> onDragMove;

  /// The drag ends.
  final void Function({required bool canceled}) onDragEnd;
}

/// The part of the target of the remove button that is out of the tile.
double tileOverhang(BuildContext context) {
  final mono = context.mono;
  final geometry = FileUploadGeometry(mono);
  return math.max(0, (mono.size.targetMin - geometry.removeSize) / 2 - geometry.labelInset);
}

double _lineOf(BuildContext context, MonoTextSize size) {
  final style = textStyleOf(context, size);
  return MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
}

/// The parts of a tile in the sequence of a screen reader. The user hears the file before its actions, in each state.
enum _Part {
  name,
  cover,
  state,
  remove;

  OrdinalSortKey get order => OrdinalSortKey(index.toDouble());
}

/// The frame of each tile: the fill, the line, the content, and the remove button above them.
class _TileFrame extends StatelessWidget {
  const _TileFrame({required this.children, this.end});

  final List<Widget> children;

  /// The control at the top of the end side, with its target.
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final out = tileOverhang(context);
    // The center of the target is the center of the button.
    final inset = geometry.labelInset - (mono.size.targetMin - geometry.removeSize) / 2 + out;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.listItem,
      child: FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(top: out, end: out),
              child: Stack(fit: StackFit.passthrough, children: children),
            ),
            if (end != null)
              PositionedDirectional(
                top: inset,
                end: inset,
                child: Semantics(sortKey: _Part.remove.order, child: end),
              ),
          ],
        ),
      ),
    );
  }
}

/// A file of the sequence.
class UploadTile extends StatefulWidget {
  /// Shows [item].
  const UploadTile({
    super.key,
    required this.item,
    required this.amount,
    required this.position,
    required this.count,
    required this.isCover,
    required this.isPicked,
    required this.isLifted,
    required this.isDragged,
    required this.enabled,
    required this.nodes,
    required this.moves,
    required this.onRetry,
    required this.onRemove,
  });

  /// The file.
  final MonoUploadItem item;

  /// The part that the server has.
  final ValueListenable<double> amount;

  /// The position from 1.
  final int position;

  /// The number of files in the sequence.
  final int count;

  /// True for the first photo or video.
  final bool isCover;

  /// True for the tile that the user moves.
  final bool isPicked;

  /// True from the start of a drag until the tile is at its place: it has a shadow.
  final bool isLifted;

  /// True while the pointer has the tile: it is larger.
  final bool isDragged;

  /// The state of the field.
  final bool enabled;

  /// The focus nodes.
  final TileNodes nodes;

  /// How the user moves the tile.
  final TileMoves moves;

  /// Sends the file again.
  final VoidCallback onRetry;

  /// Removes the file.
  final VoidCallback onRemove;

  @override
  State<UploadTile> createState() => _UploadTileState();
}

class _UploadTileState extends State<UploadTile> {
  /// The picture that did not load. The sign and the name take its place.
  ImageProvider? _broken;

  void _onPicture(ImageProvider picture, {required bool failed}) {
    if ((_broken == picture) == failed) return;
    setState(() => _broken = failed ? picture : null);
  }

  @override
  Widget build(BuildContext context) {
    final UploadTile(:item, :position, :count, :isCover, :isPicked, :isLifted, :isDragged, :enabled, :nodes) = widget;
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    final MonoUploadItem(:file, :state) = item;
    final name = file.name;
    final radius = BorderRadius.circular(mono.radius.lg);
    final uploads = state == MonoUploadState.uploading;
    final shows = uploads || state == MonoUploadState.ready;
    final picture = file.kind == MonoUploadKind.file || !shows ? null : file.preview;
    final hasPicture = picture != null && picture != _broken;
    final label = words.fileUploadItem(name, formats.number(position), formats.number(count));
    final canMove = count > 1 && enabled;
    final length = file.length;

    final content = !shows || !hasPicture
        ? switch (state) {
            MonoUploadState.processing => _processing(context, words),
            MonoUploadState.failed => _failed(context, words),
            _ => _page(context, isShaded: uploads),
          }
        // The height of a tile with a picture.
        : const SizedBox();

    final Widget line = canMove
        ? _handle(context, label, words, radius)
        : Semantics(
            container: true,
            sortKey: _Part.name.order,
            label: label,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: color.lineSubtle, width: geometry.tileRing),
                ),
              ),
            ),
          );

    final Widget tile = _TileFrame(
      end: enabled
          ? MediaButton(
              source: 'file-upload',
              label: item.isPending ? words.fileUploadCancelName(name) : words.fileUploadRemoveName(name),
              size: geometry.removeSize,
              iconSize: geometry.removeIcon,
              focusNode: nodes.remove,
              onPressed: widget.onRemove,
              icon: const MonoIcon(MonoIcons.close),
            )
          : null,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: SmoothBox(
              decoration: BoxDecoration(
                color: color.raised,
                borderRadius: radius,
                boxShadow: isLifted ? mono.shadow.overlay : const [],
              ),
            ),
          ),
        ),
        if (picture != null && hasPicture)
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: radius,
                  child: ImageStates(
                    image: picture,
                    placeholder: (context, state) => const SizedBox(),
                    onStateChanged: (state) => _onPicture(picture, failed: state == ImageState.failed),
                  ),
                ),
              ),
            ),
          ),
        if (uploads)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(color: color.mediaScrim, borderRadius: radius),
              ),
            ),
          ),
        // The content is above the tile for the eyes, and its texts let the pointer through to the tile.
        Positioned.fill(child: line),
        content,
        if (uploads)
          Positioned(
            left: geometry.barInset,
            right: geometry.barInset,
            bottom: geometry.barInset,
            child: IgnorePointer(
              child: _Amount(name: name, amount: widget.amount),
            ),
          ),
        if (isCover)
          PositionedDirectional(
            top: geometry.labelInset,
            start: geometry.labelInset,
            end: enabled ? geometry.labelInset * 2 + geometry.removeSize : geometry.labelInset,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: Semantics(sortKey: _Part.cover.order, child: _Pill(words.fileUploadCover)),
            ),
          ),
        if (length != null && file.kind == MonoUploadKind.video && state == MonoUploadState.ready)
          PositionedDirectional(
            bottom: geometry.labelInset,
            start: geometry.labelInset,
            child: Semantics(sortKey: _Part.state.order, child: _Pill(formats.clock(length))),
          ),
      ],
    );

    // The pointer moves the tile 1 : 1 also with reduced motion, but the tile then does not grow.
    final scale = isDragged && !reducedMotionOf(context) ? mono.scale.lift : 1.0;
    final out = tileOverhang(context) / 2;
    // The center of the tile without the target at its edge.
    final center = Offset(Directionality.of(context) == TextDirection.ltr ? -out : out, out);
    return Smooth<double>(
      value: scale,
      lerp: (a, b, t) => a! + (b! - a) * t,
      builder: (context, value, child) => Transform.scale(scale: value, origin: center, child: child),
      child: tile,
    );
  }

  Widget _handle(BuildContext context, String label, MonoLocalizations words, BorderRadius radius) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final UploadTile(:isPicked, :isDragged, :position, :count, :moves, :item) = widget;
    return MergeSemantics(
      child: Semantics(
        sortKey: _Part.name.order,
        customSemanticsActions: {
          if (position > 1) CustomSemanticsAction(label: words.fileUploadMoveBefore): () => moves.onStep(-1),
          if (position < count) CustomSemanticsAction(label: words.fileUploadMoveAfter): () => moves.onStep(1),
        },
        child: RawGestureDetector(
          excludeFromSemantics: true,
          gestures: {
            TileDragRecognizer: GestureRecognizerFactoryWithHandlers<TileDragRecognizer>(
              () => TileDragRecognizer(debugOwner: this),
              (drag) => drag
                ..slop = geometry.dragSlop
                ..onStart = moves.onDragStart
                ..onMove = moves.onDragMove
                ..onEnd = moves.onDragEnd,
            ),
          },
          child: Pressable(
            source: 'file-upload',
            moment: null,
            target: false,
            label: label,
            hint: mono.density == MonoDensity.pointer ? words.fileUploadMoveHelp : words.fileUploadMoveTouchHelp,
            selected: isPicked,
            // The name in the tile can be cut.
            tip: item.file.name,
            focusNode: widget.nodes.handle,
            cursor: isDragged ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
            onKeyEvent: moves.onKey,
            onPressed: moves.onSelect,
            builder: (context, state) => FocusRing(
              show: state.ring,
              radius: mono.radius.lg,
              child: SizedBox.expand(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: isPicked ? mono.color.fgStrong : mono.color.lineSubtle,
                      width: isPicked ? geometry.tilePickedRing : geometry.tileRing,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The sign or the type of the file, and its name. [isShaded]: it is on the shade of an upload.
  Widget _page(BuildContext context, {required bool isShaded}) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final file = widget.item.file;
    final type = file.kind == MonoUploadKind.file ? fileType(file.name) : null;
    final padding = geometry.tilePadding;
    // With a larger text, the content can go up to the first row of the tile. The label of the cover is there, and the remove
    // button is on a long type and on the name of a file with no type.
    final isBelow = widget.isCover || type == '' || (type?.length ?? 0) > 4;
    final first = math.max(_lineOf(context, MonoTextSize.micro), geometry.removeSize) + geometry.labelInset;
    final last = _lineOf(context, MonoTextSize.small) + geometry.barGap + geometry.barHeight + geometry.barInset;
    return _Content(
      top: isShaded && isBelow ? first : padding,
      bottom: isShaded ? last : padding,
      gap: geometry.tileContentGap,
      isSpoken: false,
      children: [
        if (type == null)
          IconSize(
            size: geometry.tileSignSize,
            child: MonoIcon(
              file.kind == MonoUploadKind.image ? MonoIcons.image : MonoIcons.video,
              color: isShaded ? color.mediaFg : color.fgMuted,
            ),
          )
        else if (type.isNotEmpty)
          ExcludeSemantics(
            child: Text(
              type,
              style: textStyleOf(
                context,
                MonoTextSize.small,
                code: true,
                weight: mono.fontWeight.strong,
                color: isShaded ? color.mediaFg : color.fg2,
              ),
            ),
          ),
        _Name(file.name, color: isShaded ? color.mediaFg : color.fg),
      ],
    );
  }

  Widget _processing(BuildContext context, MonoLocalizations words) {
    final color = context.mono.color.fgMuted;
    final geometry = FileUploadGeometry(context.mono);
    return _Content(
      top: geometry.tilePadding,
      bottom: geometry.tilePadding,
      gap: geometry.tileContentGap,
      children: [
        Spinner(size: geometry.tileSignSize, color: color, delayed: false),
        DirectedText(
          words.fileUploadProcessing,
          align: TextAlign.center,
          style: textStyleOf(context, MonoTextSize.caption, color: color),
        ),
      ],
    );
  }

  Widget _failed(BuildContext context, MonoLocalizations words) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final file = widget.item.file;
    final hasSign = !widget.isCover && mono.density == MonoDensity.pointer;
    final gap = geometry.tileFailedGap;
    final inset = geometry.labelInset;
    return _Content(
      // The first line is not below the label of the cover. With no cover, it starts below the middle of the remove button.
      top: hasSign ? 0 : (widget.isCover ? inset + geometry.removeSize : inset + geometry.removeSize / 2) + gap,
      bottom: gap,
      gap: gap,
      atBottom: true,
      action: file.data == null || !widget.enabled
          ? null
          : MonoButton(
              size: MonoButtonSize.sm,
              variant: MonoButtonVariant.ghost,
              semanticLabel: words.fileUploadRetryName(file.name),
              onPressed: widget.onRetry,
              child: Text(words.fileUploadRetry),
            ),
      children: [
        if (hasSign)
          IconSize(
            size: geometry.tileSignSize,
            child: MonoIcon(MonoIcons.error, color: color.dangerText),
          ),
        DirectedText(
          words.fileUploadFailed,
          align: TextAlign.center,
          style: textStyleOf(context, MonoTextSize.caption, color: color.dangerText, weight: mono.fontWeight.strong),
        ),
        // The tile has no picture, thus the name tells which file it is.
        _Name(file.name, color: color.fg),
      ],
    );
  }
}

/// A file that the component refused. It has no position in the sequence.
class RefusedTile extends StatelessWidget {
  /// Shows [item].
  const RefusedTile({super.key, required this.item, required this.nodes, required this.onRemove});

  /// The file.
  final MonoUploadItem item;

  /// The focus nodes.
  final TileNodes nodes;

  /// Removes the tile. Null while the field is disabled.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final color = mono.color;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final name = item.file.name;
    final problem = item.problem;
    return _TileFrame(
      children: [
        Positioned.fill(
          child: Semantics(
            container: true,
            sortKey: _Part.name.order,
            label: name,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color.dangerSoft,
                borderRadius: BorderRadius.circular(mono.radius.lg),
                border: Border.all(color: color.danger, width: geometry.tileRing),
              ),
            ),
          ),
        ),
        _Content(
          top: geometry.tilePadding,
          bottom: geometry.tilePadding,
          gap: geometry.tileContentGap,
          action: MonoButton(
            size: MonoButtonSize.sm,
            variant: MonoButtonVariant.ghost,
            focusNode: nodes.remove,
            semanticLabel: words.fileUploadRemoveName(name),
            onPressed: onRemove,
            child: Text(words.fileUploadRemove),
          ),
          children: [
            IconSize(
              size: geometry.tileSignSize,
              child: MonoIcon(MonoIcons.error, color: color.dangerText),
            ),
            DirectedText(
              problem?.bytes != null
                  ? words.fileUploadTooLarge
                  : problem?.length != null
                  ? words.fileUploadTooLong
                  : words.fileUploadWrongType,
              align: TextAlign.center,
              style: textStyleOf(
                context,
                MonoTextSize.caption,
                color: color.dangerText,
                weight: mono.fontWeight.strong,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The content of a tile: the sign, the texts, and the action, one below the other. Only the action takes the pointer.
class _Content extends StatelessWidget {
  const _Content({
    required this.top,
    required this.bottom,
    required this.gap,
    this.atBottom = false,
    this.isSpoken = true,
    this.action,
    required this.children,
  });

  final double top;
  final double bottom;
  final double gap;
  final bool atBottom;

  /// False when a screen reader has no text here.
  final bool isSpoken;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final action = this.action;
    // The target of a button for touch is higher than the button. The spaces around the button contain this part.
    final target = action == null || wrapsFileTexts(context)
        ? 0.0
        : math.max(0.0, (mono.size.targetMin - mono.size.controlSm) / 2);
    final content = CenterBetween(
      top: top,
      bottom: math.max(0, bottom - target),
      below: target,
      atBottom: atBottom,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: FileUploadGeometry(mono).tilePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) SizedBox(height: gap),
              IgnorePointer(child: child),
            ],
            if (action != null) ...[SizedBox(height: math.max(0, gap - target)), action],
          ],
        ),
      ),
    );
    if (!isSpoken) return content;
    return Semantics(container: true, explicitChildNodes: true, sortKey: _Part.state.order, child: content);
  }
}

/// The name of a file with no picture. The tile has the name for a screen reader.
class _Name extends StatelessWidget {
  const _Name(this.name, {required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = textStyleOf(context, MonoTextSize.caption, color: color);
    return ExcludeSemantics(
      child: wrapsFileTexts(context)
          ? DirectedText(name, align: TextAlign.center, style: style)
          : FileName(name, style: style),
    );
  }
}

/// A label on a picture.
class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(color: mono.color.mediaScrim, borderRadius: BorderRadius.circular(mono.radius.full)),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: geometry.labelHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: geometry.labelPadding),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              // The picture has a small width, thus a large text becomes smaller and is not cut.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  maxLines: 1,
                  style: textStyleOf(
                    context,
                    MonoTextSize.micro,
                    color: mono.color.mediaFg,
                    weight: mono.fontWeight.strong,
                    tabular: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The percentage and the bar of an upload.
class _Amount extends StatelessWidget {
  const _Amount({required this.name, required this.amount});

  final String name;
  final ValueListenable<double> amount;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = FileUploadGeometry(mono);
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    return ValueListenableBuilder(
      valueListenable: amount,
      builder: (context, value, _) {
        // The server did not confirm the file, thus the amount is less than 100 %.
        // For example 0.29 * 100 is 28.999...
        final percent = math.min(99, (value * 100 + 1e-9).floor());
        return Semantics(
          container: true,
          sortKey: _Part.state.order,
          excludeSemantics: true,
          role: SemanticsRole.progressBar,
          label: words.fileUploadUploadingName(name),
          value: '$percent%',
          minValue: '0',
          maxValue: '100',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: geometry.barGap,
            children: [
              Text(
                formats.percent(percent / 100, decimals: 0),
                maxLines: 1,
                style: textStyleOf(context, MonoTextSize.small, code: true, tabular: true, color: mono.color.mediaFg),
              ),
              ValueTrack(
                value: value.clamp(0, 1),
                height: geometry.barHeight,
                fill: mono.color.mediaFg,
                track: mono.color.mediaTrack,
              ),
            ],
          ),
        );
      },
    );
  }
}
