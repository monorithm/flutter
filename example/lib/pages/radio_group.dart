import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Radio group',
  group: GalleryGroup.inputs,
  builder: (context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GallerySection(
        title: 'List',
        children: [
          MonoRadioGroup(
            label: 'Visibility',
            initialValue: 'team',
            options: [
              MonoRadioGroupOption(
                value: 'all',
                label: 'All people',
                description: 'Each person with the link can open it',
              ),
              MonoRadioGroupOption(value: 'team', label: 'My team'),
              MonoRadioGroupOption(
                value: 'me',
                label: 'Only me',
                enabled: false,
                disabledReason: 'A shared folder cannot be private',
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Cards',
        children: [
          MonoRadioGroup(
            label: 'Plan',
            variant: MonoRadioGroupVariant.cards,
            initialValue: 'month',
            options: [
              MonoRadioGroupOption(value: 'month', label: 'Monthly', description: 'Stop at any time', detail: r'$12'),
              MonoRadioGroupOption(value: 'year', label: 'Yearly', description: 'Two months free', detail: r'$120'),
              MonoRadioGroupOption(
                value: 'team',
                label: 'Team',
                detail: r'$400',
                enabled: false,
                disabledReason: 'Add two members first',
              ),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Help and error',
        children: [
          GalleryFields([
            MonoRadioGroup(
              label: 'Color',
              optional: true,
              help: 'You can change it later',
              options: [
                MonoRadioGroupOption(value: 'blue', label: 'Blue'),
                MonoRadioGroupOption(value: 'green', label: 'Green'),
              ],
            ),
            MonoRadioGroup(
              label: 'Size',
              isRequired: true,
              error: 'Select a size',
              options: [
                MonoRadioGroupOption(value: 's', label: 'Small'),
                MonoRadioGroupOption(value: 'm', label: 'Medium'),
                MonoRadioGroupOption(value: 'l', label: 'Large', enabled: false, disabledReason: 'Not in stock'),
              ],
            ),
            MonoRadioGroup(
              label: 'Delivery',
              variant: MonoRadioGroupVariant.cards,
              initialValue: 'post',
              error: 'Select a delivery method for this address',
              options: [
                MonoRadioGroupOption(value: 'post', label: 'Post', detail: r'$4'),
                MonoRadioGroupOption(value: 'pickup', label: 'Pickup', detail: 'Free'),
              ],
            ),
          ]),
        ],
      ),
      GallerySection(
        title: 'Delivery (the title is the name of the group)',
        children: [
          MonoRadioGroup(
            label: 'Delivery',
            labelHidden: true,
            initialValue: 'home',
            options: [
              MonoRadioGroupOption(value: 'home', label: 'Home'),
              MonoRadioGroupOption(value: 'shop', label: 'Shop'),
            ],
          ),
        ],
      ),
      GallerySection(
        title: 'Disabled',
        children: [
          MonoRadioGroup(
            label: 'Language',
            initialValue: 'en',
            enabled: false,
            disabledReason: 'Your organization controls this option',
            options: [
              MonoRadioGroupOption(value: 'en', label: 'English'),
              MonoRadioGroupOption(value: 'fr', label: 'French'),
            ],
          ),
        ],
      ),
    ],
  ),
);
