import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'words/accordion_words.dart';
import 'words/action_bar_words.dart';
import 'words/address_field_words.dart';
import 'words/alert_words.dart';
import 'words/app_bar_words.dart';
import 'words/app_shell_words.dart';
import 'words/audio_player_words.dart';
import 'words/audio_recorder_words.dart';
import 'words/avatar_words.dart';
import 'words/badge_words.dart';
import 'words/bottom_sheet_words.dart';
import 'words/breadcrumb_words.dart';
import 'words/button_words.dart';
import 'words/card_words.dart';
import 'words/chart_words.dart';
import 'words/checkbox_words.dart';
import 'words/chip_words.dart';
import 'words/code_entry_words.dart';
import 'words/combobox_words.dart';
import 'words/command_menu_words.dart';
import 'words/common_words.dart';
import 'words/composer_words.dart';
import 'words/data_table_words.dart';
import 'words/date_picker_words.dart';
import 'words/date_range_picker_words.dart';
import 'words/deadline_notice_words.dart';
import 'words/dialog_words.dart';
import 'words/document_row_words.dart';
import 'words/document_viewer_words.dart';
import 'words/empty_state_words.dart';
import 'words/feed_video_words.dart';
import 'words/file_upload_words.dart';
import 'words/form_words.dart';
import 'words/gallery_words.dart';
import 'words/icon_button_words.dart';
import 'words/identity_line_words.dart';
import 'words/image_frame_words.dart';
import 'words/key_value_list_words.dart';
import 'words/list_row_words.dart';
import 'words/locale_picker_words.dart';
import 'words/menu_words.dart';
import 'words/meter_words.dart';
import 'words/multi_combobox_words.dart';
import 'words/navigation_rail_words.dart';
import 'words/notification_list_words.dart';
import 'words/option_group_words.dart';
import 'words/pagination_words.dart';
import 'words/phone_field_words.dart';
import 'words/popover_words.dart';
import 'words/progress_words.dart';
import 'words/prose_words.dart';
import 'words/radio_group_words.dart';
import 'words/rich_text_editor_words.dart';
import 'words/segmented_control_words.dart';
import 'words/select_words.dart';
import 'words/sidebar_words.dart';
import 'words/slider_words.dart';
import 'words/stepper_words.dart';
import 'words/steps_words.dart';
import 'words/switch_words.dart';
import 'words/tab_bar_words.dart';
import 'words/tabs_words.dart';
import 'words/text_words.dart';
import 'words/text_field_words.dart';
import 'words/timeline_words.dart';
import 'words/toast_words.dart';
import 'words/tooltip_words.dart';
import 'words/video_player_words.dart';

/// Each text that the package writes, in English.
///
/// An app with a different human language extends this class and gives it with its own delegate, or with [MonoWords]:
///
/// ```dart
/// class GermanWords extends MonoLocalizations {
///   const GermanWords();
///   @override
///   String get commonClose => 'Schliessen';
///   @override
///   String comboboxCount(String count, int amount) => amount == 1 ? '$count Ergebnis' : '$count Ergebnisse';
/// }
/// ```
///
/// The rules of the members:
///
/// - The name starts with the name of the component. The words that more than one component uses start with `common`.
/// - An action of a component has the common word as its default. Thus a translation of [commonClose] is the text of each
///   close button, and an app can still give [dialogClose] a different text.
/// - A text with a value is a method that gives the full text, because each human language has its own sequence of words.
/// - A number comes as a text that has the format of the locale (see `MonoFormats`). A text that can have a plural form also
///   gets the number itself as `amount`.
@immutable
class MonoLocalizations
    with
        CommonWords,
        AccordionWords,
        ActionBarWords,
        AddressFieldWords,
        AlertWords,
        AppBarWords,
        AppShellWords,
        AudioPlayerWords,
        AudioRecorderWords,
        AvatarWords,
        BadgeWords,
        BottomSheetWords,
        BreadcrumbWords,
        ButtonWords,
        CardWords,
        ChartWords,
        CheckboxWords,
        ChipWords,
        CodeEntryWords,
        ComboboxWords,
        CommandMenuWords,
        ComposerWords,
        DataTableWords,
        DatePickerWords,
        DateRangePickerWords,
        DeadlineNoticeWords,
        DialogWords,
        DocumentRowWords,
        DocumentViewerWords,
        EmptyStateWords,
        FeedVideoWords,
        FileUploadWords,
        FormWords,
        GalleryWords,
        IconButtonWords,
        IdentityLineWords,
        ImageFrameWords,
        KeyValueListWords,
        ListRowWords,
        LocalePickerWords,
        MenuWords,
        MeterWords,
        MultiComboboxWords,
        NavigationRailWords,
        NotificationListWords,
        OptionGroupWords,
        PaginationWords,
        PhoneFieldWords,
        PopoverWords,
        ProgressWords,
        ProseWords,
        RadioGroupWords,
        RichTextEditorWords,
        SegmentedControlWords,
        SelectWords,
        SidebarWords,
        SliderWords,
        StepperWords,
        StepsWords,
        SwitchWords,
        TabBarWords,
        TabsWords,
        TextWords,
        TextFieldWords,
        TimelineWords,
        ToastWords,
        TooltipWords,
        VideoPlayerWords {
  /// The English texts.
  const MonoLocalizations();

  /// The delegate for the English texts. An app that has all its texts in English does not need it: [of] gives the same
  /// texts with no delegate.
  static const LocalizationsDelegate<MonoLocalizations> delegate = _MonoLocalizationsDelegate();

  /// The texts for [context]: those of the nearest [MonoWords], else those of the delegate of the app, else English.
  static MonoLocalizations of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WordsScope>()?.words ??
      Localizations.of<MonoLocalizations>(context, MonoLocalizations) ??
      const MonoLocalizations();
}

/// Gives [words] to the widgets below it, with no delegate. A [Localizations] below it does not change them.
class MonoWords extends StatelessWidget {
  /// Applies [words] to [child].
  const MonoWords({super.key, required this.words, required this.child});

  /// The texts of the package.
  final MonoLocalizations words;

  /// The widgets that get the texts.
  final Widget child;

  @override
  Widget build(BuildContext context) => _WordsScope(words: words, child: child);
}

/// It is an [InheritedTheme], thus a surface that its widgets open has the same words.
class _WordsScope extends InheritedTheme {
  const _WordsScope({required this.words, required super.child});

  final MonoLocalizations words;

  @override
  Widget wrap(BuildContext context, Widget child) => _WordsScope(words: words, child: child);

  @override
  bool updateShouldNotify(_WordsScope oldWidget) => words != oldWidget.words;
}

class _MonoLocalizationsDelegate extends LocalizationsDelegate<MonoLocalizations> {
  const _MonoLocalizationsDelegate();

  /// Each locale: the texts are English when the app has no translation.
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MonoLocalizations> load(Locale locale) => SynchronousFuture(const MonoLocalizations());

  @override
  bool shouldReload(_MonoLocalizationsDelegate old) => false;

  @override
  String toString() => 'MonoLocalizations.delegate';
}
