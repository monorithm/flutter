import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'shop.dart';

/// A comment below a video.
final class Comment {
  Comment(this.name, this.age, this.text, this.likes, {this.isSeller = false});

  final String name;
  final String age;
  final String text;
  int likes;
  final bool isSeller;
  bool isLiked = false;
}

/// The comments of the video. The sheet and the page read the same object.
class Comments extends ChangeNotifier {
  final List<Comment> list = [
    Comment('Sam Rivera', '2 h', 'The colors are beautiful. Is the blue bag also available in a large size?', 24),
    Comment(shopName, '2 h', 'Yes. The large blue bag will be in the shop on Friday.', 31, isSeller: true),
    Comment('Alex Kim', '1 h', 'I bought one last month. The quality is very good.', 18),
    Comment('Robin Meyer', '1 h', 'How long does the delivery to Hamburg take?', 6),
    Comment(shopName, '58 min', 'Two to three days. Pickup in the shop is on the same day.', 12, isSeller: true),
    Comment('Noa Lind', '45 min', 'Can I pay with a card at the pickup?', 3),
    Comment('Kai Moreau', '40 min', 'This is the bag from the video last week. So good.', 9),
    Comment('Jo Silva', '32 min', 'Do you also make baskets for a market?', 2),
    Comment('Mika Berg', '28 min', 'The handle in the third photo looks very strong.', 5),
    Comment('Lou Garnier', '20 min', 'Saved it for a birthday.', 7),
    Comment('Toni Weber', '14 min', 'Please show the inside of the bag in the next video.', 4),
    Comment('Sasha Novak', '9 min', 'Is the price the same for the green one?', 1),
  ];

  void like(Comment comment) {
    comment.isLiked = !comment.isLiked;
    comment.likes += comment.isLiked ? 1 : -1;
    notifyListeners();
  }

  void add(String text) {
    list.insert(0, Comment('You', 'Now', text, 0));
    notifyListeners();
  }
}

/// A video that fills the screen, with its comments in a sheet.
class CommentsScreen extends StatefulWidget {
  const CommentsScreen({super.key});

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final Comments _comments = Comments();
  bool _isSaved = false;

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  void _open() => showMonoSheet<void>(
    context: context,
    title: 'Comments',
    count: _comments.list.length,
    builder: (context) => ListenableBuilder(
      listenable: _comments,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.mono.space.x5,
        children: [for (final comment in _comments.list) _CommentRow(comment, onLike: () => _comments.like(comment))],
      ),
    ),
    footerBuilder: (context) => _Writer(onSend: _comments.add),
  );

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final padding = MediaQuery.paddingOf(context);
    // A video is dark in the two themes, thus the controls on it have the dark theme.
    return MonoTheme(
      brightness: Brightness.dark,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(image: Product.bag.photo, fit: BoxFit.cover, excludeFromSemantics: true),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                  stops: [0, 0.2, 0.5, 1],
                ),
              ),
            ),
            PositionedDirectional(
              top: padding.top,
              start: mono.space.x2,
              child: MonoIconButton(
                label: 'Back',
                icon: const MonoIcon(MonoIcons.back),
                onPressed: () => Navigator.maybePop(context),
              ),
            ),
            PositionedDirectional(
              end: mono.space.x2,
              bottom: padding.bottom + mono.space.x6,
              child: ListenableBuilder(
                listenable: _comments,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: mono.space.x3,
                  children: [
                    _Action(
                      count: 1204 + (_isSaved ? 1 : 0),
                      child: MonoIconButton(
                        label: 'Save',
                        size: MonoButtonSize.lg,
                        icon: const MonoIcon(MonoIcons.save),
                        pressedIcon: const MonoIcon(MonoIcons.saveFilled),
                        pressed: _isSaved,
                        onPressed: () => setState(() => _isSaved = !_isSaved),
                      ),
                    ),
                    _Action(
                      count: _comments.list.length,
                      child: MonoIconButton(
                        label: 'Comments',
                        size: MonoButtonSize.lg,
                        icon: const MonoIcon(MonoIcons.comment),
                        onPressed: _open,
                      ),
                    ),
                    MonoIconButton(
                      label: 'Share',
                      size: MonoButtonSize.lg,
                      icon: const MonoIcon(MonoIcons.share),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              start: mono.space.x4,
              end: mono.space.x16 + mono.space.x4,
              bottom: padding.bottom + mono.space.x6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: mono.space.x3,
                children: [
                  const MonoIdentityLine(name: shopName, kind: MonoAvatarKind.organization, verified: true),
                  const MonoText('New woven pieces are in the shop.'),
                  MonoText.rich([
                    MonoSpan(Product.bag.title, strong: true),
                    const MonoSpan(' \u00b7 '),
                    MonoSpan(price(context, Product.bag.price), tabular: true),
                  ], size: MonoTextSize.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A control on the video with its number below it.
class _Action extends StatelessWidget {
  const _Action({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      child,
      MonoText(MonoFormats.of(context).compact(count), size: MonoTextSize.small, tabular: true),
    ],
  );
}

class _CommentRow extends StatelessWidget {
  const _CommentRow(this.comment, {required this.onLike});

  final Comment comment;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: mono.space.x3,
      children: [
        MonoAvatar(
          name: comment.name,
          kind: comment.isSeller ? MonoAvatarKind.organization : MonoAvatarKind.person,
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
                  if (comment.isSeller) const MonoBadge('Seller'),
                  MonoText(comment.age, size: MonoTextSize.small, color: MonoTextColor.muted),
                ],
              ),
              MonoText(comment.text),
              MonoTextLink(
                'Reply',
                size: MonoTextSize.small,
                color: MonoTextLinkColor.secondary,
                semanticLabel: 'Reply to ${comment.name}',
                onPressed: () {},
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
            if (comment.likes > 0)
              MonoText('${comment.likes}', size: MonoTextSize.small, color: MonoTextColor.muted, tabular: true),
          ],
        ),
      ],
    );
  }
}

/// The field for a new comment. The composer of the package takes its place when it is there.
class _Writer extends StatefulWidget {
  const _Writer({required this.onSend});

  final ValueChanged<String> onSend;

  @override
  State<_Writer> createState() => _WriterState();
}

class _WriterState extends State<_Writer> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: context.mono.space.x2,
    children: [
      Expanded(
        child: MonoTextField(
          label: 'Add a comment',
          type: MonoTextFieldType.message,
          controller: _text,
          onSubmitted: (_) => _send(),
        ),
      ),
      ListenableBuilder(
        listenable: _text,
        builder: (context, _) => MonoIconButton(
          variant: MonoIconButtonVariant.primary,
          label: 'Send',
          icon: const MonoIcon(MonoIcons.send),
          disabledReason: 'Write a comment first.',
          onPressed: _text.text.trim().isEmpty ? null : _send,
        ),
      ),
    ],
  );
}
