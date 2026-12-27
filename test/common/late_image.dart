import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A photo that loads and fails when the test says it, as a photo from the network.
class LateImage extends ImageProvider<LateImage> {
  /// Makes a photo of [width] and [height] pixels with one color.
  LateImage(this.name, {this.width = 1600, this.height = 800, this.color = const Color(0xFF336699)});

  final String name;
  final int width;
  final int height;
  final Color color;

  /// How many times the package asked for the photo.
  int get requests => _loads.length;
  final List<Completer<ImageInfo>> _loads = [];

  /// The loads that have no answer.
  int get open => _loads.where((load) => !load.isCompleted).length;

  /// Answers all open loads with the photo.
  void load() {
    for (final load in _loads.where((load) => !load.isCompleted)) {
      load.complete(ImageInfo(image: _draw()));
    }
  }

  /// Answers all open loads with an error.
  void fail() {
    for (final load in _loads.where((load) => !load.isCompleted)) {
      load.completeError(StateError('The photo $name does not load'));
    }
  }

  ui.Image _draw() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = color);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  @override
  Future<LateImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(LateImage key, ImageDecoderCallback decode) {
    final load = Completer<ImageInfo>();
    _loads.add(load);
    return OneFrameImageStreamCompleter(load.future);
  }
}
