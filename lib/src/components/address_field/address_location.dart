import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../base/announcer.dart';
import '../../base/directed_text.dart';
import '../../base/field_frame.dart';
import '../../base/field_group.dart';
import '../../base/field_value.dart';
import '../../base/message_line.dart';
import '../../base/spoken.dart';
import '../../base/text_style.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../icons/icons.g.dart';
import '../../icons/mono_icon.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../l10n/text_script.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../../tokens/tokens.g.dart';
import '../button/button.dart';
import '../radio_group/radio_group.dart';
import '../segmented_control/segmented_control.dart';
import 'address_format.dart';
import 'address_location_spec.dart';
import 'address_state.dart';
import 'address_value.dart';

/// The time after which the location button is available again with no answer of the device. A location that comes later still sets
/// the pin.
const Duration _locateTime = Duration(
  seconds: 30,
); // ignore-rule: the contract tells 30 seconds (address-field/refused)

enum _LocateState { idle, locating, refused, blocked, notAvailable }

/// The two types of location.
enum _LocationType { area, pin }

/// The location of an address: an area from a list, or a pin. It is one part of the address.
class AddressLocationField extends StatefulWidget {
  /// Shows the location of [address]. [source] is the number of the address of the app.
  const AddressLocationField({super.key, required this.address, required this.spec, required this.source});

  /// The address.
  final AddressState address;

  /// The location that the address needs.
  final MonoAddressFieldLocationSpec spec;

  /// A new number stops the search for the location: the place is for the address that the user saw at the press.
  final int source;

  @override
  State<AddressLocationField> createState() => _AddressLocationFieldState();
}

class _AddressLocationFieldState extends State<AddressLocationField> implements FormEntry {
  final FocusNode _typeNode = FocusNode(debugLabel: 'type of the location');
  final FocusNode _areasNode = FocusNode(debugLabel: 'areas');
  final FocusNode _locateNode = FocusNode(debugLabel: 'location button');
  final FocusNode _mapNode = FocusNode(debugLabel: 'map', skipTraversal: true);
  _LocateState _state = _LocateState.idle;
  Timer? _timer;

  /// The number of the requests. A late answer of an old request changes nothing.
  int _request = 0;

  /// The type that the user selected. With no selection, an area comes first: it needs no permission.
  _LocationType? _selected;

  /// The error on the screen. A change waits for the end of a press.
  String? _error;
  bool _errorWaits = false;
  bool _hasStarted = false;

  AddressState get _address => widget.address;
  MonoAddressFieldLocation? get _value => _address.value.location;

  @override
  void initState() {
    super.initState();
    _selected = _typeOf(_value);
    _address.parts.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _followError();
  }

  @override
  void didUpdateWidget(AddressLocationField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source || !isEnabled) _stop();
    _followError();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _address.parts.remove(this);
    _typeNode.dispose();
    _areasNode.dispose();
    _locateNode.dispose();
    _mapNode.dispose();
    super.dispose();
  }

  static _LocationType? _typeOf(MonoAddressFieldLocation? location) => switch (location) {
    null => null,
    MonoAddressFieldArea() => _LocationType.area,
    MonoAddressFieldPin() => _LocationType.pin,
  };

  // The part in the form.

  @override
  String get name => locationPart;

  @override
  String get label => widget.spec.label;

  @override
  bool get isEnabled => _address.widget.enabled;

  @override
  Object? get formValue => _value?.toMap();

  @override
  String? get shownError => _error;

  @override
  bool check() => _address.checkPart(locationPart);

  @override
  void reset() => _address.reset();

  @override
  void takeFocus() {
    final node = [_typeNode, _areasNode, _locateNode].where((node) => node.context != null).firstOrNull;
    if (node == _areasNode) {
      // The focus goes to the selected area, or to the first one.
      final areas = _areasNode.traversalDescendants.where((one) => !one.skipTraversal && one.canRequestFocus);
      return (areas.firstOrNull ?? _areasNode).requestFocus();
    }
    (node ?? _mapNode.traversalDescendants.firstOrNull)?.requestFocus();
  }

  /// The error comes and goes away after a press, because it moves the page.
  void _followError() {
    if (_errorWaits) return;
    // During the wait for the device, the user has selected a location.
    final next = _state == _LocateState.locating ? null : _address.errorOf(locationPart);
    final isFirst = !_hasStarted;
    _hasStarted = true;
    if (next == _error) return;
    if (PressWatch.isDown && !isFirst) {
      _errorWaits = true;
      afterPress(() {
        _errorWaits = false;
        if (mounted) setState(_followError);
      });
      return;
    }
    final isNew = _error == null;
    _error = next;
    if (isNew && !_address.parts.isQuiet) emitMoment(context, MonoMoment.error, source: 'address-field');
  }

  // The device.

  void _stop() {
    _request++;
    _timer?.cancel();
    _state = _LocateState.idle;
  }

  void _setState(_LocateState next, String text) {
    setState(() {
      _state = next;
      _followError();
    });
    announce(context, text);
  }

  void _setPin(int source, MonoAddressFieldPin pin) {
    // The map of the app can call the function of an old build.
    if (!mounted || !isEnabled || source != widget.source) return;
    setState(_stop);
    _address.changeLocation(pin);
    announce(context, _pinText(pin));
  }

  Future<void> _locate(Future<MonoAddressFieldPin> Function() locate) async {
    final words = MonoLocalizations.of(context);
    final request = ++_request;
    final source = widget.source;
    _timer?.cancel();
    _timer = Timer(_locateTime, () {
      if (request == _request) _end(_LocateState.notAvailable);
    });
    _setState(_LocateState.locating, words.addressFieldLocating);
    try {
      final pin = await locate();
      if (request != _request || !mounted) return;
      _setPin(source, pin);
      emitMoment(context, MonoMoment.success, source: 'address-field');
    } catch (error) {
      if (request != _request || !mounted) return;
      _timer?.cancel();
      final hasEnded = _state != _LocateState.locating;
      final problem = switch (error) {
        MonoAddressFieldLocationException(problem: MonoAddressFieldLocationProblem.refused) => _LocateState.refused,
        MonoAddressFieldLocationException(problem: MonoAddressFieldLocationProblem.blocked) => _LocateState.blocked,
        _ => _LocateState.notAvailable,
      };
      if (!hasEnded) return _end(problem);
      // The user got the error of this press after 30 s. Now only the text tells the exact cause.
      if (problem != _state) _setState(problem, _statusText(problem));
    }
  }

  void _end(_LocateState problem) {
    _setState(problem, _statusText(problem));
    emitMoment(context, MonoMoment.error, source: 'address-field');
  }

  void _select(_LocationType type) {
    setState(() {
      _stop();
      _selected = type;
    });
    _address.changeLocation(null);
  }

  String _pinText(MonoAddressFieldPin pin) {
    final words = MonoLocalizations.of(context);
    final accuracy = pin.accuracy;
    return accuracy == null
        ? words.addressFieldPinSet
        : words.addressFieldPinSetWithAccuracy(MonoFormats.of(context).number(accuracy.round()));
  }

  String _statusText(_LocateState state) {
    final words = MonoLocalizations.of(context);
    return switch (state) {
      _LocateState.locating => words.addressFieldLocating,
      _LocateState.refused => words.addressFieldRefused,
      _LocateState.blocked => words.addressFieldBlocked,
      _LocateState.notAvailable => words.addressFieldNotAvailable,
      _LocateState.idle => switch (_value) {
        final MonoAddressFieldPin pin => _pinText(pin),
        _ => words.addressFieldNoPin,
      },
    };
  }

  // The look.

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final geometry = AddressFieldGeometry(mono);
    final words = MonoLocalizations.of(context);
    final spec = widget.spec;
    final list = spec.areas?.call(_address.value.values) ?? const [];
    final value = _value;
    final area = value is MonoAddressFieldArea ? value.area : null;
    // A saved location stays and shows, also when the app does not have it now.
    final areas = [
      ...list,
      if (area != null && list.every((option) => option.value != area))
        MonoAddressFieldOption(value: area, label: area),
    ];
    final canPin = value is MonoAddressFieldPin || (spec.pin ?? list.isEmpty);
    final type = areas.isEmpty
        ? _LocationType.pin
        : canPin
        ? _typeOf(value) ?? _selected ?? _LocationType.area
        : _LocationType.area;
    // The list of the areas tells by itself that it is necessary. The location button cannot.
    final spoken = spokenField(
      context,
      label: spec.label,
      isRequired: spec.isRequired && type == _LocationType.pin,
      optional: !spec.isRequired,
      error: _error,
    );
    return FieldPart(
      onFocusChange: (focused) => _address.onPartFocus(locationPart, focused),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: spoken.label,
        hint: spoken.hint,
        validationResult: _error == null ? SemanticsValidationResult.none : SemanticsValidationResult.invalid,
        // The controls of the location are not parts of their own.
        child: FormScope.none(
          child: FieldFrame(
            label: spec.label,
            optional: !spec.isRequired,
            error: _error,
            enabled: isEnabled,
            child: Padding(
              padding: EdgeInsets.only(top: geometry.locationGap - geometry.fieldGap),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: geometry.locationGap,
                children: [
                  if (areas.isNotEmpty && canPin)
                    MonoSegmentedControl<_LocationType>(
                      label: spec.label,
                      segments: [
                        MonoSegment(value: _LocationType.area, label: words.addressFieldArea),
                        MonoSegment(value: _LocationType.pin, label: words.addressFieldPin),
                      ],
                      value: type,
                      onChanged: _select,
                      enabled: isEnabled,
                      focusNode: _typeNode,
                    ),
                  if (type == _LocationType.area)
                    _areas(words, areas, area)
                  else
                    ..._pin(context, words, value is MonoAddressFieldPin ? value : null),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _areas(MonoLocalizations words, List<MonoAddressFieldOption> areas, String? area) => Focus(
    focusNode: _areasNode,
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    child: MonoRadioGroup<String>(
      label: words.addressFieldAreas,
      help: words.addressFieldAreaHelp,
      options: [
        for (final option in areas)
          MonoRadioGroupOption(
            value: option.value,
            label: option.label,
            locale: localeOfText(_address.format?.locale, option.label),
          ),
      ],
      value: area,
      isRequired: widget.spec.isRequired,
      enabled: isEnabled,
      onChanged: (next) => _address.changeLocation(next == null ? null : MonoAddressFieldArea(next)),
    ),
  );

  List<Widget> _pin(BuildContext context, MonoLocalizations words, MonoAddressFieldPin? pin) {
    final spec = widget.spec;
    final source = widget.source;
    return [
      if (spec.mapBuilder case final map?)
        Focus(
          focusNode: _mapNode,
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          child: map(context, pin, (next) => _setPin(source, next)),
        ),
      if (spec.pinHelp case final help?) MessageLine(help: help),
      if (spec.locate case final locate?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: MonoButton(
            focusNode: _locateNode,
            startIcon: const MonoIcon(MonoIcons.pin),
            loading: _state == _LocateState.locating,
            loadingLabel: words.addressFieldLocating,
            onPressed: isEnabled ? () => unawaited(_locate(locate)) : null,
            child: Text(words.addressFieldLocate),
          ),
        ),
      // The announcer tells each new state.
      DirectedText(
        _statusText(_state),
        style: textStyleOf(context, MonoTextSize.small, color: context.mono.color.fgMuted),
      ),
      if (_state == _LocateState.blocked && spec.onOpenSettings != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: MonoButton(
            size: MonoButtonSize.sm,
            onPressed: spec.onOpenSettings,
            child: Text(words.addressFieldOpenSettings),
          ),
        ),
    ];
  }
}
