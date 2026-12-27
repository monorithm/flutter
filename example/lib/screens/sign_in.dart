import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'screen_parts.dart';
import 'shop.dart';

/// The first step of the sign-in: the phone number.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.product, required this.onSignedIn});

  /// The product that the user wants to buy, or null.
  final Product? product;

  /// The user is signed in. The context is the one of the last step.
  final ValueChanged<BuildContext> onSignedIn;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static const _code = '+49';

  String _number = '';
  bool _isSending = false;

  static String _digits(String text) => text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0'), '');

  static String? _validate(String text) {
    final count = _digits(text).length;
    return count >= 6 && count <= 11 ? null : 'Enter 6 to 11 digits after $_code. For example, 30 123456.';
  }

  Future<void> _send() async {
    setState(() => _isSending = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _isSending = false);
    await Navigator.push(
      context,
      MonoPageRoute<void>(
        builder: (_) => _CodeScreen(
          number: '$_code ${_number.trim().replaceFirst(RegExp('^0'), '')}',
          onSignedIn: widget.onSignedIn,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    // With a large text or a low window, the action keeps its place and the legal text scrolls with the content.
    final isTight = MediaQuery.textScalerOf(context).scale(1) > 1.3 || MediaQuery.sizeOf(context).height < 640;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _CloseBar(),
        Expanded(
          child: ScreenBody(
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: mono.space.x4,
              children: [
                MonoButton(
                  variant: MonoButtonVariant.primary,
                  size: MonoButtonSize.lg,
                  block: true,
                  loading: _isSending,
                  loadingLabel: 'Sending the code',
                  disabledReason: 'Enter your phone number first.',
                  onPressed: _validate(_number) == null ? _send : null,
                  child: const Text('Send code'),
                ),
                if (!isTight) const _Legal(),
              ],
            ),
            gap: mono.space.x6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: mono.space.x3,
                children: [
                  const MonoAvatar(name: shopName, kind: MonoAvatarKind.organization, decorative: true),
                  const MonoHeading('Sign in or create an account', level: 1),
                  const MonoText(
                    'Enter your phone number. $shopName sends you a code by SMS. You do not need a password.',
                    color: MonoTextColor.secondary,
                  ),
                ],
              ),
              if (product != null) _BuyNotice(product),
              MonoTextField(
                label: 'Phone number',
                type: MonoTextFieldType.phone,
                prefix: _code,
                placeholder: '30 123456',
                help: 'Other users cannot see your number.',
                validator: _validate,
                onChanged: (value) => setState(() => _number = value),
                onSubmitted: (value) => _validate(value) == null ? _send() : null,
              ),
              if (isTight) const _Legal(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Legal extends StatelessWidget {
  const _Legal();

  @override
  Widget build(BuildContext context) => MonoText.rich(
    [
      const MonoSpan('When you continue, you accept the '),
      MonoSpan.link('Terms', onPressed: () {}),
      const MonoSpan(' and the '),
      MonoSpan.link('Privacy Policy', onPressed: () {}),
      const MonoSpan('.'),
    ],
    size: MonoTextSize.small,
    color: MonoTextColor.muted,
    align: TextAlign.center,
  );
}

/// The bar of a screen that covers the page before: Close, and Help.
class _CloseBar extends StatelessWidget {
  const _CloseBar();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final safe = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(mono.space.x2 + safe.left, safe.top, mono.space.x4 + safe.right, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mono.size.header),
        child: Row(
          children: [
            MonoIconButton(
              label: 'Close',
              icon: const MonoIcon(MonoIcons.close),
              onPressed: () => Navigator.maybePop(context),
            ),
            const Spacer(),
            MonoTextLink('Help', color: MonoTextLinkColor.secondary, onPressed: () {}),
          ],
        ),
      ),
    );
  }
}

/// Tells what comes after the sign-in. An alert takes its place when the package has it.
class _BuyNotice extends StatelessWidget {
  const _BuyNotice(this.product);

  final Product product;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return DecoratedBox(
      decoration: BoxDecoration(color: mono.color.accentSoft, borderRadius: BorderRadius.circular(mono.radius.lg)),
      child: Padding(
        padding: EdgeInsets.all(mono.space.x3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: mono.space.x3,
          children: [
            MonoIcon(MonoIcons.bag, color: mono.color.accentText),
            Expanded(
              child: MonoText.rich([
                const MonoSpan('Sign in to buy '),
                MonoSpan(product.title, strong: true),
                const MonoSpan('. After sign-in, you go back to the product.'),
              ], size: MonoTextSize.small),
            ),
          ],
        ),
      ),
    );
  }
}

/// The second step: the code of the SMS. The sample code is 123456.
class _CodeScreen extends StatefulWidget {
  const _CodeScreen({required this.number, required this.onSignedIn});

  final String number;
  final ValueChanged<BuildContext> onSignedIn;

  @override
  State<_CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<_CodeScreen> {
  String? _error;

  bool _check(String code) {
    final isCorrect = code == '123456';
    isCorrect
        ? widget.onSignedIn(context)
        : setState(() => _error = 'This code is not correct. The sample code is 123456.');
    return isCorrect;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const MonoAppBar.detail(title: 'Enter the code', backTo: 'Phone number'),
      Expanded(
        child: ScreenBody(
          children: [
            MonoText.rich([
              const MonoSpan('We sent a code with 6 digits to '),
              MonoSpan(widget.number, strong: true, tabular: true),
              const MonoSpan('.'),
            ], color: MonoTextColor.secondary),
            MonoCodeEntry(
              label: 'Code',
              autofocus: true,
              help: 'The sample code is 123456.',
              error: _error,
              onChanged: (_) => _error == null ? null : setState(() => _error = null),
              onComplete: _check,
            ),
          ],
        ),
      ),
    ],
  );
}
