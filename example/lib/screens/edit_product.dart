import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import 'screen_parts.dart';
import 'shop.dart';

/// The form of a product. On a phone, the description opens the editor for the full screen.
class EditProductScreen extends StatefulWidget {
  const EditProductScreen(this.product, {super.key, this.backTo});

  final Product product;
  final String? backTo;

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  static const _description =
      'A **strong** bag for the market and for the beach.\n\n'
      '- Natural straw, *woven by hand*\n'
      '- Two handles from leather\n'
      '- 42 cm wide and 34 cm high\n\n'
      '> Keep the bag dry. A wet bag loses its form.';

  bool _isActive = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MonoAppBar.detail(title: 'Edit the product', backTo: widget.backTo),
      Expanded(
        child: ScreenBody(
          footer: MonoButton(
            variant: MonoButtonVariant.primary,
            size: MonoButtonSize.lg,
            block: true,
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Save'),
          ),
          children: [
            MonoTextField(label: 'Name', initialValue: widget.product.title),
            MonoMoneyField(label: 'Price', currency: currency, initialValue: widget.product.price),
            const MonoRichTextEditor(
              label: 'Description',
              help: 'Tell the material, the size, and the care.',
              initialValue: _description,
              limit: 1000,
            ),
            MonoSwitch(
              label: 'Show in the shop',
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
          ],
        ),
      ),
    ],
  );
}
