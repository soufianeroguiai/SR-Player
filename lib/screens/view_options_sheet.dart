import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../l10n/view_strings.dart';
import '../screens/settings/settings_widgets.dart';
import '../services/natural_sort.dart';

export '../services/natural_sort.dart' show naturalCompare;

/// حقل ترتيب واحد في ورقة الترتيب.
class SortField {
  final String id;
  final String label;
  final IconData icon;
  const SortField(this.id, this.label, this.icon);
}

/// نسبة عرض/ارتفاع بطاقة الشبكة حسب عدد الأعمدة.
double gridAspect(int columns) => columns >= 3 ? 0.8 : 0.72;

/// ورقة الترتيب: اتجاه (تصاعدي/تنازلي) + حقول الترتيب.
/// الاتجاه يُطبَّق فوراً وتبقى الورقة مفتوحة؛ اختيار الحقل يطبّقه ويغلق الورقة.
Future<void> showSortSheet(
  BuildContext context, {
  required String title,
  required List<SortField> fields,
  required String current,
  required bool desc,
  required void Function(String by, bool desc) onChanged,
}) {
  final v = ViewStrings.of(context);
  var by = current;
  var d = desc;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetCtx) => SafeArea(
      child: StatefulBuilder(
        builder: (ctx, setState) {
          final cs = Theme.of(ctx).colorScheme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(title: title, icon: Symbols.sort_rounded),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Symbols.arrow_upward_rounded),
                        label: Text(v.ascending),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(Symbols.arrow_downward_rounded),
                        label: Text(v.descending),
                      ),
                    ],
                    selected: {d},
                    onSelectionChanged: (x) {
                      setState(() => d = x.first);
                      onChanged(by, d);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    for (var i = 0; i < fields.length; i++)
                      ExpressiveOptionTile(
                        icon: fields[i].icon,
                        title: fields[i].label,
                        selected: by == fields[i].id,
                        first: i == 0,
                        last: i == fields.length - 1,
                        trailing: by == fields[i].id
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    d
                                        ? Symbols.arrow_downward_rounded
                                        : Symbols.arrow_upward_rounded,
                                    size: 20,
                                    color: cs.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Symbols.check_circle_rounded,
                                      fill: 1, color: cs.onPrimaryContainer),
                                ],
                              )
                            : null,
                        onTap: () {
                          setState(() => by = fields[i].id);
                          onChanged(by, d);
                          Navigator.pop(sheetCtx);
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// ورقة العرض: قائمة / شبكة، وعدد الأعمدة عند الشبكة (2 أو 3 مضغوط).
/// كل تغيير يُطبَّق فوراً.
Future<void> showViewSheet(
  BuildContext context, {
  required String title,
  required bool grid,
  required int columns,
  required bool showColumns,
  required void Function(bool grid, int columns) onChanged,
}) {
  final v = ViewStrings.of(context);
  var g = grid;
  var c = columns.clamp(2, 3).toInt();
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheetCtx) => SafeArea(
      child: StatefulBuilder(
        builder: (ctx, setState) {
          final cs = Theme.of(ctx).colorScheme;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(title: title, icon: Symbols.grid_view_rounded),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Symbols.view_list_rounded),
                        label: Text(v.list),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(Symbols.grid_view_rounded),
                        label: Text(v.grid),
                      ),
                    ],
                    selected: {g},
                    onSelectionChanged: (x) {
                      setState(() => g = x.first);
                      onChanged(g, c);
                    },
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: (g && showColumns)
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                  start: 4, bottom: 8),
                              child: Text(
                                v.columns,
                                style: TextStyle(
                                  color: cs.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: double.infinity,
                              child: SegmentedButton<int>(
                                showSelectedIcon: false,
                                segments: [
                                  ButtonSegment(
                                      value: 2, label: Text(v.columns2)),
                                  ButtonSegment(
                                      value: 3, label: Text(v.columns3)),
                                ],
                                selected: {c},
                                onSelectionChanged: (x) {
                                  setState(() => c = x.first);
                                  onChanged(g, c);
                                },
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity, height: 0),
              ),
              const SizedBox(height: 28),
            ],
          );
        },
      ),
    ),
  );
}
