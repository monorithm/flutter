import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';
import 'package:monorithm_ui/rich_text.dart';

import 'product_photo.dart';
import 'shop.dart';
import 'shop_parts.dart';

/// The page of a product. Its button opens the sheet with the options.
class ProductScreen extends StatefulWidget {
  const ProductScreen(this.shop, this.product, {super.key, this.backTo});

  final Shop shop;
  final Product product;
  final String? backTo;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  bool _isSaved = false;

  Future<void> _choose() async {
    final choice = await showMonoSheet<_Choice>(
      context: context,
      initialSnap: MonoSheetSnap.full,
      builder: (_) => _OptionsSheet(widget.shop, widget.product),
    );
    if (choice == null || !mounted) return;
    if (choice.buys) {
      await buy(context, widget.shop, choice.amounts);
    } else {
      widget.shop.update(() => widget.shop.cart.addAll(choice.amounts.lines));
      MonoToasts.of(context).show(title: 'Added to the cart', text: widget.product.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    final photo = ProductImage(product.photo, alt: '${product.name}, ${product.material}', tag: product);
    final button = MonoButton(
      variant: MonoButtonVariant.primary,
      onPressed: _choose,
      child: const Text('Choose the options'),
    );
    // On a phone, the button is always at the bottom edge. In a wider window, it is next to the photo.
    final isPhone = MonoWindow.of(context).layout == MonoLayout.phone;
    final information = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: mono.space.x3,
      children: [
        MonoIdentityLine(name: widget.shop.name, kind: MonoAvatarKind.organization, verified: true),
        MonoHeading('${product.name}, ${product.material.toLowerCase()}', level: 2, size: MonoTextSize.title2),
        Wrap(
          spacing: mono.space.x3,
          runSpacing: mono.space.x1,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MonoText(price(context, product.price), size: MonoTextSize.title3, tabular: true),
            const MonoBadge('In stock', tone: MonoTone.success),
          ],
        ),
        MonoProse(product.description),
        if (!isPhone) button,
      ],
    );
    return MonoPageBody(
      appBar: MonoAppBar.detail(
        title: product.name,
        backTo: widget.backTo,
        end: [
          MonoIconButton(
            label: 'Share',
            icon: const MonoIcon(MonoIcons.share),
            onPressed: () => share(context, 'products/${product.photo.name}'),
          ),
          MonoIconButton(
            label: 'Save',
            icon: const MonoIcon(MonoIcons.save),
            pressedIcon: const MonoIcon(MonoIcons.saveFilled),
            pressed: _isSaved,
            onPressed: () => setState(() => _isSaved = !_isSaved),
          ),
        ],
      ),
      actionBar: isPhone ? MonoActionBar(primary: button) : null,
      maxWidth: 960,
      child: isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: mono.space.x5,
              children: [photo, information],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: mono.space.x8,
              children: [
                Expanded(child: photo),
                Expanded(child: information),
              ],
            ),
    );
  }
}

/// The options that the user selected, and if the user wants to buy now or later.
typedef _Choice = ({Amounts amounts, bool buys});

class _OptionsSheet extends StatefulWidget {
  const _OptionsSheet(this.shop, this.product);

  final Shop shop;
  final Product product;

  @override
  State<_OptionsSheet> createState() => _OptionsSheetState();
}

class _OptionsSheetState extends State<_OptionsSheet> {
  static const _sizes = ['Small', 'Medium', 'Large', 'Extra large'];

  String _size = 'Medium';
  int _count = 1;
  Delivery _delivery = Delivery.standard;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    final amounts = Amounts([
      OrderLine(product, size: product.hasSizes ? _size : null, count: _count),
    ], delivery: _delivery);
    return MonoSheet(
      title: product.name,
      header: Row(
        spacing: mono.space.x3,
        children: [
          ProductThumbnail(product.photo, size: 56),
          Expanded(
            child: MonoText.rich([
              MonoSpan(price(context, product.price), tabular: true),
              const MonoSpan(' \u00b7 '),
              const MonoSpan('In stock', color: MonoTextColor.success),
            ], color: MonoTextColor.secondary),
          ),
        ],
      ),
      footer: MonoActionBar(
        layout: MonoActionBarLayout.stack,
        primary: MonoButton(
          variant: MonoButtonVariant.primary,
          onPressed: () => Navigator.pop(context, (amounts: amounts, buys: true)),
          child: Text('Buy now \u00b7 ${price(context, amounts.total)}'),
        ),
        secondary: [
          MonoButton(
            variant: MonoButtonVariant.outline,
            onPressed: () => Navigator.pop(context, (amounts: amounts, buys: false)),
            child: const Text('Add to cart'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: mono.space.x5,
        children: [
          if (product.hasSizes)
            MonoOptionGroup<String>(
              label: 'Size',
              value: _size,
              onChanged: (value) => setState(() => _size = value!),
              options: [
                for (final size in _sizes)
                  MonoOptionGroupOption(
                    value: size,
                    label: size,
                    enabled: size != _sizes.last,
                    disabledReason: '$size is not in stock.',
                  ),
              ],
              help: '${_sizes.last} is not in stock.',
            ),
          MonoStepper<int>(
            label: 'Quantity',
            min: 1,
            max: 9,
            value: _count,
            onChanged: (value) => setState(() => _count = value),
          ),
          DeliveryRow(widget.shop, value: _delivery, onChanged: (value) => setState(() => _delivery = value)),
          AmountList(amounts),
        ],
      ),
    );
  }
}
