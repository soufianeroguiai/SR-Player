import 'dart:io';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/music_strings.dart';
import '../../l10n/stream_strings.dart';
import '../clip_editor_screen.dart';
import '../../models/audio_item.dart';
import '../../providers/music_provider.dart';
import '../../services/music_meta_service.dart';

String fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class SongArt extends StatelessWidget {
  final AudioItem? song;
  final double size;
  final double radius;
  final Color? bg;
  final Color? fg;
  final IconData icon;
  final Widget? overlay;

  const SongArt({
    super.key,
    required this.song,
    required this.size,
    this.radius = 15,
    this.bg,
    this.fg,
    this.icon = Symbols.music_note_rounded,
    this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = song;
    final artPath =
        (s != null && s.hasArt) ? MusicMetaService.artPathFor(s.path) : null;

    final placeholder = Container(
      width: size,
      height: size,
      color: bg ?? cs.primaryContainer,
      child: Icon(icon, size: size * 0.48, color: fg ?? cs.onPrimaryContainer),
    );

    Widget child = placeholder;
    if (artPath != null) {
      final dpr = MediaQuery.of(context).devicePixelRatio;
      child = Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(artPath),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * dpr).round(),
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => placeholder,
          ),
          if (overlay != null) overlay!,
        ],
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}

Future<String?> promptName(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
}) async {
  final s = MusicStrings.of(context);
  final ctrl = TextEditingController(text: initial);
  try {
    return await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(hintText: s.playlistNameHint),
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty) Navigator.pop(ctx, t);
          },
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isNotEmpty) Navigator.pop(ctx, t);
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  } finally {
    ctrl.dispose();
  }
}

Future<void> showAddToPlaylistSheet(
    BuildContext context, List<String> paths) async {
  final music = context.read<MusicProvider>();
  final s = MusicStrings.of(context);
  final messenger = ScaffoldMessenger.of(context);

  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final lists = ctx.watch<MusicProvider>().playlists;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(s.addToPlaylist,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w600)),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                leading: CircleAvatar(
                  backgroundColor: cs.primaryContainer,
                  child:
                      Icon(Symbols.add_rounded, color: cs.onPrimaryContainer),
                ),
                title: Text(s.newPlaylist),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final pl in lists)
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  leading: CircleAvatar(
                    backgroundColor: cs.secondaryContainer,
                    child: Icon(Symbols.queue_music_rounded,
                        color: cs.onSecondaryContainer),
                  ),
                  title: Text(pl.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(s.songsCount(pl.paths.length)),
                  onTap: () => Navigator.pop(ctx, pl.id),
                ),
            ],
          ),
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return;
  if (choice == '__new__') {
    final name = await promptName(context,
        title: s.newPlaylist, confirmLabel: s.create);
    if (name == null) return;
    await music.createPlaylist(name, paths: paths);
    messenger.showSnackBar(SnackBar(content: Text(s.addedToPlaylist(name))));
    return;
  }
  await music.addToPlaylist(choice, paths);
  final pl = music.playlistById(choice);
  if (pl != null) {
    messenger.showSnackBar(SnackBar(content: Text(s.addedToPlaylist(pl.name))));
  }
}

enum SongAction {
  playNext,
  enqueue,
  favorite,
  addToPlaylist,
  trim,
  ringtone,
  removeFromList
}

class MusicSongTile extends StatelessWidget {
  final AudioItem song;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFirst;
  final bool isLast;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final VoidCallback? onRemoveFromList;
  final AppLocalizations t;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onLongPress;

  const MusicSongTile({
    super.key,
    required this.song,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFirst,
    required this.isLast,
    required this.isFavorite,
    required this.onTap,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    this.onRemoveFromList,
    required this.t,
    this.selected = false,
    this.selectionMode = false,
    this.onLongPress,
  });

  (Color, Color) _artColors(ColorScheme cs) {
    switch (song.title.hashCode.abs() % 4) {
      case 0:
        return (cs.primaryContainer, cs.onPrimaryContainer);
      case 1:
        return (cs.tertiaryContainer, cs.onTertiaryContainer);
      case 2:
        return (cs.secondaryContainer, cs.onSecondaryContainer);
      default:
        return (const Color(0xFF324F34), const Color(0xFFCEEBCB));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = MusicStrings.of(context);
    final (artBg, artFg) = _artColors(cs);
    final bg = selected
        ? cs.secondaryContainer
        : (isCurrent ? cs.primaryContainer : cs.surfaceContainerHigh);
    final fg = isCurrent ? cs.onPrimaryContainer : cs.onSurface;
    final sub = isCurrent ? cs.primary : cs.onSurfaceVariant;

    final subtitle = [
      if (song.subtitleOwner.isNotEmpty) song.subtitleOwner,
      fmtDuration(song.duration),
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isFirst ? 24 : 6),
          bottom: Radius.circular(isLast ? 24 : 6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  SongArt(
                    song: song,
                    size: 46,
                    radius: isPlaying ? 23 : 15,
                    bg: isCurrent ? cs.primary : artBg,
                    fg: isCurrent ? cs.onPrimary : artFg,
                    icon: isCurrent
                        ? (isPlaying
                            ? Symbols.equalizer_rounded
                            : Symbols.pause_rounded)
                        : Symbols.music_note_rounded,
                    overlay: isCurrent
                        ? Container(
                            color: cs.primary.withValues(alpha: 0.72),
                            child: Icon(
                              isPlaying
                                  ? Symbols.equalizer_rounded
                                  : Symbols.pause_rounded,
                              size: 22,
                              color: cs.onPrimary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: fg,
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: sub, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (isFavorite)
                    Icon(Symbols.favorite_rounded,
                        size: 18, fill: 1, color: cs.tertiary),
                  if (selectionMode)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        selected
                            ? Symbols.check_circle_rounded
                            : Symbols.radio_button_unchecked_rounded,
                        fill: selected ? 1 : 0,
                        color: selected ? cs.primary : sub,
                      ),
                    )
                  else
                  SongMenuButton(
                    song: song,
                    isFavorite: isFavorite,
                    t: t,
                    sub: sub,
                    onPlayNext: onPlayNext,
                    onEnqueue: onEnqueue,
                    onToggleFavorite: onToggleFavorite,
                    onAddToPlaylist: onAddToPlaylist,
                    onRemoveFromList: onRemoveFromList,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// قائمة ⋮ للأغنية (مشتركة بين صف القائمة وبطاقة الشبكة).
class SongMenuButton extends StatelessWidget {
  final AudioItem song;
  final bool isFavorite;
  final AppLocalizations t;
  final Color sub;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final VoidCallback? onRemoveFromList;
  final bool dense;

  const SongMenuButton({
    super.key,
    required this.song,
    required this.isFavorite,
    required this.t,
    required this.sub,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    this.onRemoveFromList,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = MusicStrings.of(context);
    return PopupMenuButton<SongAction>(
      padding: dense ? EdgeInsets.zero : const EdgeInsets.all(8.0),
      constraints: dense ? const BoxConstraints(minWidth: 32, minHeight: 32) : null,
                    icon: Icon(Symbols.more_vert_rounded, color: sub),
                    onSelected: (a) {
                      switch (a) {
                        case SongAction.playNext:
                          onPlayNext();
                          break;
                        case SongAction.enqueue:
                          onEnqueue();
                          break;
                        case SongAction.favorite:
                          onToggleFavorite();
                          break;
                        case SongAction.addToPlaylist:
                          onAddToPlaylist();
                          break;
                        case SongAction.trim:
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ClipEditorScreen(
                                      path: song.path,
                                      name: song.title,
                                      mode: ClipMode.audio,
                                      sourceIsAudio: true)));
                          break;
                        case SongAction.ringtone:
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ClipEditorScreen(
                                      path: song.path,
                                      name: song.title,
                                      mode: ClipMode.ringtone,
                                      sourceIsAudio: true)));
                          break;
                        case SongAction.removeFromList:
                          onRemoveFromList?.call();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: SongAction.playNext,
                          child: Text(t.playNextAction)),
                      PopupMenuItem(
                          value: SongAction.enqueue,
                          child: Text(t.addToQueueAction)),
                      PopupMenuItem(
                          value: SongAction.favorite,
                          child: Text(isFavorite
                              ? s.removeFromFavorites
                              : s.addToFavorites)),
                      PopupMenuItem(
                          value: SongAction.addToPlaylist,
                          child: Text(s.addToPlaylist)),
                      PopupMenuItem(
                          value: SongAction.trim,
                          child:
                              Text(StreamStrings.of(context).menuTrimAudio)),
                      PopupMenuItem(
                          value: SongAction.ringtone,
                          child:
                              Text(StreamStrings.of(context).menuRingtone)),
                      if (onRemoveFromList != null)
                        PopupMenuItem(
                            value: SongAction.removeFromList,
                            child: Text(s.removeFromPlaylist)),
                    ],
                  );
  }
}

/// بطاقة أغنية للشبكة: غلاف مربع + العنوان + الفنان.
/// النقر يشغّل، والضغط المطول يبدأ التحديد.
class MusicSongGridCard extends StatelessWidget {
  final AudioItem song;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFavorite;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final AppLocalizations t;

  const MusicSongGridCard({
    super.key,
    required this.song,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFavorite,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    required this.t,
  });

  (Color, Color) _artColors(ColorScheme cs) {
    switch (song.title.hashCode.abs() % 4) {
      case 0:
        return (cs.primaryContainer, cs.onPrimaryContainer);
      case 1:
        return (cs.tertiaryContainer, cs.onTertiaryContainer);
      case 2:
        return (cs.secondaryContainer, cs.onSecondaryContainer);
      default:
        return (const Color(0xFF324F34), const Color(0xFFCEEBCB));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (artBg, artFg) = _artColors(cs);
    final sub = isCurrent ? cs.primary : cs.onSurfaceVariant;
    final subtitle =
        song.subtitleOwner.isNotEmpty ? song.subtitleOwner : fmtDuration(song.duration);

    return Material(
      color: selected
          ? cs.secondaryContainer
          : (isCurrent ? cs.primaryContainer : cs.surfaceContainerHigh),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, c) => Stack(
                  children: [
                    SongArt(
                      song: song,
                      size: c.maxWidth,
                      radius: isPlaying ? c.maxWidth / 2.6 : 18,
                      bg: isCurrent ? cs.primary : artBg,
                      fg: isCurrent ? cs.onPrimary : artFg,
                      icon: isCurrent
                          ? (isPlaying
                              ? Symbols.equalizer_rounded
                              : Symbols.pause_rounded)
                          : Symbols.music_note_rounded,
                      overlay: isCurrent
                          ? Container(
                              color: cs.primary.withValues(alpha: 0.72),
                              child: Icon(
                                isPlaying
                                    ? Symbols.equalizer_rounded
                                    : Symbols.pause_rounded,
                                size: 30,
                                color: cs.onPrimary,
                              ),
                            )
                          : null,
                    ),
                    if (selectionMode)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          selected
                              ? Symbols.check_circle_rounded
                              : Symbols.radio_button_unchecked_rounded,
                          fill: selected ? 1 : 0,
                          size: 24,
                          color: selected ? cs.primary : Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: isCurrent
                                    ? cs.onPrimaryContainer
                                    : cs.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: sub, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    if (isFavorite && selectionMode)
                      Icon(Symbols.favorite_rounded,
                          size: 16, fill: 1, color: cs.tertiary),
                    if (!selectionMode)
                      SongMenuButton(
                        song: song,
                        isFavorite: isFavorite,
                        t: t,
                        sub: sub,
                        dense: true,
                        onPlayNext: onPlayNext,
                        onEnqueue: onEnqueue,
                        onToggleFavorite: onToggleFavorite,
                        onAddToPlaylist: onAddToPlaylist,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
