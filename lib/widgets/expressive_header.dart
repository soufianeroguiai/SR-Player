import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

/// زر دائري tonal بحجم لمس 48 (يُستخدم في رؤوس الشاشات).
class ExpressiveRoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? background;
  final Color? foreground;

  const ExpressiveRoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: background ?? cs.secondaryContainer,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon,
                size: 22, color: foreground ?? cs.onSecondaryContainer),
          ),
        ),
      ),
    );
  }
}

/// رأس شاشة بنمط Material 3 Expressive: زر رجوع دائري + عنوان كبير + إجراءات.
class ExpressiveHeader extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final bool showBack;

  const ExpressiveHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            if (showBack) ...[
              ExpressiveRoundButton(
                icon: Symbols.arrow_back_rounded,
                onTap: () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: cs.onSurface,
                  fontSize: 30,
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}

/// حالة فارغة بنمط Expressive: أيقونة في مربع tonal كبير + رسالة.
class ExpressiveEmpty extends StatelessWidget {
  final IconData icon;
  final String message;
  const ExpressiveEmpty({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(icon, size: 44, color: cs.onSecondaryContainer),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
