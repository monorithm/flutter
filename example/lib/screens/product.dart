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
    if (!mounted || buys == null) return;
    if (buys) return widget.onBuy();
    MonoToasts.of(context).show(title: 'Added to the cart', text: widget.product.title);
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
            bar: MonoActionBar(
              primary: MonoButton(
                variant: MonoButtonVariant.primary,
                size: MonoButtonSize.lg,
                onPressed: _choose,
                child: const Text('Choose the options'),
              ),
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

/// The photo of a product. On the card and on the page, it has the same tag, thus it moves between the two.
class ProductImage extends StatelessWidget {
  const ProductImage(this.product, {super.key, this.isShared = true, this.radius = MonoImageFrameRadius.lg});

  final Product product;
  final bool isShared;
  final MonoImageFrameRadius radius;

  @override
  Widget build(BuildContext context) => MonoImageFrame(
    image: product.photo,
    alt: product.title,
    ratio: MonoImageFrameRatio.square,
    radius: radius,
    heroTag: isShared ? product : null,
  );
}

/// The ways to get a product.
enum Delivery {
  seller('Seller delivery to Berlin', '1 to 2 days', deliveryPrice),
  express('Express delivery to Berlin', 'Today', 2 * deliveryPrice),
  pickup('Pickup at the shop', 'Today', 0);

  const Delivery(this.label, this.time, this.cost);

  final String label;
  final String time;
  final int cost;

  String details(BuildContext context) => '${cost == 0 ? 'Free' : price(context, cost)} \u00b7 $time';
}

/// The options of a product that the user selects. The content and the actions of the sheet read the same object.
class ProductOptions extends ChangeNotifier {
  String _size = 'M';
  int _count = 1;
  Delivery _delivery = Delivery.seller;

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

  Delivery get delivery => _delivery;
  set delivery(Delivery value) {
    _delivery = value;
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
      SizedBox.square(
        dimension: 56,
        child: ExcludeSemantics(child: ProductImage(product, isShared: false, radius: MonoImageFrameRadius.md)),
      ),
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
    builder: (context, _) => MonoActionBar(
      layout: MonoActionBarLayout.stack,
      primary: MonoButton(
        variant: MonoButtonVariant.primary,
        size: MonoButtonSize.lg,
        onPressed: () => Navigator.pop(context, true),
        child: Text('Buy now \u00b7 ${price(context, product.price * options.count)}'),
      ),
      secondary: [
        MonoButton(
          variant: MonoButtonVariant.outline,
          size: MonoButtonSize.lg,
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Add to cart'),
        ),
      ],
    ),
  ),
);

class _Options extends StatelessWidget {
  const _Options({required this.product, required this.options});

  void _selectDelivery(BuildContext context) => showMonoSheet<void>(
    context: context,
    title: 'Delivery',
    builder: (context) => MonoRadioGroup<Delivery>(
      // The title of the sheet shows it.
      label: 'Delivery',
      labelHidden: true,
      initialValue: options.delivery,
      onChanged: (value) {
        if (value != null) options.delivery = value;
        Navigator.pop(context);
      },
      options: [
        for (final delivery in Delivery.values)
          MonoRadioGroupOption(value: delivery, label: delivery.label, description: delivery.details(context)),
      ],
    ),
  );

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
        MonoStepper(
          label: 'Quantity',
          value: options.count,
          min: 1,
          max: 9,
          onChanged: (value) => options.count = value.round(),
        ),
        MonoListRow.button(
          variant: MonoListRowVariant.outline,
          start: const MonoIcon(MonoIcons.truck),
          title: options.delivery.label,
          text: options.delivery.details(context),
          onPressed: () => _selectDelivery(context),
        ),
      ],
    );
  }
}
