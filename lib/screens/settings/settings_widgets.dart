import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../l10n/app_localizations.dart';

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
  final IconData? icon;

  const SheetHeader({super.key, required this.title, this.subtitle, this.icon});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 4, 24, 16),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 24, color: cs.onPrimaryContainer),
            ),
            const SizedBox(width: 14),
          ],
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
