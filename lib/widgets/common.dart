import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/stream_strings.dart';
import '../l10n/view_strings.dart';
import '../models/models.dart';
import '../providers/library_provider.dart';
import '../screens/clip_editor_screen.dart';
import '../screens/library_screens.dart';
import '../screens/rename_screens.dart';
import '../screens/settings/settings_widgets.dart';
import '../screens/subtitle_tools.dart';
import '../services/file_services.dart';
import '../services/media_services.dart';
export '../services/file_services.dart' show naturalCompare;

// ───────── alphabet scroll bar ─────────

/// غلاف قائمة بشريط تمرير عادي قابل للسحب للتمرير السريع فقط.
/// لا يعرض حروفاً ولا يتبع أي أبجدية؛ مجرد شريط تمرير بسيط.
class AlphabetIndexedScroll extends StatefulWidget {
  final List<String> titles;
  final bool enabled;
  final Widget Function(BuildContext context, ScrollController controller,
      Key? Function(int) keyFor) builder;
  final double topInset;
  final double bottomInset;

  const AlphabetIndexedScroll({
    super.key,
    this.titles = const [],
    this.enabled = true,
    required this.builder,
    this.topInset = 8,
    this.bottomInset = 100,
  });

  @override
  State<AlphabetIndexedScroll> createState() => _AlphabetIndexedScrollState();
}

class _AlphabetIndexedScrollState extends State<AlphabetIndexedScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    final list = widget.builder(context, _controller, (_) => null);

    if (!widget.enabled) return list;

    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(
          top: widget.topInset,
          bottom: widget.bottomInset,
        ),
      ),
      child: ScrollbarTheme(
        data: ScrollbarThemeData(
          thumbColor:
              WidgetStatePropertyAll(cs.primary.withValues(alpha: 0.75)),
          thickness: const WidgetStatePropertyAll(8),
          radius: const Radius.circular(8),
          minThumbLength: 56,
          crossAxisMargin: 2,
        ),
        child: Scrollbar(
          controller: _controller,
          interactive: true,
          child: MediaQuery(data: mq, child: list),
        ),
      ),
    );
  }
}

// ───────── expressive header ─────────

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

// ───────── expressive progress ─────────

/// شريط تقدّم للعرض فقط بنمط Material 3 Expressive: مسار سميك مدور
/// + مقبض كبسولة. يعكس اتجاهه تلقائياً في اللغات من اليمين لليسار.
class ExpressiveProgress extends StatelessWidget {
  final double progress;
  final Color color;
  final Color trackColor;
  final double height;

  const ExpressiveProgress({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    this.height = 16,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ExpressiveProgressPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          color: color,
          trackColor: trackColor,
          rtl: rtl,
        ),
      ),
    );
  }
}

class _ExpressiveProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool rtl;

  _ExpressiveProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.rtl,
  });

  static const double _gap = 4;
  static const double _thumbW = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final cy = size.height / 2;
    final trackH = size.height < 8 ? size.height : 8.0;
    final x = progress * size.width;
    final half = _thumbW / 2 + _gap;

    RRect pill(double l, double r) => RRect.fromLTRBR(l, cy - trackH / 2, r,
        cy + trackH / 2, Radius.circular(trackH / 2));

    if (x + half < size.width) {
      canvas.drawRRect(
          pill(x + half, size.width), Paint()..color = trackColor);
    }
    if (x - half > 0) {
      canvas.drawRRect(pill(0, x - half), Paint()..color = color);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(x, cy), width: _thumbW, height: size.height),
        const Radius.circular(_thumbW / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ExpressiveProgressPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.rtl != rtl;
}

// ───────── wavy progress ─────────

/// شريط تقدّم متموّج ثابت (Material 3 Expressive) للعرض فقط: الجزء المنجز
/// موجة، والباقي خط مستقيم. يعكس اتجاهه تلقائياً في اللغات من اليمين لليسار.
class WavyProgress extends StatelessWidget {
  final double progress;
  final Color color;
  final Color trackColor;
  final double height;

  const WavyProgress({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    this.height = 12,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WavyProgressPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          color: color,
          trackColor: trackColor,
          rtl: rtl,
        ),
      ),
    );
  }
}

class _WavyProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool rtl;

  _WavyProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.rtl,
  });

  static const double _stroke = 3.5;
  static const double _wavelength = 18;
  static const double _amplitude = 2.4;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final cy = size.height / 2;
    final x = progress * size.width;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    final active = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;

    final restStart = x + _gap;
    final restEnd = size.width - _stroke / 2;
    if (restStart < restEnd) {
      canvas.drawLine(Offset(restStart, cy), Offset(restEnd, cy), track);
    }

    final waveEnd = x - _gap;
    if (waveEnd > _stroke / 2) {
      final path = Path()..moveTo(_stroke / 2, cy);
      for (double px = _stroke / 2; px <= waveEnd; px += 2) {
        path.lineTo(
            px, cy + _amplitude * math.sin(2 * math.pi * px / _wavelength));
      }
      canvas.drawPath(path, active);
    }
  }

  @override
  bool shouldRepaint(covariant _WavyProgressPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.rtl != rtl;
}

// ───────── playing indicator ─────────

/// أيقونة "موجات الصوت" المتحركة (3 أعمدة) التي تظهر بجانب/فوق الفيديو
/// الذي يعمل حالياً - مستخدَمة فلوحة قائمة التشغيل داخل المشغّل، وأيضاً
/// فوق بطاقة الفيديو (VideoCard) فقوائم التطبيق المختلفة.
class PlayingIndicator extends StatefulWidget {
  final Color? color;
  const PlayingIndicator({super.key, this.color});

  @override
  State<PlayingIndicator> createState() => _PlayingIndicatorState();
}

class _PlayingIndicatorState extends State<PlayingIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(3, (index) {
        return AnimatedBuilder(
          animation: _ctrl,
          builder: (context, child) {
            final height = 6.0 + (index == 1 ? 10.0 * _ctrl.value : 8.0 * (1 - _ctrl.value));
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 3.0,
              height: height,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          },
        );
      }),
    );
  }
}

// ───────── video thumbnail loader ─────────

/// صورة مصغّرة لفيديو. تطلب الصورة عند الظهور وتُلغي الطلب إن خرجت من
/// الشاشة قبل أن يبدأ (فلا يُهدر العمل على ما مرّ عنه المستخدم بالتمرير).
/// عند الفشل لا تُعرض أي رسالة خطأ: أيقونة هادئة فقط، وتُعاد المحاولة تلقائياً
/// عند ظهور الصورة من جديد (حتى 3 محاولات).
class VideoThumbnailLoader extends StatefulWidget {
  final VideoItem video;
  final double width;
  final double height;

  const VideoThumbnailLoader({
    super.key,
    required this.video,
    this.width = 120,
    this.height = 80,
  });

  @override
  State<VideoThumbnailLoader> createState() => _VideoThumbnailLoaderState();
}

class _VideoThumbnailLoaderState extends State<VideoThumbnailLoader> {
  late ValueNotifier<Uint8List?> _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = ThumbnailService().request(widget.video);
  }

  @override
  void didUpdateWidget(covariant VideoThumbnailLoader old) {
    super.didUpdateWidget(old);
    if (old.video.path != widget.video.path) {
      ThumbnailService().cancel(old.video);
      _notifier = ThumbnailService().request(widget.video);
    }
  }

  @override
  void dispose() {
    ThumbnailService().cancel(widget.video);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    // فك الصورة بحجم العرض الفعلي فقط (أخف على الذاكرة والمعالج).
    final cacheWidth = widget.width.isFinite && widget.width > 0
        ? (widget.width * dpr).round()
        : null;

    final placeholder = Container(
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.movie_outlined,
        size: 30,
        color: cs.onSurfaceVariant.withValues(alpha: 0.45),
      ),
    );

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ValueListenableBuilder<Uint8List?>(
          valueListenable: _notifier,
          builder: (context, bytes, _) {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: bytes == null
                  ? SizedBox.expand(key: const ValueKey('ph'), child: placeholder)
                  : Image.memory(
                      bytes,
                      key: const ValueKey('img'),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      cacheWidth: cacheWidth,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.low,
                      errorBuilder: (_, __, ___) => placeholder,
                    ),
            );
          },
        ),
      ),
    );
  }
}

// ───────── video card ─────────

class VideoCard extends StatelessWidget {
  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool selectionMode;
  final bool isPlaying;

  const VideoCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onMoreTap,
    this.onLongPress,
    this.isSelected = false,
    this.selectionMode = false,
    this.isPlaying = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final showCheckCircle = isSelected || selectionMode;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: isSelected ? cs.primaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress ?? onMoreTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    width: 108,
                    height: 76,
                    child: Stack(fit: StackFit.expand, children: [
                      VideoThumbnailLoader(
                          video: video, width: 108, height: 76),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.72),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(video.formattedDuration,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: _ResumeProgressBar(video: video),
                      ),
                      if (isPlaying)
                        Positioned.fill(
                          child: Container(
                            color: Colors.black.withOpacity(0.45),
                            alignment: Alignment.center,
                            child:
                                const PlayingIndicator(color: Colors.white),
                          ),
                        ),
                      if (showCheckCircle)
                        Positioned(
                          top: 5,
                          right: 5,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? cs.primary
                                  : Colors.black.withOpacity(0.45),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? cs.onPrimary
                                    : Colors.white.withOpacity(0.85),
                                width: 1.8,
                              ),
                            ),
                            child: isSelected
                                ? Icon(Symbols.check_rounded,
                                    color: cs.onPrimary, size: 15, weight: 700)
                                : null,
                          ),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: _Info(video: video)),
                if (onMoreTap != null && !selectionMode)
                  IconButton(
                    icon: Icon(Symbols.more_vert_rounded,
                        color: cs.onSurfaceVariant, size: 22),
                    onPressed: onMoreTap,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VideoGridCard extends StatelessWidget {
  final VideoItem video;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool selectionMode;
  final bool isPlaying;
  /// نمط مضغوط لثلاثة أعمدة: خط أصغر وبلا زر ⋮ (الضغط المطول يفتح القائمة).
  final bool compact;

  const VideoGridCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onMoreTap,
    this.onLongPress,
    this.isSelected = false,
    this.selectionMode = false,
    this.isPlaying = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final showCheckCircle = isSelected || selectionMode;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: isSelected ? cs.primaryContainer.withOpacity(0.55) : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress ?? onMoreTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 5, 5, 4),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(fit: StackFit.expand, children: [
                    VideoThumbnailLoader(
                        video: video,
                        width: double.infinity,
                        height: double.infinity),
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(video.formattedDuration,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: _ResumeProgressBar(video: video),
                    ),
                    if (isPlaying)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withOpacity(0.45),
                          alignment: Alignment.center,
                          child:
                              const PlayingIndicator(color: Colors.white),
                        ),
                      ),
                    if (showCheckCircle)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? cs.primary
                                : Colors.black.withOpacity(0.45),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? cs.onPrimary
                                  : Colors.white.withOpacity(0.85),
                              width: 1.8,
                            ),
                          ),
                          child: isSelected
                              ? Icon(Symbols.check_rounded,
                                  color: cs.onPrimary, size: 16, weight: 700)
                              : null,
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(8, 2, 6, 6)
                  : const EdgeInsets.fromLTRB(10, 2, 4, 8),
              child: Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(video.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontSize: compact ? 11.5 : 12.5,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      Text(video.formattedSize,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 10.5)),
                    ])),
                if (onMoreTap != null && !selectionMode && !compact)
                  IconButton(
                    icon: Icon(Symbols.more_vert_rounded,
                        color: cs.onSurfaceVariant, size: 18),
                    onPressed: onMoreTap,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResumeProgressBar extends StatelessWidget {
  final VideoItem video;
  const _ResumeProgressBar({required this.video});

  @override
  Widget build(BuildContext context) {
    return Consumer<LibraryProvider>(
      builder: (context, lib, _) {
        final position = lib.getCachedPosition(video.path);
        if (position == null || position.inMilliseconds <= 0) {
          return const SizedBox.shrink();
        }

        final totalDuration = video.duration;
        if (totalDuration.inMilliseconds <= 0) return const SizedBox.shrink();

        final progress =
            (position.inMilliseconds / totalDuration.inMilliseconds)
                .clamp(0.0, 1.0);
        final cs = Theme.of(context).colorScheme;

        return Container(
          height: 4,
          color: cs.surfaceContainerHighest.withOpacity(0.3),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.transparent,
            valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
            minHeight: 4,
          ),
        );
      },
    );
  }
}

class _Info extends StatelessWidget {
  final VideoItem video;
  const _Info({required this.video});

  String get displayName {
    final name = video.name;
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < name.length - 1) {
      return name.substring(0, dotIndex);
    }
    return name;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: cs.onSurface,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              height: 1.3)),
      const SizedBox(height: 6),
      Row(children: [
        _Tag(video.formattedSize, cs),
        const SizedBox(width: 6),
        _Tag(video.extension.toUpperCase(), cs, primary: true),
        ValueListenableBuilder<List<String>>(
          valueListenable: video.subtitlesNotifier,
          builder: (context, subtitles, _) {
            if (subtitles.isEmpty) return const SizedBox.shrink();
            return Row(
              children: subtitles
                  .map((sub) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                                color: Colors.green.withOpacity(0.35)),
                          ),
                          child: Text(sub,
                              style: const TextStyle(
                                  color: Colors.green,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ))
                  .toList(),
            );
          },
        ),
      ]),
      const SizedBox(height: 4),
      Row(children: [
        Icon(Symbols.folder_rounded,
            size: 12, color: cs.onSurfaceVariant.withOpacity(0.6)),
        const SizedBox(width: 4),
        Expanded(
            child: Text(video.folder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: cs.onSurfaceVariant.withOpacity(0.6),
                    fontSize: 11))),
      ]),
    ]);
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final ColorScheme cs;
  final bool primary;
  const _Tag(this.label, this.cs, {this.primary = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: primary
            ? cs.primaryContainer.withOpacity(0.4)
            : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(
            color: primary ? cs.primary : cs.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          )),
    );
  }
}

// ───────── video collection view ─────────

/// ترتيب قائمة فيديوهات. 'default' يُبقي الترتيب كما هو (مع إمكانية عكسه).
List<VideoItem> sortVideos(List<VideoItem> list, String by, bool desc) {
  final l = List<VideoItem>.from(list);
  switch (by) {
    case 'name':
      l.sort((a, b) => naturalCompare(a.name, b.name));
    case 'date':
      l.sort((a, b) => a.modified.compareTo(b.modified));
    case 'duration':
      l.sort((a, b) => a.duration.compareTo(b.duration));
    case 'size':
      l.sort((a, b) => a.size.compareTo(b.size));
    case 'type':
      l.sort((a, b) {
        final r = a.extension.compareTo(b.extension);
        return r != 0 ? r : naturalCompare(a.name, b.name);
      });
  }
  return desc ? l.reversed.toList() : l;
}

/// قائمة أو شبكة فيديوهات (للمفضلة والأخيرة).
class VideoCollectionView extends StatelessWidget {
  final List<VideoItem> videos;
  final String? currentPath;
  final bool grid;
  final int columns;
  final void Function(VideoItem) onOpen;
  final void Function(VideoItem) onMore;

  const VideoCollectionView({
    super.key,
    required this.videos,
    required this.currentPath,
    required this.grid,
    required this.columns,
    required this.onOpen,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    if (grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          childAspectRatio: gridAspect(columns),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: videos.length,
        itemBuilder: (_, i) => VideoGridCard(
          video: videos[i],
          compact: columns > 2,
          isPlaying: videos[i].path == currentPath,
          onTap: () => onOpen(videos[i]),
          onMoreTap: () => onMore(videos[i]),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 90),
      itemCount: videos.length,
      itemBuilder: (_, i) => VideoCard(
        video: videos[i],
        isPlaying: videos[i].path == currentPath,
        onTap: () => onOpen(videos[i]),
        onMoreTap: () => onMore(videos[i]),
      ),
    );
  }
}

// ───────── video actions ─────────

/// إجراءات الفيديو المشتركة (قائمة ⋮ الكاملة + إجراءات جماعية للتحديد).
class VideoActions {
  // ───────────────────────── القائمة الكاملة لفيديو واحد ─────────────────────────

  static Future<void> showOptions(
    BuildContext context,
    VideoItem video, {
    required Future<void> Function() onPlay,
    VoidCallback? onChanged,
  }) {
    final cs = Theme.of(context).colorScheme;
    final s = StreamStrings.of(context);
    final lib = context.read<LibraryProvider>();
    final isFav = lib.isFavorite(video.path);
    final isHidden = lib.hiddenPaths.contains(video.path);

    Widget tile(BuildContext ctx, IconData icon, String title, VoidCallback onTap,
        {bool danger = false}) {
      final bg = danger ? cs.errorContainer : cs.secondaryContainer;
      final fg = danger ? cs.onErrorContainer : cs.onSecondaryContainer;
      return ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
        leading: Container(
          width: 44,
          height: 44,
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: fg),
        ),
        title: Text(title,
            style: TextStyle(color: danger ? cs.error : cs.onSurface)),
        onTap: () {
          Navigator.pop(ctx);
          onTap();
        },
      );
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(video.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w500,
                        fontSize: 14)),
              ),
              tile(ctx, Icons.play_arrow_rounded, s.actPlay, () => onPlay()),
              tile(ctx, Icons.info_outline_rounded, s.actInfo, () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => InfoScreen(video: video)));
              }),
              const Divider(height: 16, indent: 24, endIndent: 24),
              tile(
                  ctx,
                  isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  isFav ? s.actUnfavorite : s.actFavorite, () async {
                await lib.toggleFavorite(video.path);
                onChanged?.call();
              }),
              tile(ctx, Icons.playlist_add_rounded, s.actAddToPlaylist,
                  () => showAddToPlaylist(context, [video])),
              tile(ctx, Icons.drive_file_rename_outline_rounded, s.actRename,
                  () async {
                final res = await Navigator.push<List<VideoItem>>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => BatchRenameScreen(videos: [video])),
                );
                if (res != null && res.isNotEmpty) onChanged?.call();
              }),
              const Divider(height: 16, indent: 24, endIndent: 24),
              ...clipSheetTiles(context, ctx, video),
              const Divider(height: 16, indent: 24, endIndent: 24),
              tile(ctx, Icons.share_rounded, s.actShare,
                  () => shareVideos([video])),
              tile(ctx, Icons.copy_rounded, s.actCopyPath, () async {
                await Clipboard.setData(ClipboardData(text: video.path));
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(s.actCopiedPath)));
                }
              }),
              tile(ctx, Icons.folder_open_rounded, s.actOpenFolder,
                  () => openInFileManager(context, video)),
              tile(
                  ctx,
                  isHidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  isHidden ? s.actUnhide : s.actHide, () async {
                if (isHidden) {
                  await lib.unhideVideo(video.path);
                } else {
                  await lib.hideVideo(video.path);
                }
                onChanged?.call();
              }),
              tile(ctx, Icons.delete_outline_rounded, s.actDelete,
                  () => confirmDelete(context, [video], onDone: onChanged),
                  danger: true),
            ]),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── إجراءات مشتركة (فردية وجماعية) ─────────────────────────

  static Future<void> shareVideos(List<VideoItem> videos) async {
    if (videos.isEmpty) return;
    await Share.shareXFiles([for (final v in videos) XFile(v.path)]);
  }

  static Future<void> openInFileManager(
      BuildContext context, VideoItem video) async {
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await launchUrl(Uri.parse('file://${File(video.path).parent.path}'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.actFolderOpenFailed)));
    }
  }

  /// إن كانت كلها مفضلة تُزال، وإلا تُضاف الناقصة.
  static Future<void> toggleFavorites(
      BuildContext context, List<VideoItem> videos) async {
    final lib = context.read<LibraryProvider>();
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final allFav = videos.every((v) => lib.isFavorite(v.path));
    for (final v in videos) {
      if (allFav == lib.isFavorite(v.path)) await lib.toggleFavorite(v.path);
    }
    messenger.showSnackBar(
        SnackBar(content: Text(s.actFavDone(videos.length, !allFav))));
  }

  static Future<void> hideMany(
      BuildContext context, List<VideoItem> videos) async {
    final lib = context.read<LibraryProvider>();
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    for (final v in videos) {
      await lib.hideVideo(v.path);
    }
    messenger.showSnackBar(
        SnackBar(content: Text(s.actHiddenDone(videos.length))));
  }

  static Future<void> confirmDelete(
      BuildContext context, List<VideoItem> videos,
      {VoidCallback? onDone}) async {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final lib = context.read<LibraryProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: cs.error),
        title: Text(s.actDeleteConfirmTitle),
        content: Text(
            videos.length == 1 ? videos.first.name : s.actDeleteConfirmBody(videos.length),
            maxLines: 5,
            overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.actDelete)),
        ],
      ),
    );
    if (ok != true) return;

    final moved = await TrashService.instance.moveManyToTrash(videos);
    await lib.scan();
    onDone?.call();
    messenger.showSnackBar(SnackBar(
      content: Text(s.actMovedToTrash(moved.length)),
      action: moved.isEmpty
          ? null
          : SnackBarAction(
              label: s.actUndo,
              onPressed: () async {
                for (final item in moved) {
                  await TrashService.instance.restoreItem(item);
                }
                await lib.scan();
                onDone?.call();
              }),
    ));
  }

  // ───────────────────────── إضافة إلى قائمة تشغيل ─────────────────────────

  static Future<void> showAddToPlaylist(
      BuildContext context, List<VideoItem> videos) async {
    final cs = Theme.of(context).colorScheme;
    final s = StreamStrings.of(context);
    final lib = context.read<LibraryProvider>();
    final messenger = ScaffoldMessenger.of(context);

    Future<void> addTo(String id, String name) async {
      var added = 0;
      for (final v in videos) {
        if (await lib.addToPlaylist(id, v.path)) added++;
      }
      messenger.showSnackBar(
          SnackBar(content: Text(s.actAddedToPlaylist(added, name))));
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) {
        final playlists = lib.playlists;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                ListTile(
                  leading: CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      child: Icon(Icons.add_rounded,
                          color: cs.onPrimaryContainer)),
                  title: Text(s.actNewPlaylist),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ctrl = TextEditingController();
                    final name = await showDialog<String>(
                      context: context,
                      builder: (dctx) => AlertDialog(
                        title: Text(s.actNewPlaylist),
                        content: TextField(
                            controller: ctrl,
                            autofocus: true,
                            decoration:
                                InputDecoration(hintText: s.actPlaylistNameHint)),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dctx),
                              child: Text(s.cancel)),
                          FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dctx, ctrl.text.trim()),
                              child: Text(s.actCreate)),
                        ],
                      ),
                    );
                    if (name == null || name.isEmpty) return;
                    final pl = await lib.createPlaylist(name);
                    await addTo(pl.id, pl.name);
                  },
                ),
                if (playlists.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                        child: Text(s.actNoPlaylists,
                            style: TextStyle(color: cs.onSurfaceVariant))),
                  ),
                for (final pl in playlists)
                  ListTile(
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(pl.name),
                    subtitle: Text('${pl.videoPaths.length}'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await addTo(pl.id, pl.name);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ───────── view options sheet ─────────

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

// ───────── clip menu ─────────

/// خيارات "قص الفيديو" و"استخراج GIF" و"تحويل إلى موسيقى" لإدراجهما داخل أي قائمة منبثقة.
/// [screenContext] لفتح الشاشة، و[sheetContext] لإغلاق النافذة المنبثقة.
List<Widget> clipSheetTiles(
    BuildContext screenContext, BuildContext sheetContext, VideoItem video) {
  final cs = Theme.of(sheetContext).colorScheme;
  final s = StreamStrings.of(sheetContext);

  Widget tile(IconData icon, String title, ClipMode mode) => ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: cs.secondaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: cs.onSecondaryContainer),
        ),
        title: Text(title),
        onTap: () {
          Navigator.pop(sheetContext);
          Navigator.push(
            screenContext,
            MaterialPageRoute(
                builder: (_) => ClipEditorScreen(
                    path: video.path, name: video.name, mode: mode)),
          );
        },
      );

  return [
    tile(Icons.content_cut_rounded, s.menuCut, ClipMode.video),
    tile(Icons.gif_box_rounded, s.menuGif, ClipMode.gif),
    tile(Icons.library_music_rounded, s.menuToMusic, ClipMode.audio),
    ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(Icons.subtitles_rounded, color: cs.onSecondaryContainer),
      ),
      title: Text(s.menuMergeSubs),
      onTap: () {
        Navigator.pop(sheetContext);
        Navigator.push(
          screenContext,
          MaterialPageRoute(
              builder: (_) =>
                  SubtitleStudioScreen(videos: [video])),
        );
      },
    ),
  ];
}

/// نافذة منبثقة بسيطة تحتوي الخيارين (للشاشات التي ليس لها قائمة خاصة).
void showClipOptionsSheet(BuildContext context, VideoItem video) {
  final cs = Theme.of(context).colorScheme;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: cs.surfaceContainer,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(video.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w500,
                      fontSize: 14)),
            ),
            ...clipSheetTiles(context, ctx, video),
          ],
        ),
      ),
    ),
  );
}

// ───────── stream url dialog ─────────

const String _kHistoryKey = 'stream_url_history';

/// يقبل http/https/rtsp/rtmp وما شابه، ويرجع null لأي نص آخر.
Uri? parseStreamUrl(String raw) {
  final u = Uri.tryParse(raw.trim());
  if (u == null || !u.hasScheme || u.host.isEmpty) return null;
  const ok = {'http', 'https', 'rtsp', 'rtmp', 'rtmps', 'rtp', 'udp', 'mms', 'mmsh'};
  return ok.contains(u.scheme.toLowerCase()) ? u : null;
}

/// اسم العرض: آخر جزء من المسار (بدون ترميز)، وإلا اسم المضيف.
String streamDisplayName(Uri uri) {
  var name = '';
  if (uri.pathSegments.isNotEmpty) {
    name = uri.pathSegments.last;
    try {
      name = Uri.decodeComponent(name);
    } catch (_) {}
  }
  return name.isEmpty ? uri.host : name;
}

/// ورقة إدخال رابط بنمط Material 3 Expressive.
/// ترجع الرابط الصالح أو null عند الإلغاء، وتحفظ آخر 8 روابط.
Future<String?> showStreamUrlDialog(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final history = prefs.getStringList(_kHistoryKey) ?? <String>[];
  if (!context.mounted) return null;
  final s = StreamStrings.of(context);
  final ctrl = TextEditingController();
  String? error;

  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      final cs = Theme.of(ctx).colorScheme;

      void fill(String text) {
        ctrl.text = text;
        ctrl.selection = TextSelection.collapsed(offset: text.length);
        setS(() => error = null);
      }

      void submit() {
        final u = parseStreamUrl(ctrl.text);
        if (u == null) {
          setS(() => error = s.invalidUrl);
          return;
        }
        Navigator.pop(ctx, u.toString());
      }

      final recent = history.take(5).toList();

      return SafeArea(
        child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(title: s.title, icon: Symbols.link_rounded),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => submit(),
                    onChanged: (_) {
                      if (error != null) setS(() => error = null);
                    },
                    decoration: InputDecoration(
                      hintText: s.hint,
                      errorText: error,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                          22, 18, 8, 18),
                      suffixIcon: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: IconButton.filledTonal(
                          icon: const Icon(Symbols.content_paste_rounded,
                              size: 20),
                          tooltip: s.paste,
                          onPressed: () async {
                            final d =
                                await Clipboard.getData(Clipboard.kTextPlain);
                            final t = d?.text?.trim();
                            if (t != null && t.isNotEmpty) fill(t);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                if (recent.isNotEmpty) ...[
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(28, 20, 24, 8),
                    child: Text(
                      s.recent,
                      style: TextStyle(
                        color: cs.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < recent.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                                bottom: i == recent.length - 1 ? 0 : 3),
                            child: Material(
                              color: cs.surfaceContainerHigh,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(i == 0 ? 24 : 8),
                                bottom: Radius.circular(
                                    i == recent.length - 1 ? 24 : 8),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => fill(recent[i]),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 56),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: cs.surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                          child: Icon(Symbols.history_rounded,
                                              size: 19,
                                              color: cs.onSurfaceVariant),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            recent[i],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textDirection: TextDirection.ltr,
                                            style: TextStyle(
                                                color: cs.onSurface,
                                                fontSize: 14),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SheetActions(
                  cancelLabel: s.cancel,
                  confirmLabel: s.play,
                  onCancel: () => Navigator.pop(ctx),
                  onConfirm: submit,
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );

  if (result != null) {
    final list = [result, ...history.where((h) => h != result)].take(8).toList();
    await prefs.setStringList(_kHistoryKey, list);
  }
  return result;
}
