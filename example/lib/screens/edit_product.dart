import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import 'product.dart';
import 'screen_parts.dart';
import 'shop.dart';

/// The form of a product. On a phone, the description opens the editor for the full screen. Back with a change asks first.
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

  final MonoFormController _form = MonoFormController();

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final leaves = await showMonoDialog(
      context: context,
      title: 'Leave with no save?',
      description: 'The changes of this product go away.',
      confirmLabel: 'Leave',
      cancelLabel: 'Continue to edit',
      variant: MonoDialogVariant.destructive,
    );
    if (leaves && mounted) Navigator.pop(context);
  }

  Future<MonoFormErrors?> _save(MonoFormData data) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return null;
    MonoToasts.of(context).show(tone: MonoToastTone.success, title: 'Changes saved');
    // The user can go back while the changes are on their way.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context);
    return null;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (context, child) => PopScope(
      canPop: !_form.isChanged,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _ask();
      },
      child: child!,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.detail(title: 'Edit the product', backTo: widget.backTo),
        Expanded(
          child: ScreenColumn(
            child: MonoForm(
              controller: _form,
              padding: EdgeInsets.only(top: context.mono.space.x5),
              onSubmit: _save,
              children: [
                Wrap(
                  spacing: context.mono.space.x4,
                  runSpacing: context.mono.space.x2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox.square(
                      dimension: 88,
                      child: ProductImage(widget.product, isShared: false, radius: MonoImageFrameRadius.md),
                    ),
                    MonoButton(
                      variant: MonoButtonVariant.outline,
                      onPressed: () {},
                      child: const Text('Change the photo'),
                    ),
                  ],
                ),
                MonoTextField(
                  label: 'Name',
                  name: 'name',
                  initialValue: widget.product.title,
                  validator: (value) => value.trim().isEmpty ? 'Enter the name of the product.' : null,
                ),
                MonoMoneyField(label: 'Price', name: 'price', currency: currency, initialValue: widget.product.price),
                const MonoRichTextEditor(
                  label: 'Description',
                  name: 'description',
                  help: 'Tell the material, the size, and the care.',
                  initialValue: _description,
                  limit: 1000,
                ),
                const MonoSwitch(label: 'Show in the shop', name: 'isActive', initialValue: true),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
