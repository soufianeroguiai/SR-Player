import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import 'video_thumbnail_loader.dart';
import 'playing_indicator.dart';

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
