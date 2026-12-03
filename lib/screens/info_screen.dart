import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../models/video_item.dart';
import '../l10n/app_localizations.dart';
import '../widgets/expressive_header.dart';
import '../widgets/video_thumbnail_loader.dart';

class InfoScreen extends StatelessWidget {
  final VideoItem video;
  const InfoScreen({super.key, required this.video});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(title: t.videoInfo),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _hero(cs),
                const SizedBox(height: 20),
                _label(cs, t.fileInfo),
                _group(cs, [
                  _row(cs, Symbols.storage_rounded, t.sizeLabel,
                      video.formattedSize, cs.primaryContainer, cs.onPrimaryContainer),
                  _row(cs, Symbols.folder_rounded, t.folderLabel, video.folder,
                      cs.secondaryContainer, cs.onSecondaryContainer),
                  _row(cs, Symbols.calendar_today_rounded, t.dateLabel,
                      video.formattedDate, cs.tertiaryContainer, cs.onTertiaryContainer),
                  _row(cs, Symbols.label_rounded, t.extensionLabel,
                      video.extension.toUpperCase(), cs.primaryContainer,
                      cs.onPrimaryContainer),
                ]),
                const SizedBox(height: 20),
                _label(cs, t.videoInfoLabel),
                _group(cs, [
                  _row(cs, Symbols.timer_rounded, t.durationLabel,
                      video.formattedDuration, cs.secondaryContainer,
                      cs.onSecondaryContainer),
                ]),
                const SizedBox(height: 20),
                _label(cs, t.pathLabel),
                _group(cs, [_pathRow(context, cs, t)]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// بطاقة علوية: صورة مصغّرة + اسم الملف + رقائق (الحجم، الامتداد، المدة).
  Widget _hero(ColorScheme cs) {
    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: cs.tertiary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(text,
              style: TextStyle(
                  color: cs.onTertiaryContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              width: 112,
              height: 92,
              child: VideoThumbnailLoader(video: video, width: 112, height: 92),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onTertiaryContainer,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  pill(video.formattedSize),
                  pill(video.extension.toUpperCase()),
                  pill(video.formattedDuration),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(ColorScheme cs, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
        child: Text(title,
            style: TextStyle(
                color: cs.primary, fontWeight: FontWeight.w600, fontSize: 13.5)),
      );

  /// صفوف مقسّمة: كل صف حاوية مستقلة بفاصل 2px، الأول والأخير بحواف كبيرة.
  Widget _group(ColorScheme cs, List<Widget> rows) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 2),
            child: Material(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? 24 : 6),
                bottom: Radius.circular(i == rows.length - 1 ? 24 : 6),
              ),
              clipBehavior: Clip.antiAlias,
              child: rows[i],
            ),
          ),
      ],
    );
  }

  Widget _icon(IconData icon, Color bg, Color fg) => Container(
        width: 40,
        height: 40,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: fg, size: 21),
      );

  Widget _row(ColorScheme cs, IconData icon, String label, String value,
      Color bg, Color fg) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        _icon(icon, bg, fg),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: cs.onSurface, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }

  Widget _pathRow(BuildContext context, ColorScheme cs, AppLocalizations t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _icon(Symbols.folder_open_rounded, cs.surfaceContainerHighest,
              cs.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SelectableText(
                video.path,
                style: TextStyle(
                    color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.5),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Symbols.content_copy_rounded,
                color: cs.onSurfaceVariant, size: 20),
            tooltip: t.copyPath,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: video.path));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(t.pathCopiedToast)));
            },
          ),
        ],
      ),
    );
  }
}
