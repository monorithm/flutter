import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import 'screen_parts.dart';
import 'shop.dart';

/// The page of a product. Its button opens the sheet with the options.
class ProductScreen extends StatefulWidget {
  const ProductScreen(this.product, {super.key, this.backTo, required this.onBuy});

  final Product product;
  final String? backTo;

  /// The user wants to buy the product.
  final VoidCallback onBuy;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final ProductOptions _options = ProductOptions();
  bool _isSaved = false;

  @override
  void dispose() {
    _options.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final buys = await showProductOptions(context, widget.product, _options);
    if (buys ?? false) widget.onBuy();
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final product = widget.product;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoAppBar.detail(
          title: product.title,
          backTo: widget.backTo,
          end: [
            MonoIconButton(label: 'Share', icon: const MonoIcon(MonoIcons.share), onPressed: () {}),
            MonoIconButton(
              label: 'Save',
              icon: const MonoIcon(MonoIcons.save),
              pressedIcon: const MonoIcon(MonoIcons.saveFilled),
              pressed: _isSaved,
              onPressed: () => setState(() => _isSaved = !_isSaved),
            ),
          ],
        ),
        Expanded(
          child: ScreenBody(
            footer: MonoButton(
              variant: MonoButtonVariant.primary,
              size: MonoButtonSize.lg,
              block: true,
              onPressed: _choose,
              child: const Text('Choose the options'),
            ),
            children: [
              ProductImage(product),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: mono.space.x2,
                children: [
                  const MonoIdentityLine(name: shopName, kind: MonoAvatarKind.organization, verified: true),
                  MonoHeading(product.description, level: 2, size: MonoTextSize.title2),
                  MonoText(price(context, product.price), size: MonoTextSize.title2, strong: true, tabular: true),
                ],
              ),
              const MonoText(
                'Made by hand in a small workshop. Each piece is different in its color and in its size, by one centimeter '
                'or less.',
                color: MonoTextColor.secondary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The square photo of a product.
class ProductImage extends StatelessWidget {
  const ProductImage(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(context.mono.radius.lg),
      child: Image(image: product.photo, fit: BoxFit.cover, semanticLabel: product.title),
    ),
  );
}

/// The options of a product that the user selects. The content and the actions of the sheet read the same object.
class ProductOptions extends ChangeNotifier {
  String _size = 'M';
  int _count = 1;

  String get size => _size;
  set size(String value) {
    _size = value;
    notifyListeners();
  }

  int get count => _count;
  set count(int value) {
    _count = value;
    notifyListeners();
  }
}

/// Opens the options of [product]. True: the user wants to buy it now.
Future<bool?> showProductOptions(BuildContext context, Product product, ProductOptions options) => showMonoSheet<bool>(
  context: context,
  title: product.title,
  initialSnap: MonoSheetSnap.full,
  headerBuilder: (context) => Row(
    spacing: context.mono.space.x3,
    children: [
      SizedBox.square(dimension: 56, child: ExcludeSemantics(child: ProductImage(product))),
      Expanded(
        child: MonoText.rich([
          MonoSpan(price(context, product.price), tabular: true),
          const MonoSpan(' \u00b7 '),
          const MonoSpan('In stock', color: MonoTextColor.success),
        ], color: MonoTextColor.secondary),
      ),
    ],
  ),
  builder: (context) => ListenableBuilder(
    listenable: options,
    builder: (context, _) => _Options(product: product, options: options),
  ),
  footerBuilder: (context) => ListenableBuilder(
    listenable: options,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.mono.space.x2,
      children: [
        MonoButton(
          variant: MonoButtonVariant.primary,
          size: MonoButtonSize.lg,
          block: true,
          onPressed: () => Navigator.pop(context, true),
          child: Text('Buy now \u00b7 ${price(context, product.price * options.count)}'),
        ),
        MonoButton(
          variant: MonoButtonVariant.outline,
          size: MonoButtonSize.lg,
          block: true,
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Add to cart'),
        ),
      ],
    ),
  ),
);

class _Options extends StatelessWidget {
  const _Options({required this.product, required this.options});

  final Product product;
  final ProductOptions options;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: mono.space.x5,
      children: [
        MonoOptionGroup<String>(
          label: 'Size',
          help: 'Extra large is not in stock.',
          value: options.size,
          onChanged: (value) => options.size = value ?? options.size,
          options: const [
            MonoOptionGroupOption(value: 'S', label: 'Small'),
            MonoOptionGroupOption(value: 'M', label: 'Medium'),
            MonoOptionGroupOption(value: 'L', label: 'Large'),
            MonoOptionGroupOption(
              value: 'XL',
              label: 'Extra large',
              enabled: false,
              disabledReason: 'Extra large is not in stock.',
            ),
          ],
        ),
        _Quantity(options),
        MonoListRow.button(
          variant: MonoListRowVariant.outline,
          start: const MonoIcon(MonoIcons.truck),
          title: 'Seller delivery to Berlin',
          text: '${price(context, deliveryPrice)} \u00b7 1 to 2 days',
          onPressed: () {},
        ),
      ],
    );
  }
}

/// The number of pieces. The stepper of the package takes its place when it is there.
class _Quantity extends StatelessWidget {
  const _Quantity(this.options);

  final ProductOptions options;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: MonoText('Quantity', strong: true)),
      MonoIconButton(
        variant: MonoIconButtonVariant.outline,
        label: 'Decrease the quantity',
        icon: const MonoIcon(MonoIcons.minus),
        disabledReason: 'One piece is the minimum.',
        onPressed: options.count > 1 ? () => options.count -= 1 : null,
      ),
      SizedBox(
        width: 48,
        child: Semantics(
          liveRegion: true,
          child: MonoText('${options.count}', strong: true, tabular: true, align: TextAlign.center),
        ),
      ),
      MonoIconButton(
        variant: MonoIconButtonVariant.outline,
        label: 'Increase the quantity',
        icon: const MonoIcon(MonoIcons.plus),
        disabledReason: 'Nine pieces are the maximum.',
        onPressed: options.count < 9 ? () => options.count += 1 : null,
      ),
    ],
  );
}
