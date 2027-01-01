import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';

// ───────── settings widgets ─────────

Widget settingsHeader(BuildContext ctx, String title, IconData icon) {
  final cs = Theme.of(ctx).colorScheme;
  return Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Row(children: [
      Icon(icon, size: 18, color: cs.primary),
      const SizedBox(width: 8),
      Text(title, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 13)),
    ]),
  );
}

Widget settingsCard(BuildContext ctx, List<Widget> children) {
  final cs = Theme.of(ctx).colorScheme;
  return Container(
    decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(24)),
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
}

Widget settingsDivider() => const Divider(height: 1, indent: 56);

Widget settingsSwitchTile(
  BuildContext ctx, {
  required IconData icon,
  required String title,
  required String subtitle,
  required bool value,
  required void Function(bool) onChanged,
}) {
  final cs = Theme.of(ctx).colorScheme;
  return ListTile(
    leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: value ? cs.primaryContainer : cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: value ? cs.onPrimaryContainer : cs.onSurfaceVariant, size: 22)),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Switch(value: value, onChanged: onChanged),
    onTap: () => onChanged(!value),
  );
}

Widget settingsChoiceTile(
  BuildContext ctx, {
  required IconData icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
}) {
  final cs = Theme.of(ctx).colorScheme;
  return ListTile(
    leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: cs.onSurfaceVariant, size: 22)),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Icon(Symbols.chevron_right_rounded, color: cs.onSurfaceVariant, size: 20),
    onTap: onTap,
  );
}

String langName(String code) {
  const names = {
    'ara': 'العربية',
    'eng': 'English',
    'fra': 'Français',
    'spa': 'Español',
    'deu': 'Deutsch',
    'ita': 'Italiano',
    'jpn': '日本語',
  };
  return names[code] ?? code.toUpperCase();
}

String themeName(ThemeMode m, AppLocalizations t) => switch (m) {
      ThemeMode.dark => t.themeDark,
      ThemeMode.light => t.themeLight,
      ThemeMode.system => t.themeSystem,
    };

String languageDisplayName(String code, AppLocalizations t) => switch (code) {
      'ar' => t.arabicLanguageOption,
      'en' => t.englishLanguageOption,
      'fr' => t.frenchLanguageOption,
      _ => t.systemLanguageOption,
    };

String sortName(String s, AppLocalizations t) => switch (s) {
      'name' => t.sortByName,
      'size' => t.sortBySize,
      'duration' => t.sortByDuration,
      _ => t.sortByDate,
    };

// ─────────────────────────────────────────────────────────────────────────
//  Material 3 Expressive — أدوات مشتركة لأوراق الاختيار والمنزلقات
// ─────────────────────────────────────────────────────────────────────────

/// رأس ورقة سفلية: أيقونة tonal بزوايا مرنة + عنوان كبير + سطر ثانوي اختياري.
class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  /// Not drawn: sheet headers are title-only.
  final IconData? icon;

  const SheetHeader({super.key, required this.title, this.subtitle, this.icon});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 4, 24, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        height: 1.2)),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// صف أزرار الورقة: إلغاء (نصي) + تأكيد (مملوء) بشكل Stadium.
class SheetActions extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final String cancelLabel;
  final String confirmLabel;

  const SheetActions({
    super.key,
    required this.onCancel,
    required this.onConfirm,
    required this.cancelLabel,
    required this.confirmLabel,
  });

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();
    const textStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 16),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: onCancel,
              style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: shape,
                  textStyle: textStyle),
              child: Text(cancelLabel),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: onConfirm,
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: shape,
                  textStyle: textStyle),
              child: Text(confirmLabel),
            ),
          ),
        ],
      ),
    );
  }
}

/// خيار واحد في ورقة الاختيار. المجموعة متصلة بزوايا صغيرة بين العناصر،
/// والعنصر المحدد يتحول (morph) إلى شكل كبسولة بلون primaryContainer.
class _PickerOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  const _PickerOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.first,
    required this.last,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = selected
        ? BorderRadius.circular(28)
        : BorderRadius.vertical(
            top: Radius.circular(first ? 28 : 8),
            bottom: Radius.circular(last ? 28 : 8),
          );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? cs.primaryContainer : cs.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected ? cs.primary : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(selected ? 20 : 14),
                      ),
                      child: Icon(icon,
                          size: 21,
                          color: selected ? cs.onPrimary : cs.onSurfaceVariant),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? cs.onPrimaryContainer : cs.onSurface,
                          fontSize: 15.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(Symbols.check_circle_rounded,
                          fill: 1, color: cs.onPrimaryContainer),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ورقة اختيار عامة بنمط Expressive.
Future<void> showBottomPicker<T>(
  BuildContext ctx, {
  required String title,
  required List<(T, String, IconData)> items,
  required T currentValue,
  required void Function(T) onSelected,
  IconData? headerIcon,
}) {
  return showModalBottomSheet<void>(
    context: ctx,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetCtx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: title, icon: headerIcon),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (var i = 0; i < items.length; i++)
                  _PickerOption(
                    icon: items[i].$3,
                    label: items[i].$2,
                    selected: currentValue == items[i].$1,
                    first: i == 0,
                    last: i == items.length - 1,
                    onTap: () {
                      onSelected(items[i].$1);
                      Navigator.pop(sheetCtx);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ─────────────────────────── المنزلق ───────────────────────────

/// مقبض كبسولة عمودي (شكل Slider في Material 3 Expressive).
class _PillThumbShape extends SliderComponentShape {
  const _PillThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(6, 40);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final w = 6.0 - 2.0 * activationAnimation.value; // يضيق عند اللمس
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w, height: 40),
      Radius.circular(w / 2),
    );
    context.canvas.drawRRect(
        rrect, Paint()..color = sliderTheme.thumbColor ?? const Color(0xFF6750A4));
  }
}

SliderThemeData expressiveSliderTheme(BuildContext ctx) {
  final cs = Theme.of(ctx).colorScheme;
  return SliderTheme.of(ctx).copyWith(
    trackHeight: 16,
    thumbShape: const _PillThumbShape(),
    overlayShape: SliderComponentShape.noOverlay,
    tickMarkShape: SliderTickMarkShape.noTickMark,
    activeTrackColor: cs.primary,
    inactiveTrackColor: cs.secondaryContainer,
    thumbColor: cs.primary,
  );
}

/// منزلق بنمط Expressive: مسار سميك + مقبض كبسولة.
class ExpressiveSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  const ExpressiveSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: expressiveSliderTheme(context),
      child: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
      ),
    );
  }
}

/// ورقة منزلق: قيمة كبيرة في الأعلى + منزلق Expressive + أزرار.
Future<void> showSliderSheet(
  BuildContext ctx, {
  required String title,
  required IconData icon,
  required double initial,
  required double min,
  required double max,
  required String Function(double) format,
  required void Function(double) onSave,
  int? divisions,
}) {
  final t = AppLocalizations.of(ctx)!;
  double val = initial.clamp(min, max).toDouble();
  return showModalBottomSheet<void>(
    context: ctx,
    builder: (sheetCtx) => SafeArea(
      child: StatefulBuilder(
        builder: (context, setState) {
          final cs = Theme.of(context).colorScheme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(title: title, icon: icon),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(vertical: 18),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(28),
                ),
                alignment: Alignment.center,
                child: Text(
                  format(val),
                  style: TextStyle(
                    color: cs.primary,
                    fontSize: 44,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ExpressiveSlider(
                  value: val,
                  min: min,
                  max: max,
                  divisions: divisions,
                  onChanged: (v) => setState(() => val = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(format(min),
                        style: TextStyle(
                            color: cs.onSurfaceVariant, fontSize: 12.5)),
                    Text(format(max),
                        style: TextStyle(
                            color: cs.onSurfaceVariant, fontSize: 12.5)),
                  ],
                ),
              ),
              SheetActions(
                cancelLabel: t.cancel,
                confirmLabel: t.okButton,
                onCancel: () => Navigator.pop(sheetCtx),
                onConfirm: () {
                  onSave(val);
                  Navigator.pop(sheetCtx);
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}


/// خيار بعنوان وسطر ثانوي اختياري، ضمن مجموعة متصلة (يُستخدم في أوراق الاختيار).
class ExpressiveOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final bool first;
  final bool last;
  final bool monoTitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const ExpressiveOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.selected = false,
    this.first = false,
    this.last = false,
    this.monoTitle = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = selected
        ? BorderRadius.circular(28)
        : BorderRadius.vertical(
            top: Radius.circular(first ? 28 : 8),
            bottom: Radius.circular(last ? 28 : 8),
          );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? cs.primaryContainer : cs.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected ? cs.primary : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(selected ? 20 : 14),
                      ),
                      child: Icon(icon,
                          size: 21,
                          color: selected ? cs.onPrimary : cs.onSurfaceVariant),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: selected
                                  ? cs.onPrimaryContainer
                                  : cs.onSurface,
                              fontSize: 15.5,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                              fontFamily: monoTitle ? 'monospace' : null,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: TextStyle(
                                color: selected
                                    ? cs.onPrimaryContainer
                                        .withValues(alpha: 0.8)
                                    : cs.onSurfaceVariant,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ] else if (selected)
                      Icon(Symbols.check_circle_rounded,
                          fill: 1, color: cs.onPrimaryContainer),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── settings dialogs ─────────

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

// ───────── value setting tile ─────────

/// صف إعداد رقمي: يعرض العنوان والقيمة، وعند الضغط يفتح ورقة بمنزلق.
/// القيمة تُطبَّق مباشرة أثناء السحب، وتعود كما كانت إن لم يضغط "موافق".
class ValueSettingTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final double value;
  final double min;
  final double max;
  final double step;
  final double defaultValue;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  const ValueSettingTile({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.defaultValue,
    required this.format,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // Same look as the other settings rows (leading box and value pill).
    return ListTile(
      onTap: () => _open(context),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, size: 21, color: cs.onSurfaceVariant),
      ),
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: cs.secondaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              format(value),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: cs.onSecondaryContainer,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded,
              color: cs.onSurfaceVariant, size: 22),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final initial = value;
    final apply = onChanged;
    var current = value.clamp(min, max).toDouble();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      barrierColor: Colors.transparent,
      isScrollControlled: true,
      elevation: 8,
      builder: (sheetContext) => SafeArea(
        child: StatefulBuilder(
          builder: (context, setState) {
            final t = AppLocalizations.of(context)!;
            final cs = Theme.of(context).colorScheme;

            void set(double v) {
              final snapped = min + ((v - min) / step).round() * step;
              final next = snapped.clamp(min, max).toDouble();
              if (next == current) return;
              setState(() => current = next);
              apply(next);
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SheetHeader(title: title, icon: icon),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: current > min ? () => set(current - step) : null,
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Expanded(
                        child: Text(
                          format(current),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              color: cs.primary,
                              fontSize: 36,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: current < max ? () => set(current + step) : null,
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ExpressiveSlider(
                    value: current,
                    min: min,
                    max: max,
                    onChanged: set,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => set(defaultValue),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(format(defaultValue),
                      textDirection: TextDirection.ltr),
                ),
                SheetActions(
                  cancelLabel: t.cancel,
                  confirmLabel: t.okButton,
                  onCancel: () => Navigator.pop(sheetContext, false),
                  onConfirm: () => Navigator.pop(sheetContext, true),
                ),
              ],
            );
          },
        ),
      ),
    );

    if (confirmed != true && current != initial) apply(initial);
  }
}
