import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../providers/library_provider.dart';
import '../../models/video_item.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/expressive_header.dart';

class HiddenFilesScreen extends StatelessWidget {
  const HiddenFilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final lib = context.watch<LibraryProvider>();
    final hiddenPaths = lib.hiddenPaths;
    final hiddenVideos = lib.allVideos
        .where((v) => hiddenPaths.contains(v.path))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(
            title: t.hiddenFilesTitle,
            actions: [
              if (hiddenVideos.isNotEmpty)
                ExpressiveRoundButton(
                  icon: Symbols.visibility_rounded,
                  tooltip: t.showAll,
                  onTap: () => _confirmUnhideAll(context, lib, t),
                ),
            ],
          ),
          Expanded(
            child: hiddenVideos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.visibility_off_rounded,
                    message: t.noHiddenFiles,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    itemCount: hiddenVideos.length,
                    itemBuilder: (context, index) => _HiddenTile(
                      video: hiddenVideos[index],
                      first: index == 0,
                      last: index == hiddenVideos.length - 1,
                      onShow: () => lib.unhideVideo(hiddenVideos[index].path),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _confirmUnhideAll(
      BuildContext context, LibraryProvider lib, AppLocalizations t) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Symbols.visibility_rounded),
        title: Text(t.unhideAllConfirmTitle),
        content: Text(t.unhideAllConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          FilledButton(
            onPressed: () {
              lib.clearHidden();
              Navigator.pop(ctx);
            },
            child: Text(t.showAll),
          ),
        ],
      ),
    );
  }
}

class _HiddenTile extends StatelessWidget {
  final VideoItem video;
  final bool first;
  final bool last;
  final VoidCallback onShow;

  const _HiddenTile({
    required this.video,
    required this.first,
    required this.last,
    required this.onShow,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 3),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(first ? 28 : 8),
          bottom: Radius.circular(last ? 28 : 8),
        ),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: cs.tertiaryContainer,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(Symbols.video_file_rounded,
                      color: cs.onTertiaryContainer, size: 23),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(video.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(video.folder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 12.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: onShow,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  child: Text(t.show),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
