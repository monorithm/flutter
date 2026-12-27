import 'package:flutter/services.dart';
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
  /// The number in E.164, or null while it is not complete.
  String? _number;
  bool _isSending = false;

  Future<void> _send() async {
    final number = _number;
    if (number == null || _isSending) return;
    setState(() => _isSending = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _isSending = false);
    // The user can close the page while the code goes out.
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    await Navigator.push(
      context,
      MonoPageRoute<void>(
        builder: (_) => _CodeScreen(
          number: MonoPhoneField.format(number, locale: Localizations.localeOf(context)),
          onSignedIn: widget.onSignedIn,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _CloseBar(),
        Expanded(
          child: ScreenBody(
            bar: MonoActionBar(
              primary: MonoButton(
                variant: MonoButtonVariant.primary,
                size: MonoButtonSize.lg,
                loading: _isSending,
                loadingLabel: 'Sending the code',
                disabledReason: 'Enter your phone number first.',
                onPressed: _number == null ? null : _send,
                child: const Text('Send code'),
              ),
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
              if (product != null)
                MonoAlert(
                  title: 'Sign in to buy ${product.title}',
                  text: 'After the sign-in, you go back to the product.',
                ),
              MonoPhoneField(
                label: 'Phone number',
                defaultCountry: 'DE',
                help: 'Other users cannot see your number.',
                textInputAction: TextInputAction.send,
                onChanged: (value) => setState(() => _number = value),
                onSubmitted: (_) => _send(),
              ),
              const _Legal(),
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
      padding: EdgeInsets.only(left: safe.left, top: safe.top, right: safe.right),
      child: Container(
        padding: EdgeInsetsDirectional.only(start: mono.space.x2, end: mono.space.x4),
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
