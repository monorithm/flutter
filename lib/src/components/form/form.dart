import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/bottom_edge.dart';
import '../../base/field_value.dart';
import '../../base/form_width.dart';
import '../../base/group_name.dart';
import '../../base/side_clip.dart';
import '../../feedback/feedback.g.dart';
import '../../feedback/moments.dart';
import '../../l10n/formats.dart';
import '../../l10n/localizations.dart';
import '../../theme/mono_theme.dart';
import '../../tokens/geometry.g.dart';
import '../action_bar/action_bar.dart';
import '../button/button.dart';
import 'form_controller.dart';
import 'form_engine.dart';
import 'form_field.dart';
import 'form_section.dart';
import 'form_summary.dart';

export 'form_controller.dart' hide engineOf;
export 'form_field.dart' show MonoFormField, MonoFormFieldState;
export 'form_section.dart' show MonoFormSection;
export 'form_validators.dart' show MonoValidators;

/// Gets data from the user in one column of fields, helps the user to correct the errors, and gives the data to the app one
/// time.
///
/// ```dart
/// MonoForm(
///   submitLabel: 'Save account',
///   onSubmit: (data) async {
///     final answer = await save(data['name']! as String);
///     return {'name': answer.nameError};
///   },
///   children: [
///     MonoTextField(
///       label: 'Name',
///       name: 'name',
///       isRequired: true,
///       validator: MonoValidators.notEmpty('Enter your name'),
///     ),
///   ],
/// )
/// ```
///
/// Each field with a name gives its value. The fields find the form by themselves, in each depth. A field of a different package,
/// or a field that you draw: put it into a [MonoFormField]. A `MonoButton.submit` in [secondary] sends the form with an action of
/// its own, for example "Save as a draft".
///
/// In a page, the form fills its place and scrolls by itself. On a phone, its actions then stay at the bottom edge, above the
/// on-screen keyboard. In a scroll view, for example in a `MonoPageBody` or in `showMonoSheet`, the form does not scroll by
/// itself, and its actions are at the end of the fields. See [scrolls].
///
/// These keys send the form too:
///
/// - Enter of a hardware keyboard, in a field with one line and on a choice, for example a checkbox. In a text with more lines,
///   Enter makes a new line.
/// - The keys Go, Search, and Send of an on-screen keyboard. The key Next goes to the next text, and the key Done, the usual one,
///   only closes the keyboard. See `MonoTextField.type` and `MonoTextField.textInputAction`.
///
/// To ask a question before the user leaves the form with unsaved changes, see [MonoFormController.isChanged].
class MonoForm extends StatefulWidget {
  /// Makes a form.
  const MonoForm({
    super.key,
    this.controller,
    required this.onSubmit,
    this.validator,
    this.onReset,
    this.submitLabel,
    this.loadingLabel,
    this.secondary = const [],
    this.status,
    this.startAction,
    this.summaryLabel,
    this.failedLabel,
    this.semanticLabel,
    this.scrolls,
    this.scrollController,
    this.padding,
    required this.children,
  });

  /// Sends and resets the form from a different place.
  final MonoFormController? controller;

  /// Gets the data one time when the user sends a form with no error.
  ///
  /// While the future runs, the primary action shows its loading state. The errors of the server are the answer, with the
  /// name of each field. An error with a different name is a text in the summary. No answer, or no error in it, is a
  /// success. After an exception, the form keeps its data and the summary tells the user to try again.
  final MonoFormSubmit onSubmit;

  /// Examines all the data, for example two fields together, and gives the errors by name. The form calls it when the user
  /// moves the focus out of a field, when the user corrects a value, and before the send. The validator of a field operates
  /// too.
  ///
  /// The empty name is an error of the full form. It shows only in the summary, until the check does not give it any more:
  ///
  /// ```dart
  /// validator: (data) => {'': data['email'] == '' && data['phone'] == '' ? 'Enter an email or a phone number' : null},
  /// ```
  final MonoFormErrors? Function(MonoFormData data)? validator;

  /// Called before a reset. False stops it.
  final bool Function()? onReset;

  /// The label of the primary action, as a verb. The default is "Save".
  final String? submitLabel;

  /// The activity in the loading state, for example "Sending". The default is the [submitLabel], or "Saving" for the default
  /// label "Save".
  final String? loadingLabel;

  /// The other actions, for example a ghost button "Cancel".
  final List<Widget> secondary;

  /// A short status at the start side of the actions, for example "Saved".
  final String? status;

  /// An action that is apart from the others, for example "Delete".
  final Widget? startAction;

  /// The title of the summary for the number of the fields to correct. The number is 0 when only the send failed.
  final String Function(int count)? summaryLabel;

  /// The text in the summary when the send fails with no answer.
  final String? failedLabel;

  /// The name of the form for a screen reader. With a name, the form is a landmark.
  final String? semanticLabel;

  /// True: the form scrolls by itself, and it needs a limited height. False: it has the height of its fields and its actions.
  ///
  /// Null, the usual value: the form looks at its place. It scrolls by itself when its height is limited, and not when a scroll
  /// view gives it all the height that it needs.
  final bool? scrolls;

  /// Controls the scroll of the form.
  final ScrollController? scrollController;

  /// The space around the fields and the actions. The actions at the bottom edge of a phone get only its sides.
  ///
  /// Null is correct in a `MonoPageBody` and in a sheet: the page or the sheet gives the space, and in a `MonoSheet` with
  /// `scrolls: false`, the form adds the space of a sheet. In a different page, for example in a `Scaffold`, give the margin:
  ///
  /// ```dart
  /// padding: EdgeInsets.all(MonoWindow.of(context).pageMargin),
  /// ```
  final EdgeInsetsGeometry? padding;

  /// The fields and the sections.
  ///
  /// Each field that is in the tree gives its value and its errors, also in a closed `MonoAccordion` or in a tab that the user
  /// did not open. A lazy list, for example `ListView.builder`, builds a field only near the view. A field that was never built
  /// is not in the data, and the form does not examine it. After its first build, it stays in the form.
  ///
  /// Each name is there one time. When an animation puts one field in the place of another one, for example in an
  /// `AnimatedSwitcher`, the two can have the same name: only the new field counts.
  final List<Widget> children;

  /// The answer of [onSubmit] that ends the send with no success and no error, for example when the user says no to a
  /// question of the app.
  static const MonoFormErrors stopped = {'stopped': null};

  /// The controller of the nearest form, or null.
  static MonoFormController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ControllerScope>()?.controller;

  /// The controller of the nearest form.
  static MonoFormController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'There is no MonoForm above this widget.');
    return controller!;
  }

  @override
  State<MonoForm> createState() => _MonoFormState();
}

class _ControllerScope extends InheritedWidget {
  const _ControllerScope({required this.controller, required super.child});

  final MonoFormController controller;

  @override
  bool updateShouldNotify(_ControllerScope oldWidget) => controller != oldWidget.controller;
}

class _MonoFormState extends State<MonoForm> implements FormHost {
  MonoFormController? _own;
  late MonoFormController _controller = _take();
  FormEngine get _engine => engineOf(_controller)!;

  // The fields and the bar keep their state when the layout changes.
  final GlobalKey _fields = GlobalKey();
  final GlobalKey _bar = GlobalKey();
  final FormSummaryController _summary = FormSummaryController();
  List<FormProblem> get _problems => _engine.problems;

  /// True when the place of the form has a limited height. Null while the form has the correct layout from its start.
  bool? _isLimited;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(MonoForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    _disconnect();
    if (widget.controller != null) {
      // The fields go to the new controller in this build.
      final old = _own;
      _own = null;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    _controller = _take();
    _connect();
  }

  MonoFormController _take() => widget.controller ?? (_own ??= MonoFormController());

  void _connect() => _engine
    ..attach(this)
    ..addListener(_onEngine);

  void _disconnect() => _engine
    ..removeListener(_onEngine)
    ..detach(this);

  @override
  void dispose() {
    _disconnect();
    _own?.dispose();
    _summary.dispose();
    super.dispose();
  }

  void _onEngine() {
    if (_summary.hasFocus) _problems.isEmpty ? _engine.focusFirst() : _summary.keepFocus(_problems);
    setState(() {});
  }

  /// Called after a frame in which the form had the wrong layout for its place.
  void _onPlace({required bool isLimited}) {
    if (!mounted) return;
    if ((widget.scrolls ?? false) && !isLimited) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            'A MonoForm with scrolls: true needs a limited height.\n'
            'In a scroll view or in showMonoSheet, do not give MonoForm.scrolls.',
          ),
          library: 'monorithm_ui',
        ),
      );
    }
    setState(() => _isLimited = isLimited);
  }

  @override
  String get failedText => widget.failedLabel ?? MonoLocalizations.of(context).formFailed;

  @override
  void emit(MonoMoment moment) => emitMoment(context, moment, source: 'form');

  @override
  void goToSummary() => _summary.show(margin: FormGeometry(context.mono).summaryScrollMargin);

  /// A result of a field waits: when the same press or the same key sends the form, only the form emits a moment.
  void _onMoment(MonoMomentEvent event) {
    void pass() {
      if (mounted) emitMoment(context, event.moment, variant: event.variant, source: event.source);
    }

    switch (event.moment) {
      case MonoMoment.error || MonoMoment.warning || MonoMoment.success:
        scheduleMicrotask(() {
          if (!_engine.isQuiet) pass();
        });
      case _:
        pass();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mono = context.mono;
    final words = MonoLocalizations.of(context);
    final gap = mono.space.fieldGap;
    final fields = MonoFeedback(
      key: _fields,
      silent: true,
      onMoment: _onMoment,
      child: AutofillGroup(
        // Only a send that is complete keeps the data.
        onDisposeAction: AutofillContextAction.cancel,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_problems.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: gap),
                child: FormSummary(
                  controller: _summary,
                  title: _title(context),
                  problems: _problems,
                  onPressed: _engine.goTo,
                ),
              ),
            FieldColumn(children: widget.children),
          ],
        ),
      ),
    );
    final bar = MonoActionBar(
      key: _bar,
      status: widget.status,
      startAction: widget.startAction,
      secondary: widget.secondary,
      primary: MonoButton.submit(
        loading: _engine.isSending,
        loadingLabel: widget.loadingLabel ?? widget.submitLabel ?? words.formSubmitting,
        child: Text(widget.submitLabel ?? words.formSubmit),
      ),
    );
    final label = widget.semanticLabel;
    // Only the layout knows the height of the place. A scroll view around the form is nearly always the correct answer before.
    final isFixed = widget.scrolls == false;
    final scrolls =
        !isFixed && (_isLimited ?? widget.scrolls ?? Scrollable.maybeOf(context, axis: Axis.vertical) == null);
    final isInSheet = BottomEdge.isBuiltInSurface(context);
    final maxWidth = formWidthOf(context);
    // A sheet gives the space only to the content that it scrolls.
    final space = mono.space;
    final sheetSpace = EdgeInsets.fromLTRB(space.x4, space.x2, space.x4, space.x4);
    final padding = (widget.padding ?? (isInSheet && scrolls ? sheetSpace : EdgeInsets.zero)).resolve(
      Directionality.of(context),
    );
    Widget form = _ControllerScope(
      controller: _controller,
      child: FormScope(
        registry: _engine,
        child: scrolls && MonoWindow.of(context).opensSheets
            ? Padding(
                // The actions have the width of the fields.
                padding: padding.copyWith(top: 0, bottom: 0),
                child: MonoActionBarView(
                  bar: bar,
                  flush: true,
                  maxWidth: maxWidth,
                  controller: widget.scrollController,
                  child: Padding(
                    padding: EdgeInsets.only(top: padding.top, bottom: padding.bottom + gap),
                    child: fields,
                  ),
                ),
              )
            : _column(
                context,
                fields,
                bar,
                padding: padding,
                maxWidth: maxWidth,
                isInSheet: isInSheet,
                scrolls: scrolls,
              ),
      ),
    );
    if (!isFixed) form = _Place(scrolls: scrolls, onWrong: _onPlace, child: form);
    // A field asks for its row only in the lists of the form.
    form = NotificationListener<FormKeepAlive>(
      onNotification: (_) => true,
      child: FormWidth(margin: padding.horizontal, child: form),
    );
    // On a phone, a screen reader reads a name one time: at the heading or the section that shows it, or else at the form.
    final isShown = stopsAtGroups && widget.children.any((it) => it is MonoFormSection && it.title == label);
    if (label == null) return form;
    return ListName(
      label,
      builder: (context, name) => Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.form,
        label: isShown ? null : name,
        child: form,
      ),
    );
  }

  String _title(BuildContext context) {
    final count = _problems.where((problem) => problem.field != null).length;
    if (widget.summaryLabel case final label?) return label(count);
    final words = MonoLocalizations.of(context);
    return count == 0 ? words.formNotSent : words.formSummary(MonoFormats.of(context).number(count), count);
  }

  /// The actions at the end of the fields, below a line.
  Widget _column(
    BuildContext context,
    Widget fields,
    Widget bar, {
    required EdgeInsets padding,
    required double maxWidth,
    required bool isInSheet,
    required bool scrolls,
  }) {
    final mono = context.mono;
    final geometry = FormGeometry(mono);
    final column = Align(
      alignment: AlignmentDirectional.topStart,
      heightFactor: scrolls ? null : 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            fields,
            SizedBox(height: mono.space.fieldGap),
            ColoredBox(
              color: mono.color.lineSubtle,
              child: SizedBox(height: geometry.actionsLineWidth),
            ),
            SizedBox(height: geometry.actionsPadding),
            bar,
          ],
        ),
      ),
    );
    if (!scrolls) return Padding(padding: padding, child: column);
    // A sheet ends above the keyboard, and it gives the safe area as the padding.
    final covered = isInSheet ? MediaQuery.paddingOf(context).bottom : BottomEdge.of(context);
    return SideClip(
      child: SingleChildScrollView(
        controller: widget.scrollController,
        clipBehavior: Clip.none,
        padding: padding.copyWith(bottom: padding.bottom + covered),
        child: column,
      ),
    );
  }
}

/// The place of a form. Only a place with a limited height needs a form that scrolls by itself. When [child] is the wrong one, it
/// does not show in this frame and gives no error about its layout, and the form makes the correct one for the next frame.
class _Place extends SingleChildRenderObjectWidget {
  const _Place({required this.scrolls, required this.onWrong, required super.child});

  /// True when [child] scrolls by itself.
  final bool scrolls;

  /// Called after a frame with the wrong child.
  final void Function({required bool isLimited}) onWrong;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPlace(scrolls, onWrong);

  @override
  void updateRenderObject(BuildContext context, _RenderPlace renderObject) => renderObject
    ..onWrong = onWrong
    ..scrolls = scrolls;
}

class _RenderPlace extends RenderProxyBox {
  _RenderPlace(this._scrolls, this.onWrong);

  void Function({required bool isLimited}) onWrong;

  bool _scrolls;
  set scrolls(bool value) {
    if (value == _scrolls) return;
    _scrolls = value;
    markNeedsLayout();
  }

  bool _isWrong = false;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.hasBoundedHeight == _scrolls ? super.computeDryLayout(constraints) : constraints.smallest;

  @override
  void performLayout() {
    final isLimited = constraints.hasBoundedHeight;
    _isWrong = isLimited != _scrolls;
    if (!_isWrong) return super.performLayout();
    child?.layout(constraints.copyWith(maxHeight: isLimited ? double.infinity : constraints.minHeight));
    size = constraints.smallest;
    WidgetsBinding.instance.addPostFrameCallback((_) => onWrong(isLimited: isLimited));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_isWrong) super.paint(context, offset);
  }
}
