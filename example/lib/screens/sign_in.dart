import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import 'shop.dart';
import 'shop_parts.dart';

/// The sign-in: the phone number, and then the code of the SMS. It closes with the result true.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, this.order});

  /// The order that waits for the sign-in, or null.
  final Amounts? order;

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
    if (!ModalRoute.of(context)!.isCurrent) return;
    await Navigator.push(
      context,
      MonoPageRoute<void>(
        builder: (context) =>
            _CodeScreen(number: MonoPhoneField.format(number, locale: Localizations.localeOf(context))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return MonoPageBody(
      appBar: MonoAppBar.cover(
        onClose: () => Navigator.maybePop(context),
        end: [MonoTextLink('Help', color: MonoTextLinkColor.secondary, onPressed: () => _read(context, 'Help', _help))],
      ),
      actionBar: MonoActionBar(
        primary: MonoButton(
          variant: MonoButtonVariant.primary,
          loading: _isSending,
          loadingLabel: 'Sending the code',
          disabledReason: 'Enter your phone number first.',
          onPressed: _number == null ? null : _send,
          child: const Text('Send code'),
        ),
      ),
      maxWidth: mono.size.formMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: mono.space.x6,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: mono.space.x3,
            children: const [
              MonoAvatar(name: 'Sample shop', kind: MonoAvatarKind.organization, decorative: true),
              MonoHeading('Sign in or create an account', level: 1),
              MonoText(
                'Enter your phone number. We send you a code by SMS. You do not need a password.',
                color: MonoTextColor.secondary,
              ),
            ],
          ),
          if (widget.order case final order?)
            MonoAlert(
              title: 'Sign in to place your order',
              text: '${order.lines.map((line) => line.product.name).join(', ')} \u00b7 ${price(context, order.total)}',
            ),
          MonoPhoneField(
            label: 'Phone number',
            defaultCountry: 'DE',
            help: 'Other users cannot see your number.',
            textInputAction: TextInputAction.send,
            onChanged: (value) => setState(() => _number = value),
            onSubmitted: (_) => _send(),
          ),
          MonoText.rich(
            [
              const MonoSpan('When you continue, you accept the '),
              MonoSpan.link('Terms', onPressed: () => _read(context, 'Terms', _terms)),
              const MonoSpan(' and the '),
              MonoSpan.link('Privacy Policy', onPressed: () => _read(context, 'Privacy Policy', _privacy)),
              const MonoSpan('.'),
            ],
            size: MonoTextSize.small,
            color: MonoTextColor.muted,
          ),
        ],
      ),
    );
  }
}

/// Shows a text in a sheet.
void _read(BuildContext context, String title, String markdown) =>
    showMonoSheet<void>(context: context, title: title, builder: (_) => MonoProse(markdown));

const _help =
    'We send the code to your phone in some seconds.\n\n'
    '- Look at the country before the number.\n'
    '- The phone must have a connection to its network.\n'
    '- A code is good for 10 minutes. You can get a new one on the next page.';

const _terms =
    'These are the terms of this demo.\n\n'
    '1. You buy from the shop, and not from the app.\n'
    '2. You can send a product back in 14 days.\n'
    '3. The demo takes no money and sends no product.';

const _privacy =
    'The demo keeps no data.\n\n'
    '- Your number stays on this device, and only while the app is open.\n'
    '- Other users cannot see your number.';

/// The second step: the code of the SMS.
class _CodeScreen extends StatefulWidget {
  const _CodeScreen({required this.number});

  final String number;

  @override
  State<_CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<_CodeScreen> {
  static const _code = '123456';

  String? _error;

  bool _check(String code) {
    if (code == _code) {
      Navigator.of(context)
        ..pop()
        ..pop(true);
      return true;
    }
    setState(() => _error = 'This code is not correct. Look at the SMS again.');
    return false;
  }

  @override
  Widget build(BuildContext context) => MonoPageBody(
    appBar: const MonoAppBar.detail(title: 'Enter the code', backTo: 'Phone number'),
    maxWidth: context.mono.size.formMaxWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: context.mono.space.x5,
      children: [
        MonoText.rich([
          const MonoSpan('We sent a code with 6 digits to '),
          MonoSpan(widget.number, strong: true, tabular: true),
          const MonoSpan('.'),
        ], color: MonoTextColor.secondary),
        MonoCodeEntry(
          label: 'Code',
          autofocus: true,
          help: 'The code of this demo is $_code.',
          error: _error,
          onChanged: (_) => _error == null ? null : setState(() => _error = null),
          onComplete: _check,
        ),
        MonoTextLink(
          'Send a new code',
          onPressed: () => MonoToasts.of(context).show(title: 'We sent a new code', text: widget.number),
        ),
      ],
    ),
  );
}
