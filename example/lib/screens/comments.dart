import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/media.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'product_photo.dart';
import 'shop.dart';
import 'shop_parts.dart';

/// The videos of the shop, one on each screen. The comments of a video are in a sheet, and the video continues.
class CommentsScreen extends StatelessWidget {
  const CommentsScreen(this.shop, {super.key, this.initialIndex = 0});

  final Shop shop;
  final int initialIndex;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shop,
    builder: (context, _) => MonoVideoFeed(
      label: 'Videos of the shop',
      initialIndex: initialIndex,
      children: [for (final post in shop.posts) _video(context, post)],
    ),
  );

  Widget _video(BuildContext context, Post post) {
    final formats = MonoFormats.of(context);
    final product = post.product;
    final likes = post.likes + (post.isLiked ? 1 : 0), comments = post.comments.length;
    return MonoFeedVideo(
      key: ObjectKey(post),
      label: '${product.name}, by ${shop.name}',
      poster: PhotoImage(product.photo, isPortrait: true),
      duration: const Duration(seconds: 12),
      createPlayback: () => ProductVideo(product.photo),
      heading: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: MonoIconButton(
          label: 'Back',
          icon: const MonoIcon(MonoIcons.back),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      information: [
        MonoIdentityLine(name: shop.name, kind: MonoAvatarKind.organization, verified: true),
        MonoText(post.text),
        MonoText.rich([
          MonoSpan(product.name, strong: true),
          const MonoSpan(' \u00b7 '),
          MonoSpan(price(context, product.price), tabular: true),
        ], size: MonoTextSize.small),
      ],
      actions: [
        MonoFeedAction(
          label: 'Like, ${formats.number(likes)} likes',
          icon: const MonoIcon(MonoIcons.save),
          pressedIcon: const MonoIcon(MonoIcons.saveFilled),
          count: formats.compact(likes),
          pressed: post.isLiked,
          onPressed: () => shop.update(() => post.isLiked = !post.isLiked),
        ),
        MonoFeedAction(
          label: 'Comments, ${formats.number(comments)}',
          icon: const MonoIcon(MonoIcons.comment),
          count: formats.compact(comments),
          onPressed: () => showMonoSheet<void>(context: context, builder: (_) => _CommentsSheet(shop, post)),
        ),
        MonoFeedAction(
          label: 'Share',
          icon: const MonoIcon(MonoIcons.share),
          onPressed: () => share(context, 'videos/${product.photo.name}'),
        ),
      ],
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet(this.shop, this.post);

  final Shop shop;
  final Post post;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _field = FocusNode();
  final GlobalKey _last = GlobalKey();

  @override
  void dispose() {
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  void _reply(Comment comment) {
    final text = '@${comment.name} ';
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _field.requestFocus();
  }

  void _send(String text) {
    setState(() => widget.shop.update(() => widget.post.comments.add(Comment(userName, 'Now', text))));
    // The new comment is the last one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_last.currentContext case final place?) {
        Scrollable.ensureVisible(place, alignment: 1, duration: place.mono.duration.base);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final comments = widget.post.comments;
    return MonoSheet(
      title: 'Comments',
      count: comments.length,
      footer: MonoComposer(label: 'Add a comment', controller: _text, focusNode: _field, onSend: _send),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.mono.space.x5,
        children: [
          for (final comment in comments)
            _CommentRow(
              comment,
              key: comment == comments.last ? _last : null,
              isSeller: comment.name == widget.shop.name,
              onLike: () => setState(() => comment.isLiked = !comment.isLiked),
              onReply: () => _reply(comment),
            ),
        ],
      ),
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow(this.comment, {super.key, required this.isSeller, required this.onLike, required this.onReply});

  final Comment comment;
  final bool isSeller;
  final VoidCallback onLike;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final likes = comment.likes + (comment.isLiked ? 1 : 0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: mono.space.x3,
      children: [
        MonoAvatar(
          name: comment.name,
          kind: isSeller ? MonoAvatarKind.organization : MonoAvatarKind.person,
          decorative: true,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: mono.space.x1,
            children: [
              Wrap(
                spacing: mono.space.x2,
                runSpacing: mono.space.x1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MonoText(comment.name, size: MonoTextSize.small, strong: true),
                  if (isSeller) const MonoBadge('Seller', tone: MonoTone.info),
                  MonoText(comment.age, size: MonoTextSize.small, color: MonoTextColor.muted),
                ],
              ),
              MonoText(comment.text),
              MonoTextLink(
                'Reply',
                size: MonoTextSize.small,
                color: MonoTextLinkColor.secondary,
                semanticLabel: 'Reply to ${comment.name}',
                onPressed: onReply,
              ),
            ],
          ),
        ),
        Column(
          children: [
            MonoIconButton(
              label: 'Like the comment of ${comment.name}',
              icon: const MonoIcon(MonoIcons.save),
              pressedIcon: const MonoIcon(MonoIcons.saveFilled),
              pressed: comment.isLiked,
              onPressed: onLike,
            ),
            if (likes > 0) MonoText('$likes', size: MonoTextSize.small, color: MonoTextColor.muted, tabular: true),
          ],
        ),
      ],
    );
  }
}
