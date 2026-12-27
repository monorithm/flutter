import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The data of the demo screens. A real app gets it from its server. All amounts are in cents.
const currency = 'EUR';

/// The user of the app: the owner of the shop, who also buys in it.
const userName = 'Sam Rivera';

/// The photos of the products. `product_photo.dart` draws them.
enum ProductPhoto {
  bag(35),
  cup(215),
  lamp(12),
  basket(145),
  vase(265),
  cushion(48),
  bowl(180),
  stool(25);

  const ProductPhoto(this.hue);

  final double hue;
}

/// A product of the shop.
final class Product {
  Product(
    this.name,
    this.material,
    this.price,
    this.photo,
    this.description, {
    this.hasSizes = false,
    this.isActive = true,
  });

  String name;
  String material;
  int price;
  ProductPhoto photo;

  /// The description in Markdown.
  String description;

  final bool hasSizes;
  bool isActive;
}

/// A number of pieces of one product, at the price of the day of the order.
final class OrderLine {
  OrderLine(this.product, {this.size, this.count = 1}) : price = product.price;

  final Product product;
  final String? size;
  final int count;
  final int price;

  int get amount => price * count;
}

/// The ways to get an order.
enum Delivery {
  standard('Delivery to Berlin', '1 to 2 days', 490),
  express('Express delivery to Berlin', 'Tomorrow', 990),
  pickup('Pickup at the shop', 'Today', 0);

  const Delivery(this.label, this.time, this.cost);

  final String label;
  final String time;
  final int cost;
}

/// The products, the discount, the delivery, and the total of a cart or of an order.
final class Amounts {
  const Amounts(this.lines, {this.delivery = Delivery.standard, this.percentOff = 0});

  final List<OrderLine> lines;
  final Delivery delivery;
  final int percentOff;

  int get count => lines.fold(0, (sum, line) => sum + line.count);
  int get products => lines.fold(0, (sum, line) => sum + line.amount);
  int get discount => products * percentOff ~/ 100;
  int get total => products - discount + delivery.cost;
}

/// The state of an order, with its badge and with the next step of the seller.
enum OrderState {
  paid('Paid', MonoTone.info),
  ready('Ready for pickup', MonoTone.highlight),
  problem('Delivery problem', MonoTone.danger),
  sent('Sent', MonoTone.neutral),
  delivered('Delivered', MonoTone.success),
  canceled('Canceled', MonoTone.neutral);

  const OrderState(this.label, this.tone);

  final String label;
  final MonoTone tone;

  /// True while the seller has work with the order.
  bool get isOpen => index <= problem.index;
}

/// An order of a customer.
final class Order {
  Order(this.number, this.customer, this.placed, this.amounts, this.state);

  final int number;
  final String customer;
  final DateTime placed;
  final Amounts amounts;
  OrderState state;

  String get id => 'SK-$number';
  String get items => amounts.count == 1 ? '1 item' : '${amounts.count} items';
}

/// A post with a video of a product.
final class Post {
  Post(this.product, this.text, this.likes, this.comments);

  final Product product;
  final String text;
  final int likes;
  final List<Comment> comments;
  bool isLiked = false;
}

/// A comment below a video.
final class Comment {
  Comment(this.name, this.age, this.text, [this.likes = 0]);

  final String name;
  final String age;
  final String text;
  final int likes;
  bool isLiked = false;
}

/// The sales of some days, compared with the same number of days before them.
typedef Numbers = ({int sales, int orders, int average});

/// The money that the shop gets for the orders of one week.
typedef Payout = ({DateTime date, DateTime from, DateTime to, int sales, int fee});

/// A shop with its products, its orders, and its posts. It tells the screens about each change.
class Shop extends ChangeNotifier {
  Shop([this.name = 'Sample shop', int seed = 4]) {
    _makeOrders(math.Random(seed));
  }

  final String name;

  final List<Product> products = [
    Product(
      'Woven tote bag',
      'Natural straw',
      4800,
      ProductPhoto.bag,
      'A **strong** bag for the market and for the beach.\n\n'
          '- Natural straw, *woven by hand*\n'
          '- A firm handle\n'
          '- 42 cm wide and 34 cm high\n\n'
          '> Keep the bag dry. A wet bag loses its form.',
      hasSizes: true,
    ),
    Product(
      'Stoneware cup',
      'Blue glaze',
      1800,
      ProductPhoto.cup,
      'A cup for 300 ml, made on the wheel.\n\n- Stoneware with a **blue glaze**\n- Safe in the dishwasher',
    ),
    Product(
      'Table lamp',
      'Coral linen shade',
      8900,
      ProductPhoto.lamp,
      'A warm light for a desk or for a shelf.\n\n- Linen shade, steel foot\n- 46 cm high',
    ),
    Product(
      'Storage basket',
      'Green cotton rope',
      4200,
      ProductPhoto.basket,
      'A soft basket for blankets and toys.\n\n- Cotton rope\n- 38 cm wide and 26 cm high',
    ),
    Product(
      'Ceramic vase',
      'Lilac glaze',
      5600,
      ProductPhoto.vase,
      'A vase for a small bunch of flowers.\n\n- Glaze on the two sides, thus it holds water\n- 28 cm high',
    ),
    Product(
      'Linen cushion',
      'Yellow linen',
      3400,
      ProductPhoto.cushion,
      'A cushion for a sofa or for a chair.\n\n- Cover from washed linen\n- 45 cm on each side',
    ),
    Product(
      'Serving bowl',
      'Teal glaze',
      3800,
      ProductPhoto.bowl,
      'A bowl for a salad for four persons.\n\n- Stoneware\n- 26 cm wide',
    ),
    Product(
      'Oak stool',
      'Oiled oak',
      12900,
      ProductPhoto.stool,
      'A stool that is also a side table.\n\n- Solid oak with oil\n- 45 cm high',
    ),
  ];

  /// The orders of the last 180 days, the newest first.
  final List<Order> orders = [];

  /// The discount codes with their percent.
  final Map<String, int> codes = {'STRAW10': 10};

  /// The products that the user wants to buy.
  final List<OrderLine> cart = [];

  /// The ways to get an order that the shop has.
  final Set<Delivery> deliveries = {...Delivery.values};

  /// True when the owner gets an email for each order.
  bool sendsEmail = false;

  /// True after the first sign-in.
  bool isSignedIn = false;

  late final List<Post> posts = [
    Post(products[0], 'The new tote bags are in the shop. Each one takes two days to weave.', 1204, [
      Comment('Alex Kim', '2 h', 'The straw looks beautiful. Is the bag also available in a large size?', 24),
      Comment(name, '2 h', 'Yes, in small, medium, and large.', 31),
      Comment('Kai Moreau', '1 h', 'I bought one last month. The quality is very good.', 18),
      Comment('Robin Meyer', '1 h', 'How long does the delivery to Hamburg take?', 6),
      Comment(name, '58 min', 'One to two days. You can also collect it at the shop on the same day.', 12),
      Comment('Noa Lind', '45 min', 'Can I put a laptop into it?', 3),
      Comment('Jo Silva', '40 min', 'Mine holds a laptop of 13 inches.', 9),
      Comment('Mika Berg', '28 min', 'The handle looks very strong.', 5),
      Comment('Lou Garnier', '20 min', 'Saved it for a birthday.', 7),
      Comment('Toni Weber', '14 min', 'Please show the inside of the bag in the next video.', 4),
    ]),
    Post(products[2], 'One lamp, three shades. This is the coral one.', 862, [
      Comment('Noa Lind', '1 d', 'Which bulb does it need?', 8),
      Comment(name, '1 d', 'Each bulb with an E27 socket, up to 40 watts.', 11),
      Comment('Alex Kim', '20 h', 'It is on my desk now. The light is very warm.', 15),
    ]),
    Post(products[1], 'From the wheel to your kitchen: how we make a cup.', 2310, [
      Comment('Toni Weber', '3 d', 'I can watch this all day.', 42),
      Comment('Mika Berg', '2 d', 'Is the glaze safe for hot drinks?', 9),
      Comment(name, '2 d', 'Yes. It has no lead, and the dishwasher is also no problem.', 14),
      Comment('Robin Meyer', '2 d', 'The blue is beautiful.', 10),
    ]),
  ];

  static const _customers = [
    'Alex Kim',
    'Robin Meyer',
    'Noa Lind',
    'Kai Moreau',
    'Jo Silva',
    'Mika Berg',
    'Lou Garnier',
    'Toni Weber',
    'Sasha Novak',
    'Kim Larsen',
    'Nico Rossi',
  ];

  static const _firstStates = [
    OrderState.paid,
    OrderState.ready,
    OrderState.problem,
    OrderState.paid,
    OrderState.paid,
    OrderState.ready,
    OrderState.paid,
    OrderState.sent,
    OrderState.paid,
  ];

  void _makeOrders(math.Random random) {
    final now = DateTime.now();
    // First each customer one time, then in a random sequence.
    final people = math.Random(7);
    var customer = 0;
    var age = const Duration(minutes: 4);
    for (var i = 0; age.inDays < 180; i++) {
      final state = i < _firstStates.length
          ? _firstStates[i]
          : i < 16
          ? OrderState.sent
          : i % 23 == 0
          ? OrderState.canceled
          : OrderState.delivered;
      final first = random.nextInt(products.length), hasTwo = random.nextInt(3) == 0;
      final lines = [
        for (final index in {first, if (hasTwo) (first + 1 + random.nextInt(6)) % products.length})
          OrderLine(
            products[index],
            size: products[index].hasSizes ? 'Medium' : null,
            count: random.nextInt(3) == 0 ? 2 : 1,
          ),
      ];
      orders.add(
        Order(
          1048 - i,
          _customers[customer],
          now.subtract(age),
          Amounts(
            lines,
            delivery: state == OrderState.ready ? Delivery.pickup : Delivery.values[random.nextInt(5) == 0 ? 1 : 0],
            percentOff: random.nextInt(6) == 0 ? 10 : 0,
          ),
          state,
        ),
      );
      customer =
          (customer + (i < _customers.length ? 1 : 1 + people.nextInt(_customers.length - 1))) % _customers.length;
      // The shop grows: there was more time between the orders before.
      age += Duration(minutes: 180 + random.nextInt(520) + i ~/ 2);
    }
  }

  List<Order> get openOrders => [
    for (final order in orders)
      if (order.state.isOpen) order,
  ];

  /// The orders of [days] days that end [before] days ago, without the canceled ones.
  Iterable<Order> sold(int days, {int before = 0}) {
    final to = DateTime.now().subtract(Duration(days: before));
    final from = to.subtract(Duration(days: days));
    return orders.where(
      (order) => order.state != OrderState.canceled && order.placed.isAfter(from) && !order.placed.isAfter(to),
    );
  }

  /// The numbers of [days] days that end [before] days ago. The sales do not have the cost of the delivery.
  Numbers numbers(int days, {int before = 0}) {
    final sold = this.sold(days, before: before);
    final sales = sold.fold(0, (sum, order) => sum + order.amounts.products - order.amounts.discount);
    return (sales: sales, orders: sold.length, average: sold.isEmpty ? 0 : (sales / sold.length).round());
  }

  /// The payout of each Wednesday, for the orders of the week before it. Zero is the next one.
  Payout payout(int weeksAgo) {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day + (DateTime.wednesday - now.weekday) % 7 - 7 * weeksAgo);
    final from = DateTime(date.year, date.month, date.day - 9);
    final to = DateTime(date.year, date.month, date.day - 2);
    final sales = orders
        .where((order) => order.state != OrderState.canceled)
        .where((order) => !order.placed.isBefore(from) && order.placed.isBefore(to))
        .fold(0, (sum, order) => sum + order.amounts.total);
    return (date: date, from: from, to: DateTime(to.year, to.month, to.day - 1), sales: sales, fee: sales * 3 ~/ 100);
  }

  /// Makes a change and tells the screens about it.
  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Puts an order of the user on the top of the list.
  Order place(Amounts amounts) {
    final state = amounts.delivery == Delivery.pickup ? OrderState.ready : OrderState.paid;
    final order = Order(orders.first.number + 1, userName, DateTime.now(), amounts, state);
    update(() => orders.insert(0, order));
    return order;
  }
}

/// The shop of all the screens of the gallery: a change in one screen also shows in the other ones.
final Shop demoShop = Shop();
