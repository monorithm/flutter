import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Text field',
  group: GalleryGroup.inputs,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'States',
        children: _column(context, const [
          MonoTextField(label: 'Name', placeholder: 'Your full name', help: 'As it is on your documents'),
          MonoTextField(label: 'Nickname', optional: true, initialValue: 'Sam', startIcon: MonoIcon(MonoIcons.user)),
          MonoTextField(
            label: 'Email',
            type: MonoTextFieldType.email,
            initialValue: 'sam@example',
            error: 'Add the last part of the address, for example .com',
          ),
          MonoTextField(
            label: 'Username',
            type: MonoTextFieldType.username,
            initialValue: 'sam',
            warning: 'A user with a similar name exists',
          ),
          MonoTextField(label: 'Account number', initialValue: '0042', readOnly: true),
          MonoTextField(
            label: 'Region',
            initialValue: 'North',
            enabled: false,
            disabledReason: 'The region comes from your account',
          ),
        ]),
      ),
      GallerySection(
        title: 'Types',
        children: _column(context, const [
          MonoTextField(label: 'Search', type: MonoTextFieldType.search, placeholder: 'Find an item', hint: '/'),
          MonoTextField(label: 'Website', prefix: 'https://', placeholder: 'example.com'),
          MonoTextField(label: 'Price', type: MonoTextFieldType.amount, currency: 'EUR', locale: Locale('en', 'IE')),
          MonoTextField(label: 'Password', type: MonoTextFieldType.password),
          MonoTextField(label: 'Phone', type: MonoTextFieldType.phone),
        ]),
      ),
      GallerySection(
        title: 'Money',
        children: _column(context, const [
          MonoMoneyField(
            label: 'Price',
            currency: 'EUR',
            locale: Locale('en', 'IE'),
            initialValue: 123450,
            help: 'Type 25,50 or 25.50: the two are the same amount',
          ),
          MonoMoneyField(
            label: 'Price, German format',
            currency: 'EUR',
            locale: Locale('de', 'DE'),
            initialValue: 123450,
          ),
          MonoMoneyField(
            label: 'Price, Arabic digits',
            currency: 'EGP',
            locale: Locale('ar', 'EG'),
            initialValue: 123450,
          ),
          MonoMoneyField(
            label: 'Price with no decimals',
            currency: 'JPY',
            locale: Locale('ja', 'JP'),
            initialValue: 1500,
          ),
        ]),
      ),
      GallerySection(
        title: 'Validation',
        children: _column(context, [
          MonoTextField(
            label: 'Code of the item',
            help: 'Three letters or more',
            validator: (value) => value.isNotEmpty && value.length < 3 ? 'Type three letters or more' : null,
          ),
        ]),
      ),
      GallerySection(
        title: 'Multi-line',
        children: _column(context, const [
          MonoTextField.multiline(
            label: 'Description',
            minLines: 4,
            limit: 120,
            counterFrom: 0,
            initialValue: 'A light bag for each day.',
          ),
        ]),
      ),
    ],
  ),
);

List<Widget> _column(BuildContext context, List<Widget> fields) => [
  Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.mono.space.fieldGap, children: fields),
];
