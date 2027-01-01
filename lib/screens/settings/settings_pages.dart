import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../providers/library_provider.dart';
import '../../services/file_services.dart';
import '../../widgets/common.dart';

// ───────── hidden files screen ─────────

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

// ───────── trash screen ─────────

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await TrashService.instance.ensureLoaded();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _restore(TrashItem item) async {
    final t = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await TrashService.instance.restoreItem(item);
    if (!mounted) return;
    setState(() {});
    messenger.showSnackBar(SnackBar(
      content: Text(ok
          ? t.trashRestored(item.name)
          : t.trashRestoreFailed('')),
    ));
  }

  Future<void> _deleteForever(TrashItem item) async {
    final t = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Symbols.delete_forever_rounded),
        title: Text(t.trashDeleteForever),
        content: Text(t.trashDeleteForeverConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError),
              child: Text(t.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await TrashService.instance.permanentlyDelete(item);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _emptyTrash() async {
    final t = AppLocalizations.of(context)!;
    final count = TrashService.instance.count;
    if (count == 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Symbols.delete_sweep_rounded),
        title: Text(t.trashEmptyTrash),
        content: Text(t.trashEmptyTrashConfirm(count)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError),
              child: Text(t.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await TrashService.instance.emptyTrash();
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final items = TrashService.instance.items;
    final totalSize = TrashService.instance.totalSize;
    final sizeStr = totalSize < 1024 * 1024 * 1024
        ? '${(totalSize / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(totalSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(
            title: t.trashTitle,
            actions: [
              if (items.isNotEmpty)
                ExpressiveRoundButton(
                  icon: Symbols.delete_sweep_rounded,
                  tooltip: t.trashEmptyTrash,
                  background: cs.errorContainer,
                  foreground: cs.onErrorContainer,
                  onTap: _emptyTrash,
                ),
            ],
          ),
          if (_loading)
            const Expanded(
                child: Center(child: CircularProgressIndicator()))
          else if (items.isEmpty)
            const Expanded(child: _EmptyTrashView())
          else
            Expanded(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 12),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Symbols.delete_rounded,
                                size: 18, color: cs.onSecondaryContainer),
                            const SizedBox(width: 8),
                            Text(
                              t.trashItemCount(items.length, sizeStr),
                              style: TextStyle(
                                  color: cs.onSecondaryContainer,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                      itemCount: items.length,
                      itemBuilder: (_, i) => _TrashTile(
                        item: items[i],
                        first: i == 0,
                        last: i == items.length - 1,
                        onRestore: () => _restore(items[i]),
                        onDeleteForever: () => _deleteForever(items[i]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyTrashView extends StatelessWidget {
  const _EmptyTrashView();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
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
              child: Icon(Symbols.delete_rounded,
                  size: 46, color: cs.onSecondaryContainer),
            ),
            const SizedBox(height: 20),
            Text(
              t.trashEmptyTitle,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.trashEmptyDesc,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurfaceVariant, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrashTile extends StatelessWidget {
  final TrashItem item;
  final bool first;
  final bool last;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  const _TrashTile({
    required this.item,
    required this.first,
    required this.last,
    required this.onRestore,
    required this.onDeleteForever,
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
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 10, 10),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: cs.errorContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(Symbols.video_file_rounded,
                      color: cs.onErrorContainer, size: 23),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.formattedSize}  •  ${item.formattedDate}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: cs.onSurfaceVariant, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  tooltip: t.trashRestore,
                  onPressed: onRestore,
                  icon: const Icon(Symbols.restore_rounded, size: 22),
                ),
                IconButton(
                  tooltip: t.trashDeleteForever,
                  onPressed: onDeleteForever,
                  color: cs.error,
                  icon: const Icon(Symbols.delete_forever_rounded, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
