import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import '../../providers/settings_provider.dart';
import '../../l10n/app_localizations.dart';
import 'settings_widgets.dart';

void showFontPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  const fonts = [
    ('Roboto', 'Roboto'),
    ('Cairo', 'Cairo'),
    ('Amiri', 'Amiri'),
    ('Noto Naskh Arabic', 'Noto Naskh'),
    ('Tajawal', 'Tajawal'),
    ('monospace', 'Monospace'),
  ];
  showBottomPicker<String>(
    ctx,
    title: t.chooseFont,
    headerIcon: Symbols.font_download_rounded,
    currentValue: s.subtitleSettings.fontFamily,
    items: [for (final f in fonts) (f.$1, f.$2, Symbols.text_fields_rounded)],
    onSelected: (v) =>
        s.updateSubtitleSettings(s.subtitleSettings.copyWith(fontFamily: v)),
  );
}

void showBoostDialog(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showSliderSheet(
    ctx,
    title: t.chooseBoost,
    icon: Symbols.volume_up_rounded,
    initial: s.defaultAudioBoost,
    min: 50,
    max: 200,
    divisions: 30,
    format: (v) => '${v.round()}%',
    onSave: s.setDefaultAudioBoost,
  );
}

void showAudioLanguagePicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  final langs = {
    'ara': t.arabicLanguageOption,
    'eng': t.englishLanguageOption,
    'fra': t.frenchLanguageOption,
    'spa': 'Español',
    'jpn': '日本語',
  };
  showBottomPicker<String>(
    ctx,
    title: t.chooseAudioLanguage,
    headerIcon: Symbols.graphic_eq_rounded,
    currentValue: s.preferredAudioLanguage,
    items: [
      for (final e in langs.entries) (e.key, e.value, Symbols.language_rounded)
    ],
    onSelected: s.setPreferredAudioLanguage,
  );
}

void showEncodingPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  const encodings = ['UTF-8', 'UTF-16', 'Windows-1256', 'ISO-8859-6'];
  showBottomPicker<String>(
    ctx,
    title: t.chooseEncoding,
    headerIcon: Symbols.code_rounded,
    currentValue: s.subtitleEncoding,
    items: [for (final e in encodings) (e, e, Symbols.text_fields_rounded)],
    onSelected: s.setSubtitleEncoding,
  );
}

void showSubtitleLanguagePicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  final langs = {
    'ara': t.arabicLanguageOption,
    'eng': t.englishLanguageOption,
    'fra': t.frenchLanguageOption,
    'spa': 'Español',
    'deu': 'Deutsch',
    'ita': 'Italiano',
  };
  showBottomPicker<String>(
    ctx,
    title: t.chooseSubtitleLanguage,
    headerIcon: Symbols.subtitles_rounded,
    currentValue: s.subtitleSettings.autoLanguage,
    items: [
      for (final e in langs.entries) (e.key, e.value, Symbols.language_rounded)
    ],
    onSelected: (v) =>
        s.updateSubtitleSettings(s.subtitleSettings.copyWith(autoLanguage: v)),
  );
}

/// ورقة إدخال نصي بنمط Expressive (عنوان + حقل + أزرار).
void _showTextInputSheet(
  BuildContext ctx, {
  required String title,
  required IconData icon,
  String? hint,
  required TextEditingController controller,
  required String hintText,
  TextInputType? keyboardType,
  required void Function(String) onSave,
}) {
  final t = AppLocalizations.of(ctx)!;
  showModalBottomSheet<void>(
    context: ctx,
    isScrollControlled: true,
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(title: title, subtitle: hint, icon: icon),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: TextField(
                  controller: controller,
                  keyboardType: keyboardType,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: hintText,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 18),
                  ),
                ),
              ),
              SheetActions(
                cancelLabel: t.cancel,
                confirmLabel: t.okButton,
                onCancel: () => Navigator.pop(sheetCtx),
                onConfirm: () {
                  onSave(controller.text);
                  Navigator.pop(sheetCtx);
                },
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(controller.dispose);
}

void showOpenSubtitlesApiKeyDialog(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  _showTextInputSheet(
    ctx,
    title: t.openSubtitlesApiKeyOption,
    hint: t.openSubtitlesApiKeyDialogHint,
    icon: Symbols.vpn_key_rounded,
    controller: TextEditingController(text: s.openSubtitlesApiKey),
    hintText: 'API Key',
    onSave: s.setOpenSubtitlesApiKey,
  );
}

void showSyncDialog(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  _showTextInputSheet(
    ctx,
    title: t.syncDefault,
    icon: Symbols.sync_rounded,
    controller:
        TextEditingController(text: s.defaultSubtitleSync.toStringAsFixed(1)),
    hintText: t.exampleSync,
    keyboardType:
        const TextInputType.numberWithOptions(decimal: true, signed: true),
    onSave: (text) {
      final value = double.tryParse(text);
      if (value != null) s.setDefaultSubtitleSync(value);
    },
  );
}

void showThemePicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showBottomPicker<ThemeMode>(
      ctx,
      title: t.chooseAppearance,
      headerIcon: Symbols.contrast_rounded,
      currentValue: s.themeMode,
      items: [
        (ThemeMode.dark, t.themeDark, Symbols.dark_mode_rounded),
        (ThemeMode.light, t.themeLight, Symbols.light_mode_rounded),
        (ThemeMode.system, t.themeSystem, Symbols.brightness_auto_rounded),
      ],
      onSelected: s.setThemeMode);
}

void showLanguagePicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showBottomPicker<String>(
      ctx,
      title: t.chooseLanguage,
      headerIcon: Symbols.language_rounded,
      currentValue: s.appLanguageCode,
      items: [
        ('system', t.systemLanguageOption, Symbols.smartphone_rounded),
        ('ar', t.arabicLanguageOption, Symbols.language_rounded),
        ('en', t.englishLanguageOption, Symbols.language_rounded),
        ('fr', t.frenchLanguageOption, Symbols.language_rounded),
      ],
      onSelected: s.setAppLanguageCode);
}

/// السرعة: شبكة 4 أعمدة؛ المحددة تتحول من مربع مدور إلى كبسولة بلون primary.
void showSpeedPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  const speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  showModalBottomSheet<void>(
    context: ctx,
    builder: (sheetCtx) {
      final cs = Theme.of(sheetCtx).colorScheme;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              title: t.playbackSpeedTitle,
              subtitle: '${s.defaultSpeed}x',
              icon: Symbols.speed_rounded,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.25,
                children: [
                  for (final sp in speeds)
                    Builder(builder: (_) {
                      final selected = s.defaultSpeed == sp;
                      final radius = BorderRadius.circular(selected ? 28 : 16);
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: selected
                              ? cs.primary
                              : cs.surfaceContainerHigh,
                          borderRadius: radius,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: radius,
                            onTap: () {
                              s.setDefaultSpeed(sp);
                              Navigator.pop(sheetCtx);
                            },
                            child: Center(
                              child: Text(
                                '${sp}x',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? cs.onPrimary
                                      : cs.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

void showSortPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showBottomPicker<String>(
      ctx,
      title: t.sortByTitle,
      headerIcon: Symbols.sort_rounded,
      currentValue: s.sortBy,
      items: [
        ('date', t.sortByDate, Symbols.calendar_today_rounded),
        ('name', t.sortByName, Symbols.sort_by_alpha_rounded),
        ('size', t.sortBySize, Symbols.data_usage_rounded),
        ('duration', t.sortByDuration, Symbols.timer_rounded),
      ],
      onSelected: s.setSortBy);
}

void showSeekSecondsPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showBottomPicker<int>(
      ctx,
      title: t.doubleTapSeekTitle,
      headerIcon: Symbols.double_arrow_rounded,
      currentValue: s.doubleTapSeekSeconds,
      items: [
        (5, t.seconds5, Symbols.fast_rewind_rounded),
        (10, t.seconds10, Symbols.fast_rewind_rounded),
        (15, t.seconds15, Symbols.fast_rewind_rounded),
        (30, t.seconds30, Symbols.fast_rewind_rounded),
      ],
      onSelected: s.setDoubleTapSeekSeconds);
}

void showHideDelayPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showBottomPicker<int>(
      ctx,
      title: t.controlsHideDelayTitle,
      headerIcon: Symbols.visibility_off_rounded,
      currentValue: s.controlsHideSeconds,
      items: [
        (2, t.seconds2, Symbols.timer_rounded),
        (4, t.seconds4, Symbols.timer_rounded),
        (6, t.seconds6, Symbols.timer_rounded),
        (10, t.seconds10b, Symbols.timer_rounded),
      ],
      onSelected: s.setControlsHideSeconds);
}

void showLongPressSpeedDialog(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showSliderSheet(
    ctx,
    title: t.longPressSpeedTitle,
    icon: Symbols.fast_forward_rounded,
    initial: s.longPressSpeedValue,
    min: 1.5,
    max: 4.0,
    divisions: 10,
    format: (v) => '${v.toStringAsFixed(2)}x',
    onSave: s.setLongPressSpeedValue,
  );
}

void showGestureSensitivityDialog(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  showSliderSheet(
    ctx,
    title: t.gestureSensitivityTitle,
    icon: Symbols.touch_app_rounded,
    initial: s.gestureSensitivity,
    min: 0.5,
    max: 2.0,
    divisions: 15,
    format: (v) => '${(v * 100).round()}%',
    onSave: s.setGestureSensitivity,
  );
}

void showThemeColorPicker(BuildContext ctx, SettingsProvider s) {
  final t = AppLocalizations.of(ctx)!;
  Color selected = s.themeSeedColor;
  showDialog(
    context: ctx,
    builder: (dialogCtx) => AlertDialog(
      title: Text(t.themeColorOption),
      content: SingleChildScrollView(
        child: ColorPicker(
          color: selected,
          onColorChanged: (c) => selected = c,
          pickersEnabled: const <ColorPickerType, bool>{
            ColorPickerType.both: false,
            ColorPickerType.primary: true,
            ColorPickerType.accent: false,
            ColorPickerType.wheel: true,
          },
          enableShadesSelection: true,
          showColorName: false,
          showColorCode: false,
          heading: null,
          subheading: null,
          wheelSubheading: null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogCtx),
          child: Text(t.cancel),
        ),
        FilledButton(
          onPressed: () {
            s.setThemeSeedColor(selected);
            Navigator.pop(dialogCtx);
          },
          child: Text(t.okButton),
        ),
      ],
    ),
  );
}
