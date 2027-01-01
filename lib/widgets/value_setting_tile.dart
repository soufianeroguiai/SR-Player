import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../screens/settings/settings_widgets.dart';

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
