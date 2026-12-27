import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app/mono_window.dart';
import '../../base/bottom_edge.dart';
import '../../base/field_value.dart';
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
import 'form_section.dart';
import 'form_summary.dart';

export 'form_controller.dart' hide engineOf;
export 'form_section.dart' show MonoFormSection;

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
///     MonoTextField(label: 'Name', name: 'name', validator: (value) => value.isEmpty ? 'Enter your name.' : null),
///   ],
/// )
/// ```
///
/// Each field with a name gives its value. The fields find the form by themselves, in each depth. A `MonoButton.submit` in
/// [secondary] sends the form with an action of its own, for example "Save as a draft".
///
/// The form scrolls by itself and fills the place that it gets, thus it is not in a scroll view. On a phone its actions then
/// stay at the bottom edge, above the on-screen keyboard. For a form in a scroll view or in `showMonoSheet`, set [scrolls] to
/// false: then the actions are at the end of the fields.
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
    this.scrolls = true,
    this.scrollController,
    this.padding = EdgeInsets.zero,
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
  /// validator: (data) => {'': data['email'] == '' && data['phone'] == '' ? 'Enter an email or a phone number.' : null},
  /// ```
  final MonoFormErrors? Function(MonoFormData data)? validator;

  /// Called before a reset. False stops it.
  final bool Function()? onReset;

  /// The label of the primary action, as a verb. The default is "Save".
  final String? submitLabel;

  /// The activity in the loading state. The default is "Saving".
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

  /// False for a form in a scroll view of the page, or in a sheet that scrolls by itself. A form that scrolls needs a limited
  /// height.
  final bool scrolls;

  /// Controls the scroll of the form.
  final ScrollController? scrollController;

  /// The space around the fields of a form that scrolls, for example 20 px below an app bar. It scrolls with the fields. The
  /// actions at the bottom edge of a phone do not get it.
  final EdgeInsetsGeometry padding;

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
        loadingLabel: widget.loadingLabel ?? MonoLocalizations.of(context).formSubmitting,
        child: Text(widget.submitLabel ?? MonoLocalizations.of(context).formSubmit),
      ),
    );
    final label = widget.semanticLabel;
    Widget form = _ControllerScope(
      controller: _controller,
      child: FormScope(
        registry: _engine,
        child: widget.scrolls && MonoWindow.of(context).opensSheets
            ? MonoActionBarView(
                bar: bar,
                flush: true,
                maxWidth: mono.size.formMaxWidth,
                controller: widget.scrollController,
                child: Padding(
                  padding: widget.padding.add(EdgeInsets.only(bottom: gap)),
                  child: fields,
                ),
              )
            : _column(context, fields, bar),
      ),
    );
    if (widget.scrolls) form = _LimitedHeight(window: MediaQuery.sizeOf(context).height, child: form);
    // A field asks for its row only in the lists of the form.
    form = NotificationListener<FormKeepAlive>(onNotification: (_) => true, child: form);
    return label == null
        ? form
        : Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.form, label: label, child: form);
  }

  String _title(BuildContext context) {
    final count = _problems.where((problem) => problem.field != null).length;
    if (widget.summaryLabel case final label?) return label(count);
    final words = MonoLocalizations.of(context);
    return count == 0 ? words.formNotSent : words.formSummary(MonoFormats.of(context).number(count), count);
  }

  Widget _limited(BuildContext context, Widget child) => Align(
    alignment: AlignmentDirectional.topStart,
    heightFactor: widget.scrolls ? null : 1,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: context.mono.size.formMaxWidth),
      child: child,
    ),
  );

  /// The actions at the end of the fields, below a line.
  Widget _column(BuildContext context, Widget fields, Widget bar) {
    final mono = context.mono;
    final geometry = FormGeometry(mono);
    final column = _limited(
      context,
      Column(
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
    );
    if (!widget.scrolls) return column;
    // A sheet ends above the keyboard, and it gives the safe area as the padding.
    final covered = _isInSheet(context) ? MediaQuery.paddingOf(context).bottom : BottomEdge.of(context);
    return SideClip(
      child: SingleChildScrollView(
        controller: widget.scrollController,
        clipBehavior: Clip.none,
        padding: widget.padding.add(EdgeInsets.only(bottom: covered)),
        child: column,
      ),
    );
  }

  static bool _isInSheet(BuildContext context) {
    var isIn = false;
    context.visitAncestorElements(
      (element) => !(isIn = element is RenderObjectElement && element.renderObject is SurfaceOnItsWay),
    );
    return isIn;
  }
}

/// The place of a form that scrolls. With no limited height, for example in a scroll view, it tells the developer what to do,
/// and the form gets the height of the window. Thus there is one error, and not a series of errors about the layout.
class _LimitedHeight extends SingleChildRenderObjectWidget {
  const _LimitedHeight({required this.window, required super.child});

  final double window;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLimitedHeight(window);

  @override
  void updateRenderObject(BuildContext context, _RenderLimitedHeight renderObject) => renderObject.window = window;
}

class _RenderLimitedHeight extends RenderProxyBox {
  _RenderLimitedHeight(this._window);

  double _window;
  set window(double value) {
    if (value == _window) return;
    _window = value;
    markNeedsLayout();
  }

  bool _isTold = false;

  BoxConstraints _limit(BoxConstraints outer) =>
      outer.hasBoundedHeight ? outer : outer.copyWith(maxHeight: math.max(outer.minHeight, _window));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      child?.getDryLayout(_limit(constraints)) ?? _limit(constraints).smallest;

  @override
  void performLayout() {
    if (!constraints.hasBoundedHeight && !_isTold) {
      _isTold = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            'A MonoForm that scrolls needs a limited height.\n'
            'In a scroll view or in showMonoSheet, set MonoForm.scrolls to false.',
          ),
          library: 'monorithm_ui',
        ),
      );
    }
    final inner = _limit(constraints);
    child?.layout(inner, parentUsesSize: true);
    size = child?.size ?? inner.smallest;
  }
}
