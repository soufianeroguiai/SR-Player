import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/video_item.dart';
import '../services/thumbnail_service.dart';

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
