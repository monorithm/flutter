import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(title: 'Form', group: GalleryGroup.inputs, builder: (context) => const _Page());

String? _email(String value) => value.contains('@') ? null : 'Enter an email address, for example name@example.com.';

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  String? _status;

  Future<MonoFormErrors?> _save(MonoFormData data) async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    // The server refuses this name.
    if (data['name'] == 'Alex Kim') return {'name': 'A different account has this name. Enter the name of the owner.'};
    if (mounted) setState(() => _status = 'Saved');
    return null;
  }

  Future<MonoFormErrors?> _refuse(MonoFormData data) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return {'offer': 'The offer ended on 15 November. Load the page again to see the new price.'};
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'Sections, different types of fields, and errors',
        children: [
          MonoForm(
            semanticLabel: 'Payout account',
            submitLabel: 'Save account',
            status: _status,
            secondary: [MonoButton(variant: MonoButtonVariant.ghost, onPressed: () {}, child: const Text('Cancel'))],
            onSubmit: _save,
            children: [
              MonoFormSection(
                title: 'Payout account',
                description: 'The payouts go to this account.',
                children: [
                  MonoTextField(
                    label: 'Name on the account',
                    name: 'name',
                    help: 'Alex Kim gets an error from the server',
                    isRequired: true,
                    validator: MonoValidators.notEmpty('Enter the name as it is on the documents.'),
                  ),
                  const MonoTextField(label: 'Email', name: 'email', type: MonoTextFieldType.email, validator: _email),
                ],
              ),
              MonoFormSection(
                title: 'Delivery',
                description: 'The plan starts at the next payout.',
                children: [
                  MonoRadioGroup<String>(
                    label: 'Plan',
                    name: 'plan',
                    isRequired: true,
                    validator: MonoValidators.notEmpty('Select a plan.'),
                    options: const [
                      MonoRadioGroupOption(value: 'week', label: 'Each week'),
                      MonoRadioGroupOption(value: 'month', label: 'Each month'),
                    ],
                  ),
                  MonoCheckbox(
                    label: 'The account is in my name',
                    name: 'owner',
                    isRequired: true,
                    validator: MonoValidators.notEmpty('Confirm that the account is in your name.'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'A field that the app draws',
        children: [
          MonoForm(
            submitLabel: 'Send',
            onSubmit: (_) => null,
            children: [
              MonoFormField<int>(
                label: 'Rating',
                name: 'rating',
                help: 'Five stars are the best',
                isRequired: true,
                validator: MonoValidators.notEmpty('Select the number of stars'),
                builder: (context, field) => Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      MonoIconButton(
                        label: '$star of 5',
                        icon: MonoIcon(
                          MonoIcons.star,
                          color: star <= (field.value ?? 0) ? context.mono.color.accent : null,
                        ),
                        pressed: star == field.value,
                        onPressed: () => field.didChange(star),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'An error with no field',
        children: [
          MonoForm(
            submitLabel: 'Send request',
            loadingLabel: 'Sending',
            onSubmit: _refuse,
            children: const [
              MonoTextField(label: 'Subject', name: 'subject', initialValue: 'A question about the price'),
              MonoTextField.multiline(label: 'Message', name: 'message', optional: true, minLines: 3),
            ],
          ),
        ],
      ),
    ],
  );
}
