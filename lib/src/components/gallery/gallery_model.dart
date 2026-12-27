import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';

/// One photo of a gallery.
@immutable
class MonoGalleryPhoto {
  /// Makes a photo of [image], or of [sizes].
  const MonoGalleryPhoto({this.image, this.sizes, this.thumbnail, this.alt, this.heroTag})
    : assert(image != null || sizes != null, 'A photo needs an image or its sizes.');

  /// The image. It decodes at the size of its box.
  final ImageProvider? image;

  /// The same photo in more sizes: the width in pixels, and the image. The gallery loads the smallest one that fills the frame,
  /// and the viewer loads a larger one. With no [image], there is one size or more.
  final Map<int, ImageProvider>? sizes;

  /// A small image, 160 px wide. It shows as the thumbnail, and until the photo is there.
  final ImageProvider? thumbnail;

  /// The text that tells what the photo shows, for example "Side with the zipper". The default is the title and the position.
  final String? alt;

  /// The identity of a photo that is also on the card that opens this page. See `MonoImageFrame.heroTag`.
  final Object? heroTag;

  /// The smallest image that fills [pixels], or the largest one.
  ImageProvider source(double pixels) {
    final sizes = this.sizes;
    if (sizes == null || sizes.isEmpty) return image!;
    final widths = sizes.keys.toList()..sort();
    return sizes[widths.firstWhere((width) => width >= pixels, orElse: () => widths.last)]!;
  }

  /// The image of a photo is its identity.
  Object get id => image ?? sizes!.values.first;
}

/// The photos and the position. The gallery and its viewer show the same model.
class GalleryModel extends ChangeNotifier {
  /// Makes a model that shows the photo at [_index] first.
  GalleryModel(this._index);

  int _index;
  int? _given;

  /// The name of the item.
  String title = '';

  /// The photos.
  List<MonoGalleryPhoto> photos = const [];

  /// Called when a different photo shows.
  ValueChanged<int>? onIndexChanged;

  /// The number of photos.
  int get count => photos.length;

  /// The photo that shows.
  int get index => (_given ?? _index).clamp(0, count == 0 ? 0 : count - 1);

  /// Takes the values of the app.
  void update(String title, List<MonoGalleryPhoto> photos, int? index, ValueChanged<int>? onIndexChanged) {
    assert(
      photos.every((photo) => photo.image != null || (photo.sizes?.isNotEmpty ?? false)),
      'A photo of the gallery has no image and no size. Give it an image, or a map with one size or more.',
    );
    this.title = title;
    this.photos = photos;
    this.onIndexChanged = onIndexChanged;
    _given = index;
    // The app gives new values during a build.
    if (hasListeners) SchedulerBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  bool _show(int to) {
    if (to == index || to < 0 || to >= count) return false;
    _index = to;
    notifyListeners();
    onIndexChanged?.call(to);
    return true;
  }

  /// An arrow, a key, or a thumbnail. The result is the text for a screen reader, or null if the photo stays.
  String? select(BuildContext context, int to) {
    final words = MonoLocalizations.of(context);
    final formats = MonoFormats.of(context);
    if (!_show(to)) return null;
    if (context.mounted) emitMoment(context, MonoMoment.select, source: 'gallery');
    // The position is in the text of a photo that has no text of its own.
    final alt = photos[to].alt;
    return alt == null
        ? _altOf(to, words, formats)
        : '$alt. ${words.galleryPhoto(formats.number(to + 1), formats.number(count))}';
  }

  /// The user swiped to a photo. The photo is below the finger, thus there is no text for a screen reader.
  void swipe(BuildContext context, int to) {
    if (_show(to) && context.mounted) emitMoment(context, MonoMoment.snap, source: 'gallery');
  }

  String _altOf(int i, MonoLocalizations words, MonoFormats formats) =>
      photos[i].alt ?? words.galleryAlt(title, formats.number(i + 1), formats.number(count));

  /// The name of the photo at [i].
  String altOf(BuildContext context, int i) => _altOf(i, MonoLocalizations.of(context), MonoFormats.of(context));

  /// The position of the photo at [i], for example "Photo 2 of 6".
  String positionOf(BuildContext context, int i) {
    final formats = MonoFormats.of(context);
    return MonoLocalizations.of(context).galleryPhoto(formats.number(i + 1), formats.number(count));
  }

  /// The counter, for example "2 / 6".
  String counter(BuildContext context) {
    final formats = MonoFormats.of(context);
    return MonoLocalizations.of(context).galleryCounter(formats.number(index + 1), formats.number(count));
  }
}
