import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Decodes [image] at the smallest size that fills a box, thus a large photo in a small box uses little memory.
///
/// `ResizeImage` keeps a photo in the box. This one covers the box, thus a wide photo in a tall box stays sharp.
@immutable
class CoverImage extends ImageProvider<Object> {
  /// Decodes [image] for a box of [width] and [height] physical pixels. With [cover] false, the photo fits in the box.
  const CoverImage(this.image, {required this.width, required this.height, this.cover = true});

  /// The image of the app.
  final ImageProvider image;

  /// The width of the box in physical pixels.
  final int width;

  /// The height of the box in physical pixels.
  final int height;

  /// True covers the box, and false fits in it.
  final bool cover;

  /// The newest size of the images that showed, by the hash code of the image. The oldest one is the first.
  ///
  /// It does not keep the images: an image of the app can hold its bytes. For two images with an equal hash code, the memory
  /// has no image with the key of the wrong one.
  static final Map<int, (int, int, bool)> _shown = {};

  static const int _limit = 100;

  /// Keeps that this size showed.
  void remember() {
    final code = image.hashCode;
    _shown.remove(code);
    _shown[code] = (width, height, cover);
    if (_shown.length > _limit) _shown.remove(_shown.keys.first);
  }

  /// A different size of [image] that is still in the memory, or null. It can show while the correct size loads.
  static CoverImage? inMemory(ImageProvider image, ImageConfiguration configuration) {
    final size = _shown[image.hashCode];
    if (size == null) return null;
    final (width, height, cover) = size;
    final shown = CoverImage(image, width: width, height: height, cover: cover);
    var isThere = false;
    // This runs at once for an image that knows its key at once, thus for one from the network or from a file.
    shown.obtainKey(configuration).then<void>((key) {
      final status = PaintingBinding.instance.imageCache.statusForKey(key);
      isThere = status.keepAlive || (status.live && !status.pending);
    });
    return isThere ? shown : null;
  }

  ui.TargetImageSize _target(int photoWidth, int photoHeight) {
    final (x, y) = (width / photoWidth, height / photoHeight);
    final scale = cover ? math.max(x, y) : math.min(x, y);
    if (scale >= 1) return const ui.TargetImageSize();
    return ui.TargetImageSize(width: (photoWidth * scale).ceil(), height: (photoHeight * scale).ceil());
  }

  @override
  Future<Object> obtainKey(ImageConfiguration configuration) =>
      image.obtainKey(configuration).then<Object>((key) => _CoverKey(key, width, height, cover));

  @override
  ImageStreamCompleter loadImage(Object key, ImageDecoderCallback decode) {
    final completer = image.loadImage(
      (key as _CoverKey).image,
      (buffer, {getTargetSize}) => decode(buffer, getTargetSize: getTargetSize ?? _target),
    );
    // A failed image does not stay in the memory, thus the next load asks for it again.
    completer.addEphemeralErrorListener((error, stack) {
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
    });
    return completer;
  }

  @override
  bool operator ==(Object other) =>
      other is CoverImage &&
      other.image == image &&
      other.width == width &&
      other.height == height &&
      other.cover == cover;

  @override
  int get hashCode => Object.hash(image, width, height, cover);
}

@immutable
class _CoverKey {
  const _CoverKey(this.image, this.width, this.height, this.cover);

  final Object image;
  final int width;
  final int height;
  final bool cover;

  @override
  bool operator ==(Object other) =>
      other is _CoverKey &&
      other.image == image &&
      other.width == width &&
      other.height == height &&
      other.cover == cover;

  @override
  int get hashCode => Object.hash(image, width, height, cover);
}
