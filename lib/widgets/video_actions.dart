import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/stream_strings.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../screens/batch_rename_screen.dart';
import '../screens/info_screen.dart';
import '../services/trash_service.dart';
import 'clip_menu.dart';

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
