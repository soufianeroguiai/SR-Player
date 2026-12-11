import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../l10n/app_localizations.dart';
import '../../models/trash_item.dart';
import '../../services/trash_service.dart';
import '../../widgets/expressive_header.dart';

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
        title: Text(t.trashDeleteForever),
        content: Text(t.trashDeleteForeverConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.cancel)),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t.delete,
                  style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error))),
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
        title: Text(t.trashEmptyTrash),
        content: Text(t.trashEmptyTrashConfirm(count)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.cancel)),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t.delete,
                  style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error))),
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
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    child: Row(
                      children: [
                        Icon(Symbols.delete_rounded,
                            size: 16, color: cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          t.trashItemCount(items.length, sizeStr),
                          style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                      itemCount: items.length,
                      itemBuilder: (_, i) => _TrashTile(
                        item: items[i],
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
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  const _TrashTile({
    required this.item,
    required this.onRestore,
    required this.onDeleteForever,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Symbols.video_file_rounded,
                    color: cs.onSurfaceVariant, size: 24),
              ),
              const SizedBox(width: 12),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.formattedSize}  •  ${item.formattedDate}',
                      style: TextStyle(
                          color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Symbols.more_vert_rounded,
                    color: cs.onSurfaceVariant),
                onSelected: (v) {
                  if (v == 'restore') onRestore();
                  if (v == 'delete') onDeleteForever();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'restore',
                    child: Row(children: [
                      const Icon(Symbols.restore_rounded, size: 20),
                      const SizedBox(width: 12),
                      Text(t.trashRestore),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(children: [
                      Icon(Symbols.delete_forever_rounded,
                          size: 20, color: cs.error),
                      const SizedBox(width: 12),
                      Text(t.trashDeleteForever,
                          style: TextStyle(color: cs.error)),
                    ]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}