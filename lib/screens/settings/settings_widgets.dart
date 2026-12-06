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

void showBottomPicker<T>(
  BuildContext ctx, {
  required String title,
  required List<(T, String, IconData)> items,
  required T currentValue,
  required void Function(T) onSelected,
}) {
  final cs = Theme.of(ctx).colorScheme;
  showModalBottomSheet(
    context: ctx,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 10),
              child: Text(title,
                  style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w600,
                      fontSize: 19)),
            ),
            ...items.map((item) {
              final selected = currentValue == item.$1;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(selected ? 28 : 18)),
                  tileColor: selected ? cs.primaryContainer : null,
                  leading: Icon(item.$3,
                      color: selected
                          ? cs.onPrimaryContainer
                          : cs.onSurfaceVariant),
                  title: Text(
                    item.$2,
                    style: TextStyle(
                      color: selected ? cs.onPrimaryContainer : cs.onSurface,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  trailing: selected
                      ? Icon(Symbols.check_rounded, color: cs.onPrimaryContainer)
                      : null,
                  onTap: () {
                    onSelected(item.$1);
                    Navigator.pop(ctx);
                  },
                ),
              );
            }),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );
}
