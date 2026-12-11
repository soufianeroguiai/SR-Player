import 'package:flutter/material.dart';
import '../l10n/stream_strings.dart';
import '../models/video_item.dart';
import '../screens/clip_editor_screen.dart';
import '../screens/subtitle_merge_screen.dart';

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
                  SubtitleMergeScreen(path: video.path, name: video.name)),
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
