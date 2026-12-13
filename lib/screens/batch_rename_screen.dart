import 'dart:io';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../l10n/batch_rename_strings.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../services/smart_rename_service.dart';

class BatchRenameScreen extends StatefulWidget {
  final List<VideoItem> videos;

  const BatchRenameScreen({super.key, required this.videos});

  @override
  State<BatchRenameScreen> createState() => _BatchRenameScreenState();
}

enum _RenamePattern { tvSeries, numbered, keepName, custom }
enum _SortMode { auto, name, date, size }

class _BatchRenameScreenState extends State<BatchRenameScreen> {
  _RenamePattern _pattern = _RenamePattern.tvSeries;
  _SortMode _sortMode = _SortMode.auto;
  bool _sortAscending = true;

  final TextEditingController _showNameCtrl = TextEditingController();
  
  // الصيغة الافتراضية هي <Inc Nr>
  final TextEditingController _customFormatCtrl =
      TextEditingController(text: '<Inc Nr>');

  int _startNumber = 1;
  int _digits = 2;
  String _separator = ' - ';

  final Set<String> _excludedPaths = <String>{};
  late List<RenameOperationRule> _customRules;
  bool _executing = false;

  @override
  void initState() {
    super.initState();
    _customRules = [
      RenameOperationRule(
        id: 'trim_default',
        type: RenameOperationType.trimSpaces,
        collapseMultipleSpaces: true,
        replaceDotsAndUnderscores: true,
      ),
    ];
  }

  @override
  void dispose() {
    _showNameCtrl.dispose();
    _customFormatCtrl.dispose();
    super.dispose();
  }

  List<VideoItem> _sortedVideos() {
    final list = List<VideoItem>.from(widget.videos);
    switch (_sortMode) {
      case _SortMode.auto:
        final indexed = <({int ep, int idx, VideoItem v})>[];
        for (var i = 0; i < list.length; i++) {
          final ep =
              SmartRenameService.extractEpisodeNumber(list[i].name) ?? 999999;
          indexed.add((ep: ep, idx: i, v: list[i]));
        }
        indexed.sort((a, b) {
          final c = a.ep.compareTo(b.ep);
          return c != 0 ? c : a.idx.compareTo(b.idx);
        });
        list
          ..clear()
          ..addAll(indexed.map((e) => e.v));
        break;
      case _SortMode.name:
        list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case _SortMode.date:
        list.sort((a, b) => a.modified.compareTo(b.modified));
        break;
      case _SortMode.size:
        list.sort((a, b) => a.size.compareTo(b.size));
        break;
    }
    return _sortAscending ? list : list.reversed.toList();
  }

  List<RenameOperationRule> _buildRules() {
    switch (_pattern) {
      case _RenamePattern.tvSeries:
        return [
          RenameOperationRule(
            id: 'trim',
            type: RenameOperationType.trimSpaces,
            collapseMultipleSpaces: true,
            replaceDotsAndUnderscores: true,
          ),
          RenameOperationRule(
            id: 'tv',
            type: RenameOperationType.tvSeries,
            seriesName: _showNameCtrl.text.trim(),
            seasonNumber: 1, // قيمة افتراضية
            startEpisode: 1, // قيمة افتراضية
            extractExistingEpisode: true, // يحاول استخراج الرقم من الملف الأصلي
            seriesFormat: _customFormatCtrl.text.trim().isEmpty
                ? '<Inc Nr>'
                : _customFormatCtrl.text.trim(),
          ),
        ];
      case _RenamePattern.numbered:
        return [
          RenameOperationRule(
            id: 'trim',
            type: RenameOperationType.trimSpaces,
            collapseMultipleSpaces: true,
            replaceDotsAndUnderscores: true,
          ),
          RenameOperationRule(
            id: 'num',
            type: RenameOperationType.numbering,
            startNumber: _startNumber,
            digits: _digits,
            separator: _separator,
            numberPosition: NumberPosition.prefix,
          ),
        ];
      case _RenamePattern.keepName:
        return [
          RenameOperationRule(
            id: 'trim',
            type: RenameOperationType.trimSpaces,
            collapseMultipleSpaces: true,
            replaceDotsAndUnderscores: true,
          ),
        ];
      case _RenamePattern.custom:
        return List<RenameOperationRule>.from(_customRules);
    }
  }

  Future<void> _undoRenamedItems(
    LibraryProvider lib,
    List<({VideoItem oldVideo, VideoItem newVideo})> renamedItems,
  ) async {
    for (final pair in renamedItems.reversed) {
      try {
        final currentFile = File(pair.newVideo.path);
        if (await currentFile.exists()) {
          await currentFile.rename(pair.oldVideo.path);
        }
        await lib.migratePath(
          pair.newVideo.path,
          pair.oldVideo.path,
          updatedItem: pair.oldVideo,
        );
      } catch (_) {}
    }
  }

  Future<void> _confirmAndExecute(
    BatchRenameStrings s,
    List<VideoRenamePreviewItem> activePreviews,
  ) async {
    if (_executing) return;
    final executable = activePreviews.where((p) => p.canExecute).toList();
    if (executable.isEmpty) return;
    final skip = activePreviews.length - executable.length;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.confirmTitle),
        content: Text(s.confirmBody(executable.length, skip)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.confirm)),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _executing = true);
    final lib = context.read<LibraryProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final execResult = await SmartRenameService.executeBatch(executable);

    final renamedMap = <String, VideoItem>{
      for (final pair in execResult.renamedItems)
        pair.oldVideo.path: pair.newVideo,
    };
    for (final pair in execResult.renamedItems) {
      await lib.migratePath(
        pair.oldVideo.path,
        pair.newVideo.path,
        updatedItem: pair.newVideo,
      );
    }

    final finalVideos = <VideoItem>[];
    for (final v in _sortedVideos()) {
      final updated = renamedMap[v.path];
      if (updated != null) {
        final migrated = lib.allVideos
                .where((item) => item.path == updated.path)
                .firstOrNull ??
            updated;
        finalVideos.add(migrated);
      } else {
        finalVideos.add(v);
      }
    }

    if (!mounted) return;
    setState(() => _executing = false);

    if (execResult.errors.isNotEmpty && mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.errorsTitle),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final err in execResult.errors)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(err, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(s.ok)),
          ],
        ),
      );
    }

    if (execResult.renamedItems.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(s.renameAll(execResult.renamedItems.length)),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _undoRenamedItems(lib, execResult.renamedItems),
          ),
        ),
      );
    }

    if (!mounted) return;
    Navigator.pop(context, finalVideos);
  }

  // ═══════════════════ النوافذ السفلية (BottomSheets) ═══════════════════

  void _showPatternSheet(BatchRenameStrings s, ColorScheme cs) {
    final items = <(_RenamePattern, IconData, String, String)>[
      (
        _RenamePattern.tvSeries,
        Symbols.live_tv_rounded,
        s.patternTvSeries,
        s.patternTvSeriesDesc
      ),
      (
        _RenamePattern.numbered,
        Symbols.format_list_numbered_rounded,
        s.patternNumbered,
        s.patternNumberedDesc
      ),
      (
        _RenamePattern.keepName,
        Symbols.cleaning_services_rounded,
        s.patternKeepName,
        s.patternKeepNameDesc
      ),
      (
        _RenamePattern.custom,
        Symbols.tune_rounded,
        s.patternCustom,
        s.patternCustomDesc
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('اختر نمط إعادة التسمية',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
            ),
            for (final item in items)
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                leading: Icon(item.$2,
                    color: _pattern == item.$1
                        ? cs.primary
                        : cs.onSurfaceVariant),
                title: Text(item.$3,
                    style: TextStyle(
                        fontWeight: _pattern == item.$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _pattern == item.$1
                            ? cs.primary
                            : cs.onSurface)),
                subtitle: Text(item.$4,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                trailing: _pattern == item.$1
                    ? Icon(Symbols.check_circle_rounded, color: cs.primary)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _pattern = item.$1);
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showSortSheet(BatchRenameStrings s, ColorScheme cs) {
    final items = <(_SortMode, String)>[
      (_SortMode.auto, s.sortAuto),
      (_SortMode.name, s.sortName),
      (_SortMode.date, s.sortDate),
      (_SortMode.size, s.sortSize),
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('ترتيب الملفات',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
            ),
            for (final item in items)
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                title: Text(item.$2,
                    style: TextStyle(
                        fontWeight: _sortMode == item.$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _sortMode == item.$1
                            ? cs.primary
                            : cs.onSurface)),
                trailing: _sortMode == item.$1
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _sortAscending
                                ? Symbols.arrow_upward_rounded
                                : Symbols.arrow_downward_rounded,
                            color: cs.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Icon(Symbols.check_circle_rounded, color: cs.primary),
                        ],
                      )
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (_sortMode == item.$1) {
                    setState(() => _sortAscending = !_sortAscending);
                  } else {
                    setState(() {
                      _sortMode = item.$1;
                      _sortAscending = true;
                    });
                  }
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  // ✅ نافذة اختيار الوسوم (Tags Sheet)
  void _showTagsSheet(ColorScheme cs) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('تنسيق الأسماء',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
            ),
            ListTile(
              leading: Icon(Symbols.format_list_numbered_rounded, color: cs.primary),
              title: const Text('<Inc Nr>', style: TextStyle(fontFamily: 'monospace')),
              subtitle: const Text('رقم متسلسل (01, 02, 03...)'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _customFormatCtrl.text = '<Inc Nr>');
              },
            ),
            ListTile(
              leading: Icon(Symbols.live_tv_rounded, color: cs.primary),
              title: const Text('<Season> - <Episode>', style: TextStyle(fontFamily: 'monospace')),
              subtitle: const Text('الموسم والحلقة (S01 - E01)'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _customFormatCtrl.text = '<Season> - <Episode>');
              },
            ),
            ListTile(
              leading: Icon(Symbols.code_rounded, color: cs.primary),
              title: const Text('تخصيص...'),
              subtitle: const Text('كتابة صيغة خاصة بك'),
              onTap: () {
                Navigator.pop(ctx);
                _showCustomFormatDialog(cs);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showCustomFormatDialog(ColorScheme cs) {
    final tempCtrl = TextEditingController(text: _customFormatCtrl.text);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تخصيص الصيغة'),
        content: TextField(
          controller: tempCtrl,
          style: const TextStyle(fontFamily: 'monospace'),
          decoration: const InputDecoration(
            hintText: 'مثال: S01E01',
            helperText: 'استخدم <Season> للموسم، <Episode> للحلقة، <Inc Nr> للرقم المتسلسل',
            helperMaxLines: 2,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _customFormatCtrl.text = tempCtrl.text.trim().isEmpty 
                  ? '<Inc Nr>' 
                  : tempCtrl.text.trim();
              });
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  // ═══════════════════ واجهة المستخدم ═══════════════════

  @override
  Widget build(BuildContext context) {
    final s = BatchRenameStrings.of(context);
    final cs = Theme.of(context).colorScheme;

    final sorted = _sortedVideos();
    final includedVideos =
        sorted.where((v) => !_excludedPaths.contains(v.path)).toList();
    final activePreviews = SmartRenameService.buildBatchPreview(
      videos: includedVideos,
      rules: _buildRules(),
    );
    final previewByPath = <String, VideoRenamePreviewItem>{
      for (final p in activePreviews) p.video.path: p,
    };
    final readyCount = activePreviews.where((p) => p.canExecute).length;

    return PopScope(
      canPop: !_executing,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.screenTitle,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              Text(
                '${includedVideos.length} / ${widget.videos.length} · ${s.fileCount(widget.videos.length)}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'ترتيب',
              icon: Icon(
                Symbols.sort_rounded,
                color: _sortMode != _SortMode.auto || !_sortAscending
                    ? cs.primary
                    : null,
              ),
              onPressed: () => _showSortSheet(s, cs),
            ),
            IconButton(
              tooltip: 'نمط التسمية',
              icon: Icon(
                Symbols.tune_rounded,
                color: _pattern != _RenamePattern.tvSeries ? cs.primary : null,
              ),
              onPressed: () => _showPatternSheet(s, cs),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            // ✅ التصميم الجديد: حقل الاسم + زر الوسوم
            if (_pattern == _RenamePattern.tvSeries)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _showNameCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: s.showNameLabel,
                          hintText: 'اكتب اسم المسلسل هنا...',
                          isDense: true,
                          filled: true,
                          fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // زر صغير لفتح نافذة الوسوم
                    Material(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _showTagsSheet(cs),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Symbols.tag_rounded, color: cs.onPrimaryContainer, size: 20),
                              Text(
                                _customFormatCtrl.text.length > 8 
                                  ? '${_customFormatCtrl.text.substring(0, 8)}...' 
                                  : _customFormatCtrl.text,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: cs.onPrimaryContainer,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
            // عرض إعدادات الأنماط الأخرى (رقم، بدون تغيير، مخصص)
            if (_pattern != _RenamePattern.tvSeries)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: _buildOtherPatternsOptions(s, cs),
              ),

            const SizedBox(height: 4),
            Expanded(
              child: _buildPreviewList(
                s,
                cs,
                sorted: sorted,
                previewByPath: previewByPath,
                activePreviews: activePreviews,
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _executing ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(s.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: (_executing || readyCount == 0)
                        ? null
                        : () => _confirmAndExecute(s, activePreviews),
                    icon: _executing
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: cs.onPrimary),
                          )
                        : const Icon(Symbols.check_rounded),
                    label: Text(s.renameAll(readyCount)),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtherPatternsOptions(BatchRenameStrings s, ColorScheme cs) {
    if (_pattern == _RenamePattern.keepName) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Symbols.cleaning_services_rounded, size: 18, color: cs.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.patternKeepNameDesc,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
    }
    
    if (_pattern == _RenamePattern.numbered) {
       return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StepperNumberTile(
                  label: s.startNumberLabel,
                  value: _startNumber,
                  min: 0,
                  max: 9999,
                  onChanged: (v) => setState(() => _startNumber = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StepperNumberTile(
                  label: s.digitsLabel,
                  value: _digits,
                  min: 1,
                  max: 6,
                  onChanged: (v) => setState(() => _digits = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SeparatorField(
            initial: _separator,
            label: s.separatorLabel,
            onChanged: (v) => setState(() => _separator = v),
          ),
        ],
      );
    }

    if (_pattern == _RenamePattern.custom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_customRules.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(s.operationsEmpty,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
            )
          else
            ...List.generate(_customRules.length, (i) {
              final rule = _customRules[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _CustomRuleTile(
                  key: ValueKey(rule.id),
                  rule: rule,
                  s: s,
                  onChanged: () => setState(() {}),
                  onDelete: () => setState(() => _customRules.removeAt(i)),
                ),
              );
            }),
          const SizedBox(height: 4),
          FilledButton.tonalIcon(
            onPressed: _executing ? null : () => _showAddOperationSheet(s),
            icon: const Icon(Symbols.add_rounded),
            label: Text(s.addOperation),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildPreviewList(
    BatchRenameStrings s,
    ColorScheme cs, {
    required List<VideoItem> sorted,
    required Map<String, VideoRenamePreviewItem> previewByPath,
    required List<VideoRenamePreviewItem> activePreviews,
  }) {
    if (sorted.isEmpty) {
      return Center(
        child: Text(s.previewEmpty,
            style: TextStyle(color: cs.onSurfaceVariant)),
      );
    }

    final missingEp =
        _pattern == _RenamePattern.tvSeries
            ? activePreviews
                .where((p) =>
                    SmartRenameService.extractEpisodeNumber(p.video.name) == null)
                .length
            : 0;

    final hasBanner = missingEp > 0 ? 1 : 0;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 16),
      itemCount: sorted.length + hasBanner,
      itemBuilder: (_, i) {
        if (hasBanner > 0 && i == 0) {
          return Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.tertiaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Symbols.info_rounded,
                    size: 16, color: cs.onTertiaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تنبيه: $missingEp ملفات لا تحتوي على رقم حلقة، سيتم ترقيمها تلقائياً.',
                    style: TextStyle(
                        color: cs.onTertiaryContainer, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          );
        }
        final video = sorted[i - hasBanner];
        final excluded = _excludedPaths.contains(video.path);
        final item = previewByPath[video.path];
        final detectedEp = SmartRenameService.extractEpisodeNumber(video.name);

        return _PreviewTile(
          video: video,
          preview: item,
          included: !excluded,
          detectedEpisode: detectedEp,
          s: s,
          cs: cs,
          onToggleIncluded: _executing
              ? null
              : (val) {
                  setState(() {
                    if (val == true) {
                      _excludedPaths.remove(video.path);
                    } else {
                      _excludedPaths.add(video.path);
                    }
                  });
                },
        );
      },
    );
  }

  Future<void> _showAddOperationSheet(BatchRenameStrings s) async {
    final cs = Theme.of(context).colorScheme;
    final types = <(RenameOperationType, IconData, String, String)>[
      (
        RenameOperationType.addPrefix,
        Symbols.text_fields_rounded,
        s.opPrefix,
        s.opPrefixDesc
      ),
      (
        RenameOperationType.addSuffix,
        Symbols.text_fields_rounded,
        s.opSuffix,
        s.opSuffixDesc
      ),
      (
        RenameOperationType.replace,
        Symbols.find_replace_rounded,
        s.opReplace,
        s.opReplaceDesc
      ),
      (
        RenameOperationType.numbering,
        Symbols.format_list_numbered_rounded,
        s.opNumbering,
        s.opNumberingDesc
      ),
      (
        RenameOperationType.tvSeries,
        Symbols.live_tv_rounded,
        s.opTvSeries,
        s.opTvSeriesDesc
      ),
      (
        RenameOperationType.trimSpaces,
        Symbols.cleaning_services_rounded,
        s.opTrimSpaces,
        s.opTrimSpacesDesc
      ),
    ];

    final chosen = await showModalBottomSheet<RenameOperationType>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(s.addOperation,
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        )),
              ),
              for (final t in types)
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  leading: Icon(t.$2, color: cs.primary),
                  title: Text(t.$3),
                  subtitle: Text(t.$4,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurfaceVariant)),
                  onTap: () => Navigator.pop(ctx, t.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      setState(() {
        _customRules.add(RenameOperationRule(
          id: 'op_${chosen.name}_${DateTime.now().microsecondsSinceEpoch}',
          type: chosen,
          enabled: true,
        ));
      });
    }
  }
}

// ════════════════════ ودجات مساعدة ════════════════════

class _StepperNumberTile extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _StepperNumberTile({
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                Text('$value',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Symbols.remove_rounded, size: 18),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Symbols.add_rounded, size: 18),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  final String fieldKey;
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  const _NumberField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: ValueKey('numfield_$fieldKey'),
      initialValue: value.toString(),
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: (v) {
        final n = int.tryParse(v);
        if (n != null) onChanged(n.clamp(min, max));
      },
    );
  }
}

class _SeparatorField extends StatelessWidget {
  final String initial;
  final String label;
  final ValueChanged<String> onChanged;

  const _SeparatorField({
    required this.initial,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: const ValueKey('numfield_separator'),
      initialValue: initial,
      decoration: InputDecoration(labelText: label, isDense: true),
      onChanged: onChanged,
    );
  }
}

class _CustomRuleTile extends StatefulWidget {
  final RenameOperationRule rule;
  final BatchRenameStrings s;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _CustomRuleTile({
    super.key,
    required this.rule,
    required this.s,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_CustomRuleTile> createState() => _CustomRuleTileState();
}

class _CustomRuleTileState extends State<_CustomRuleTile> {
  bool _expanded = true;

  String _title() {
    switch (widget.rule.type) {
      case RenameOperationType.addPrefix:
        return widget.s.opPrefix;
      case RenameOperationType.addSuffix:
        return widget.s.opSuffix;
      case RenameOperationType.replace:
        return widget.s.opReplace;
      case RenameOperationType.numbering:
        return widget.s.opNumbering;
      case RenameOperationType.tvSeries:
        return widget.s.opTvSeries;
      case RenameOperationType.trimSpaces:
        return widget.s.opTrimSpaces;
      default:
        return widget.rule.type.name;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(_title(),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _expanded
                      ? Symbols.expand_less_rounded
                      : Symbols.expand_more_rounded,
                  size: 20,
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: Icon(Symbols.delete_outline_rounded,
                    color: cs.error, size: 20),
                onPressed: widget.onDelete,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: !_expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _fieldsFor(cs),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _fieldsFor(ColorScheme cs) {
    switch (widget.rule.type) {
      case RenameOperationType.addPrefix:
      case RenameOperationType.addSuffix:
        return TextFormField(
          key: ValueKey('${widget.rule.id}_text'),
          initialValue: widget.rule.text,
          onChanged: (v) {
            widget.rule.text = v;
            widget.onChanged();
          },
          decoration:
              InputDecoration(labelText: widget.s.textLabel, isDense: true),
        );

      case RenameOperationType.replace:
        return Column(
          children: [
            TextFormField(
              key: ValueKey('${widget.rule.id}_find'),
              initialValue: widget.rule.text,
              onChanged: (v) {
                widget.rule.text = v;
                widget.onChanged();
              },
              decoration: InputDecoration(
                  labelText: widget.s.searchLabel, isDense: true),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: ValueKey('${widget.rule.id}_repl'),
              initialValue: widget.rule.replacement,
              onChanged: (v) {
                widget.rule.replacement = v;
                widget.onChanged();
              },
              decoration: InputDecoration(
                  labelText: widget.s.replaceWithLabel, isDense: true),
            ),
          ],
        );

      case RenameOperationType.numbering:
        return Row(
          children: [
            Expanded(
              child: _NumberField(
                fieldKey: '${widget.rule.id}_start',
                label: widget.s.numberStartLabel,
                value: widget.rule.startNumber,
                onChanged: (v) {
                  widget.rule.startNumber = v;
                  widget.onChanged();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _NumberField(
                fieldKey: '${widget.rule.id}_digits',
                label: widget.s.digitsLabel,
                value: widget.rule.digits,
                min: 1,
                max: 6,
                onChanged: (v) {
                  widget.rule.digits = v;
                  widget.onChanged();
                },
              ),
            ),
          ],
        );

      case RenameOperationType.tvSeries:
        return Column(
          children: [
            TextFormField(
              key: ValueKey('${widget.rule.id}_series'),
              initialValue: widget.rule.seriesName,
              onChanged: (v) {
                widget.rule.seriesName = v;
                widget.onChanged();
              },
              decoration: InputDecoration(
                  labelText: widget.s.showNameLabel, isDense: true),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _NumberField(
                    fieldKey: '${widget.rule.id}_season',
                    label: widget.s.seasonLabel,
                    value: widget.rule.seasonNumber,
                    onChanged: (v) {
                      widget.rule.seasonNumber = v;
                      widget.onChanged();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _NumberField(
                    fieldKey: '${widget.rule.id}_episode',
                    label: widget.s.startEpisodeLabel,
                    value: widget.rule.startEpisode,
                    onChanged: (v) {
                      widget.rule.startEpisode = v;
                      widget.onChanged();
                    },
                  ),
                ),
              ],
            ),
          ],
        );

      case RenameOperationType.trimSpaces:
        return Text(
          widget.rule.collapseMultipleSpaces &&
                  widget.rule.replaceDotsAndUnderscores
              ? widget.s.opTrimSpacesDesc
              : '...',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5),
        );

      default:
        return const SizedBox.shrink();
    }
  }
}

class _PreviewTile extends StatelessWidget {
  final VideoItem video;
  final VideoRenamePreviewItem? preview;
  final bool included;
  final int? detectedEpisode;
  final BatchRenameStrings s;
  final ColorScheme cs;
  final ValueChanged<bool?>? onToggleIncluded;

  const _PreviewTile({
    required this.video,
    required this.preview,
    required this.included,
    required this.detectedEpisode,
    required this.s,
    required this.cs,
    required this.onToggleIncluded,
  });

  @override
  Widget build(BuildContext context) {
    final isError = included && (preview?.hasConflict ?? false);
    final isChanged = included && (preview?.isChanged ?? false);

    String? status;
    if (included && preview != null) {
      if (preview!.validationError != null) {
        status = preview!.validationError;
      } else if (preview!.hasDuplicateInBatch) {
        status = s.duplicateLabel;
      } else if (preview!.existsOnDisk) {
        status = s.fileExistsLabel;
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      decoration: BoxDecoration(
        color: !included
            ? cs.surfaceContainerLow
            : (isError
                ? cs.errorContainer.withValues(alpha: 0.2)
                : cs.surfaceContainerHigh),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isError
              ? cs.error
              : (isChanged
                  ? cs.primary.withValues(alpha: 0.3)
                  : Colors.transparent),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: included,
            onChanged: onToggleIncluded,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 11.5,
                      decoration: included ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    !included
                        ? '—'
                        : (isChanged ? preview!.newFileName : video.name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: !included
                          ? cs.outline
                          : (isError
                              ? cs.error
                              : (isChanged ? cs.primary : cs.onSurface)),
                      fontSize: 13.5,
                      fontWeight: isChanged ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: TextStyle(color: cs.error, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (included && detectedEpisode != null)
            Padding(
              padding: const EdgeInsets.only(top: 10, left: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'EP $detectedEpisode',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}