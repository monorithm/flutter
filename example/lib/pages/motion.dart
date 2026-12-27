import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

import '../gallery.dart';

final page = GalleryPage(
  title: 'Motion',
  group: GalleryGroup.base,
  builder: (context) {
    final mono = context.mono;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GallerySection(title: 'Change of the page', children: [_Pages()]),
        GallerySection(
          title: 'Springs',
          children: [
            const MonoText(
              'Press a track. A second press during the motion turns the knob back with its velocity.',
              color: MonoTextColor.secondary,
            ),
            _Track.spring('quick', 'The focus of a key', mono.spring.quick),
            _Track.spring('control', 'The knob of a switch, a check, an indicator', mono.spring.control),
            _Track.spring('sheet', 'The release of a drag', mono.spring.sheet),
            _Track.spring('expressive', 'A large item in a rare moment', mono.spring.expressive),
            _Track.spring('pop', 'Save and like', mono.spring.pop),
          ],
        ),
        GallerySection(
          title: 'Times',
          children: [
            _Track.time('press', 'A button gets smaller', mono.duration.press, mono.easing.standard),
            _Track.time('fast', 'A color and a fade', mono.duration.fast, mono.easing.standard),
            _Track.time('base', 'A row', mono.duration.base, mono.easing.standard),
            _Track.time('slide', 'A page goes out', mono.duration.slide, mono.easing.easeOut),
            _Track.time('page', 'A page comes in', mono.duration.page, mono.easing.easeOut),
          ],
        ),
      ],
    );
  },
);

class _Pages extends StatelessWidget {
  const _Pages();

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    void open(String title, {bool covers = false}) =>
        Navigator.push(context, MonoPageRoute<void>(fullscreenDialog: covers, builder: (_) => _SamplePage(title)));
    return Wrap(
      spacing: mono.space.x3,
      runSpacing: mono.space.x3,
      children: [
        MonoButton(onPressed: () => open('Next page'), child: const Text('Next page')),
        MonoButton(onPressed: () => open('Cover', covers: true), child: const Text('Cover from the bottom')),
      ],
    );
  }
}

class _SamplePage extends StatelessWidget {
  const _SamplePage(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: context.mono.space.x4,
      children: [
        MonoHeading(title, level: 1),
        MonoButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    ),
  );
}

/// A track with a knob that moves from the one end to the other at a press.
class _Track extends StatefulWidget {
  const _Track.spring(this.name, this.use, SpringDescription this.spring) : time = null, curve = null;

  const _Track.time(this.name, this.use, Duration this.time, Curve this.curve) : spring = null;

  final String name;
  final String use;
  final SpringDescription? spring;
  final Duration? time;
  final Curve? curve;

  @override
  State<_Track> createState() => _TrackState();
}

class _TrackState extends State<_Track> with SingleTickerProviderStateMixin {
  late final AnimationController _place = AnimationController.unbounded(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _isAtEnd = false;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  void _move() {
    _isAtEnd = !_isAtEnd;
    final target = _isAtEnd ? 1.0 : 0.0;
    if (MonoTheme.reducedMotionOf(context)) {
      _place.value = target;
    } else if (widget.spring case final spring?) {
      _place.animateWith(SpringSimulation(spring, _place.value, target, _place.velocity, snapToEnd: true));
    } else {
      _place.animateTo(target, duration: widget.time, curve: widget.curve!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final time = widget.time;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoText(time == null ? widget.name : '${widget.name}, ${time.inMilliseconds} ms', strong: true),
        MonoText(widget.use, size: MonoTextSize.small, color: MonoTextColor.muted),
        Semantics(
          button: true,
          label: 'Play ${widget.name}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _move(),
            child: SizedBox(
              height: 44,
              child: DecoratedBox(
                position: DecorationPosition.background,
                decoration: ShapeDecoration(
                  color: mono.color.surface,
                  shape: StadiumBorder(side: BorderSide(color: mono.color.line)),
                ),
                child: AnimatedBuilder(
                  animation: _place,
                  builder: (context, knob) =>
                      Align(alignment: AlignmentDirectional(_place.value * 2 - 1, 0), child: knob),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: DecoratedBox(
                      decoration: ShapeDecoration(color: mono.color.accent, shape: const CircleBorder()),
                      child: const SizedBox.square(dimension: 32),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
