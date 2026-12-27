import 'package:flutter/widgets.dart';
import 'package:monorithm_ui/icons.dart';
import 'package:monorithm_ui/monorithm_ui.dart';

/// The settings of the gallery. A null value is the setting of the device.
final class GallerySettings extends ChangeNotifier {
  /// Starts with the settings of the device.
  GallerySettings({this.soundPlayer});

  /// Plays the sounds. Null: this device has no player.
  final MonoSoundPlayer? soundPlayer;

  Brightness? _brightness = Brightness.dark;
  MonoDensity? _density;
  TextDirection _direction = TextDirection.ltr;
  double? _textSize;
  bool? _moreContrast;
  bool? _reducedMotion;
  bool _haptics = true;
  MonoSoundLevel _sound = MonoSoundLevel.alerts;
  bool _isOpen = false;

  Brightness? get brightness => _brightness;
  set brightness(Brightness? value) => change(() => _brightness = value);

  MonoDensity? get density => _density;

  TextDirection get direction => _direction;
  set direction(TextDirection value) => change(() => _direction = value);

  /// The text size as a factor, for example 1.3.
  double? get textSize => _textSize;
  set textSize(double? value) => change(() => _textSize = value);

  bool? get moreContrast => _moreContrast;
  bool? get reducedMotion => _reducedMotion;

  /// The haptics of all pages. The page of the moments changes them too.
  bool get haptics => _haptics;
  set haptics(bool value) => change(() => _haptics = value);

  /// The sounds of all pages. The page of the moments changes them too.
  MonoSoundLevel get sound => _sound;
  set sound(MonoSoundLevel value) => change(() => _sound = value);

  /// True while the panel shows.
  bool get isOpen => _isOpen;

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }

  void toggle() => change(() => _isOpen = !_isOpen);

  /// The settings for a page. The page builds again at a change.
  static GallerySettings of(BuildContext context) => maybeOf(context)!;

  /// The settings, or null for a page that is not in the gallery, for example in the tool for the pictures.
  static GallerySettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GallerySettingsScope>()?.notifier;
}

/// The levels of the sounds with their names.
const Map<MonoSoundLevel, String> soundLevels = {
  MonoSoundLevel.off: 'Off',
  MonoSoundLevel.alerts: 'Alerts',
  MonoSoundLevel.all: 'All',
};

/// Gives the settings to the pages.
class GallerySettingsScope extends InheritedNotifier<GallerySettings> {
  const GallerySettingsScope({super.key, required GallerySettings settings, required super.child})
    : super(notifier: settings);
}

/// The app with the panel of the settings next to it: below it on a phone, and at the right side in a wide window. The panel
/// does not cover the app: the app gets a smaller window, with its own sheets, dialogs, and toasts in it.
class SettingsFrame extends StatelessWidget {
  const SettingsFrame({super.key, required this.settings, required this.child});

  final GallerySettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final device = MediaQuery.of(context);
    final isWide = device.size.width >= 768;
    final panel = settings.isOpen
        ? isWide
              ? Size(320, device.size.height)
              : Size(device.size.width, (device.size.height * 0.42).clamp(0, 360))
        : Size.zero;
    final right = isWide ? panel.width : 0.0;
    final bottom = isWide ? 0.0 : panel.height;
    EdgeInsets inside(EdgeInsets edge) => edge.copyWith(
      right: (edge.right - right).clamp(0, double.infinity),
      bottom: (edge.bottom - bottom).clamp(0, double.infinity),
    );

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        Positioned(
          left: 0,
          top: 0,
          right: right,
          bottom: bottom,
          child: MediaQuery(
            data: device.copyWith(
              size: Size(device.size.width - right, device.size.height - bottom),
              padding: inside(device.padding),
              viewPadding: inside(device.viewPadding),
              viewInsets: inside(device.viewInsets),
              platformBrightness: settings.brightness,
              textScaler: settings.textSize == null ? null : TextScaler.linear(settings.textSize!),
              highContrast: settings.moreContrast,
              disableAnimations: settings.reducedMotion,
            ),
            child: ClipRect(child: child),
          ),
        ),
        if (settings.isOpen)
          Positioned(
            right: 0,
            bottom: 0,
            width: panel.width,
            height: panel.height,
            child: _Panel(settings: settings, isWide: isWide),
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.settings, required this.isWide});

  final GallerySettings settings;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final line = BorderSide(color: mono.color.line);
    final padding = MediaQuery.paddingOf(context);
    final device = MediaQuery.of(context);

    Widget choice<T extends Object>(String label, T value, Map<T, String> options, ValueChanged<T> onChanged) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: mono.space.x1,
      children: [
        MonoText(label, size: MonoTextSize.small, color: MonoTextColor.muted),
        MonoSegmentedControl<T>(
          label: label,
          block: true,
          value: value,
          onChanged: (value) => settings.change(() => onChanged(value)),
          segments: [for (final MapEntry(:key, value: name) in options.entries) MonoSegment(value: key, label: name)],
        ),
      ],
    );

    // The panel keeps its own look, thus the settings are always easy to read and to press.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mono.color.surface,
          border: isWide ? Border(left: line) : Border(top: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(mono.space.x4, mono.space.x2 + (isWide ? padding.top : 0), mono.space.x2, 0),
              child: Row(
                children: [
                  const Expanded(child: MonoHeading('Settings', level: 2, size: MonoTextSize.title3)),
                  MonoIconButton(
                    label: 'Close the settings',
                    icon: const MonoIcon(MonoIcons.close),
                    onPressed: settings.toggle,
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  mono.space.x4,
                  mono.space.x2,
                  mono.space.x4,
                  mono.space.x4 + padding.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: mono.space.x3,
                  children: [
                    choice('Theme', settings._brightness?.name ?? 'device', const {
                      'device': 'Auto',
                      'dark': 'Dark',
                      'light': 'Light',
                    }, (value) => settings._brightness = Brightness.values.asNameMap()[value]),
                    choice('Density', settings._density?.name ?? 'device', const {
                      'device': 'Auto',
                      'touch': 'Touch',
                      'pointer': 'Pointer',
                    }, (value) => settings._density = MonoDensity.values.asNameMap()[value]),
                    choice('Direction', settings._direction, const {
                      TextDirection.ltr: 'Left to right',
                      TextDirection.rtl: 'Right to left',
                    }, (value) => settings._direction = value),
                    choice('Text size in %', ((settings._textSize ?? 0) * 100).round(), const {
                      0: 'Auto',
                      100: '100',
                      130: '130',
                      160: '160',
                      200: '200',
                    }, (value) => settings._textSize = value == 0 ? null : value / 100),
                    MonoSwitch(
                      label: 'More contrast',
                      value: settings._moreContrast ?? device.highContrast,
                      onChanged: (value) => settings.change(() => settings._moreContrast = value),
                    ),
                    MonoSwitch(
                      label: 'Reduced motion',
                      value: settings._reducedMotion ?? device.disableAnimations,
                      onChanged: (value) => settings.change(() => settings._reducedMotion = value),
                    ),
                    MonoSwitch(
                      label: 'Haptics',
                      value: settings._haptics,
                      onChanged: (value) => settings.haptics = value,
                    ),
                    choice('Sounds', settings._sound, soundLevels, (value) => settings._sound = value),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
