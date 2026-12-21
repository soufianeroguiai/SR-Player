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
  final String? subtitle;
  final Widget? titleWidget;
  final Color? titleColor;
  final List<Widget> actions;
  final bool showBack;
  final Widget? leading;
  final VoidCallback? onBack;

  const ExpressiveHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.titleWidget,
    this.titleColor,
    this.actions = const [],
    this.showBack = true,
    this.leading,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = titleColor ?? cs.onSurface;
    final hasSub = subtitle != null && subtitle!.isNotEmpty;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ] else if (showBack) ...[
              ExpressiveRoundButton(
                icon: Symbols.arrow_back_rounded,
                onTap: onBack ?? () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: titleWidget ??
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: hasSub ? 22 : 30,
                          fontWeight: FontWeight.w500,
                          height: 1.1,
                        ),
                      ),
                      if (hasSub)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color.withValues(alpha: 0.7),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
            ),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}

/// نسخة من [ExpressiveHeader] تصلح لخانة `Scaffold.appBar`.
/// الارتفاع 64 + حافة الشريط العلوي (يضيفها Scaffold، ويستهلكها SafeArea).
class ExpressiveAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final Widget? titleWidget;
  final Color? titleColor;
  final List<Widget> actions;
  final bool showBack;
  final Widget? leading;
  final VoidCallback? onBack;

  const ExpressiveAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.titleWidget,
    this.titleColor,
    this.actions = const [],
    this.showBack = true,
    this.leading,
    this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => ExpressiveHeader(
        title: title,
        subtitle: subtitle,
        titleWidget: titleWidget,
        titleColor: titleColor,
        actions: actions,
        showBack: showBack,
        leading: leading,
        onBack: onBack,
      );
}

/// أيقونة دائرية للزينة فقط (تُستعمل كـ child داخل PopupMenuButton).
class ExpressiveRoundIcon extends StatelessWidget {
  final IconData icon;
  const ExpressiveRoundIcon(this.icon, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 48,
      height: 48,
      decoration:
          BoxDecoration(color: cs.secondaryContainer, shape: BoxShape.circle),
      child: Icon(icon, size: 22, color: cs.onSecondaryContainer),
    );
  }
}

/// كبسولة أيقونات الرأس (نفس شكل كبسولة المكتبة والموسيقى).
class ActionCapsuleItem {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap; // null = معطّل
  final Color? color;
  const ActionCapsuleItem(this.icon, this.tooltip, this.onTap, {this.color});
}

class ActionCapsule extends StatelessWidget {
  final List<ActionCapsuleItem> items;
  const ActionCapsule({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final it in items)
            Tooltip(
              message: it.tooltip,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: it.onTap,
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: Icon(
                      it.icon,
                      size: 20,
                      color: it.onTap == null
                          ? cs.onSurfaceVariant.withValues(alpha: 0.38)
                          : (it.color ?? cs.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
        ],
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
