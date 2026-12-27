import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import 'product_photo.dart';
import 'shop.dart';

/// The form of a product, or of a new one. On a phone, the description opens the editor for the full screen. Back with a change
/// asks first.
class EditProductScreen extends StatefulWidget {
  const EditProductScreen(this.shop, {super.key, this.product, this.backTo});

  final Shop shop;

  /// The product, or null for a new one.
  final Product? product;
  final String? backTo;

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  final MonoFormController _form = MonoFormController();
  late ProductPhoto? _photo = widget.product?.photo;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final leaves = await showMonoDialog(
      context: context,
      title: 'Leave with no save?',
      description: 'Your changes go away.',
      confirmLabel: 'Leave',
      cancelLabel: 'Continue to edit',
      variant: MonoDialogVariant.destructive,
    );
    if (leaves && mounted) Navigator.pop(context);
  }

  Future<void> _selectPhoto() async {
    final photo = await showMonoSheet<ProductPhoto>(
      context: context,
      title: 'Select a photo',
      builder: (context) => MonoCardGrid(
        columns: 3,
        minWidth: 90,
        children: [
          for (final photo in ProductPhoto.values)
            MonoCard.button(
              semanticLabel: 'Photo of the ${photo.name}',
              onPressed: () => Navigator.pop(context, photo),
              children: [
                MonoCardMedia(
                  child: ProductImage(photo, alt: '', radius: MonoImageFrameRadius.none),
                ),
              ],
            ),
        ],
      ),
    );
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  Future<MonoFormErrors?> _save(MonoFormData data) async {
    // A product needs a photo. The form continues when the user selects one.
    if (_photo == null) await _selectPhoto();
    final photo = _photo;
    if (photo == null) return MonoForm.stopped;
    // The time of a server.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return null;
    final name = data['name']! as String, material = data['material']! as String;
    final price = data['price']! as int, description = data['description']! as String;
    final isActive = data['isActive'] != null;
    widget.shop.update(() {
      final product = widget.product;
      if (product == null) {
        widget.shop.products.insert(0, Product(name, material, price, photo, description, isActive: isActive));
      } else {
        product
          ..name = name
          ..material = material
          ..price = price
          ..photo = photo
          ..description = description
          ..isActive = isActive;
      }
    });
    MonoToasts.of(context).show(title: widget.product == null ? '$name is in the shop' : 'Changes saved');
    // The user can go back while the changes are on their way.
    if (ModalRoute.of(context)!.isCurrent) Navigator.pop(context);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    return ListenableBuilder(
      listenable: _form,
      builder: (context, child) => PopScope(
        canPop: !_form.isChanged && _photo == product?.photo,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _ask();
        },
        child: child!,
      ),
      child: MonoPageBody(
        appBar: MonoAppBar.detail(title: product == null ? 'New product' : 'Edit product', backTo: widget.backTo),
        maxWidth: mono.size.formMaxWidth,
        scrolls: false,
        child: MonoForm(
          controller: _form,
          submitLabel: product == null ? 'Add to the shop' : 'Save',
          padding: EdgeInsets.only(top: mono.space.x4),
          onSubmit: _save,
          children: [
            Wrap(
              spacing: mono.space.x4,
              runSpacing: mono.space.x2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_photo case final photo?)
                  SizedBox.square(
                    dimension: 88,
                    child: ProductImage(photo, alt: 'Photo of the product', radius: MonoImageFrameRadius.md),
                  ),
                MonoButton(
                  variant: MonoButtonVariant.outline,
                  onPressed: _selectPhoto,
                  child: Text(_photo == null ? 'Select a photo' : 'Change the photo'),
                ),
              ],
            ),
            MonoTextField(
              label: 'Name',
              name: 'name',
              initialValue: product?.name,
              isRequired: true,
              validator: MonoValidators.notEmpty('Enter the name of the product.'),
            ),
            MonoTextField(label: 'Material', name: 'material', optional: true, initialValue: product?.material),
            MonoMoneyField(
              label: 'Price',
              name: 'price',
              currency: currency,
              initialValue: product?.price,
              isRequired: true,
              validator: MonoValidators.notEmpty('Enter the price.'),
            ),
            MonoRichTextEditor(
              label: 'Description',
              name: 'description',
              help: 'Tell the material, the size, and the care.',
              initialValue: product?.description,
              limit: 1000,
            ),
            MonoSwitch(label: 'Show in the shop', name: 'isActive', initialValue: product?.isActive ?? true),
          ],
        ),
      ),
    );
  }
}
