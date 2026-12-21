import 'package:material_symbols_icons/symbols.dart';
import '../widgets/expressive_header.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/stream_strings.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart';

class SubtitleBatchMergeScreen extends StatefulWidget {
  final List<VideoItem> videos;
  final bool preSelectAll;

  const SubtitleBatchMergeScreen({
    super.key,
    required this.videos,
    this.preSelectAll = true,
  });

  @override
  State<SubtitleBatchMergeScreen> createState() =>
      _SubtitleBatchMergeScreenState();
}

class _SubtitleBatchMergeScreenState extends State<SubtitleBatchMergeScreen> {
  static const _langs = ['ara', 'eng', 'fra'];
  static const int _burnWarningThreshold = 10;

  late List<_Item> _items;
  bool _burn = false;
  bool _preferCompat = false;
  int _langIdx = 0;
  double _offsetSec = 0;

  bool _running = false;
  bool _cancelRequested = false;
  int _currentIdx = -1;
  int _successCount = 0;
  int _failCount = 0;

  // ETA
  DateTime? _runStartTime;
  Duration? _eta;

  @override
  void initState() {
    super.initState();
    _initItems();
  }

  void _initItems() {
    final settings = context.read<SettingsProvider>();
    _items = widget.videos.map((v) {
      final srt = SubtitleService.findSrt(
        v.path,
        extraFolder: settings.subtitleFolder,
      );
      final withSub = srt != null;
      return _Item(
        video: v,
        srtPath: srt,
        selected: withSub && widget.preSelectAll,
      );
    }).toList();
  }

  int get _withSub => _items.where((e) => e.hasSub).length;
  int get _selectedCount => _items.where((e) => e.selected).length;
  int get _selectedWithSub =>
      _items.where((e) => e.selected && e.hasSub).length;

  bool get _allSelected =>
      _items.where((e) => e.hasSub).every((e) => e.selected);

  int get _totalSelectedBytes => _items
      .where((e) => e.selected && e.hasSub)
      .fold(0, (sum, e) => sum + e.video.size);

  String _formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  void _toggleSelect(int i) {
    if (_running) return;
    if (!_items[i].hasSub) return;
    setState(() => _items[i].selected = !_items[i].selected);
  }

  void _selectAll() {
    if (_running) return;
    setState(() {
      for (final item in _items) {
        if (item.hasSub) item.selected = true;
      }
    });
  }

  void _deselectAll() {
    if (_running) return;
    setState(() {
      for (final item in _items) {
        item.selected = false;
      }
    });
  }

  // ─────────────────────── مساحة التخزين ───────────────────────

  /// تقدير: Soft يحتاج نسخة كاملة من كل فيديو.
  /// Burn يحتاج أيضاً نسخة كاملة (MP4 حوالي نفس الحجم أو أكثر).
  int get _estimatedOutputBytes {
    // Soft: نسخة كاملة لكل فيديو (نفس الحجم)
    // Burn: نفس الحجم تقريباً (قد يزيد 10-20%)
    if (_burn) {
      return (_totalSelectedBytes * 1.2).round();
    }
    return _totalSelectedBytes;
  }

  // ─────────────────────── تأكيد Burn الطويل ───────────────────────

  Future<bool> _confirmBurnIfNeeded() async {
    if (!_burn) return true;
    if (_selectedWithSub < _burnWarningThreshold) return true;

    final s = StreamStrings.of(context);
    final estimatedMinutes = _selectedWithSub * 6;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.batchBurnWarningTitle),
        content: Text(s.batchBurnWarningBody(
            _selectedWithSub, estimatedMinutes)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.batchBurnWarningConfirm)),
        ],
      ),
    );
    return ok == true;
  }

  // ─────────────────────── بدء ───────────────────────

  Future<void> _start() async {
    if (_selectedWithSub == 0 || _running) return;

    if (!await _confirmBurnIfNeeded()) return;
    if (!mounted) return;

    final s = StreamStrings.of(context);
    final lib = context.read<LibraryProvider>();
    final settings = context.read<SettingsProvider>();
    final subtitleSettings = settings.subtitleSettings;
    final encoding = settings.subtitleEncoding;

    setState(() {
      _running = true;
      _cancelRequested = false;
      _currentIdx = -1;
      _successCount = 0;
      _failCount = 0;
      _runStartTime = DateTime.now();
      _eta = null;
    });

    final outputDir = _buildOutputDir();

    for (var i = 0; i < _items.length; i++) {
      if (_cancelRequested) break;
      final item = _items[i];
      if (!item.selected || !item.hasSub) continue;

      setState(() => _currentIdx = i);
      try {
        final entries = await SubtitleMergeService.parse(
            item.srtPath!, encoding, subtitleSettings);
        if (entries.isEmpty) {
          _failCount++;
          _updateEta();
          continue;
        }

        final basePath =
            '$outputDir/${_stripExtension(item.video.name)}';
        final saved = await SubtitleMergeService.mergeToFile(
          videoPath: item.video.path,
          videoName: item.video.name,
          entries: entries,
          offset: Duration(milliseconds: (_offsetSec * 1000).round()),
          burnIn: _burn,
          outputBasePath: basePath,
          lang: _langs[_langIdx],
          preferCompat: _preferCompat,
          sourceExt: item.ext.isEmpty ? 'srt' : item.ext,
          sourcePath: item.srtPath,
        );
        if (saved != null) {
          _successCount++;
        } else {
          _failCount++;
        }
      } catch (e) {
        debugPrint('Batch merge #$i: $e');
        _failCount++;
      }
      _updateEta();
    }

    try {
      await lib.scan();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _running = false;
      _currentIdx = -1;
      _eta = null;
    });

    if (_cancelRequested) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.batchMergeCancelled)),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.batchMergeDone),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.batchMergeSummary(_successCount, _failCount)),
            const SizedBox(height: 8),
            Text(
              s.batchMergeSavedTo(outputDir),
              style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.batchMergeOk),
          ),
        ],
      ),
    );
  }

  void _updateEta() {
    final start = _runStartTime;
    if (start == null) return;
    final done = _successCount + _failCount;
    if (done == 0) return;
    final elapsed = DateTime.now().difference(start);
    final perItem = elapsed.inMilliseconds / done;
    final remaining = _selectedWithSub - done;
    if (remaining <= 0) {
      _eta = Duration.zero;
    } else {
      _eta = Duration(milliseconds: (perItem * remaining).round());
    }
    if (mounted) setState(() {});
  }

  String _stripExtension(String name) {
    final i = name.lastIndexOf('.');
    return i > 0 ? name.substring(0, i) : name;
  }

  String _buildOutputDir() {
    if (widget.videos.isEmpty) return '';
    final first = widget.videos.first;
    final i = first.path.lastIndexOf('/');
    final parent = i > 0 ? first.path.substring(0, i) : '';
    return '$parent/_SR_Merged';
  }

  void _cancel() async {
    setState(() => _cancelRequested = true);
    // إلغاء فوري لـ FFmpeg
    await SubtitleMergeService.cancelCurrent();
  }

  String _formatEta(Duration? eta) {
    if (eta == null) return '';
    final s = StreamStrings.of(context);
    if (eta.inSeconds < 60) {
      return s.batchEtaSeconds(eta.inSeconds);
    }
    return s.batchEtaMinutes(eta.inMinutes);
  }

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return PopScope(
      canPop: !_running,
      child: Scaffold(
        appBar: ExpressiveAppBar(
          title: s.batchMergeTitle,
          showBack: !_running,
          leading: _running
              ? ExpressiveRoundButton(
                  icon: Symbols.close_rounded,
                  onTap: _cancel,
                )
              : null,
          actions: [
            if (!_running && _withSub > 0)
              PopupMenuButton<String>(
                tooltip: 'Select',
                child: const ExpressiveRoundIcon(Symbols.checklist_rounded),
                onSelected: (v) {
                  if (v == 'all') _selectAll();
                  if (v == 'none') _deselectAll();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'all',
                    child: Row(children: [
                      const Icon(Symbols.select_all_rounded, size: 20),
                      const SizedBox(width: 12),
                      Text(s.batchSelectAll),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'none',
                    child: Row(children: [
                      const Icon(Symbols.deselect_rounded, size: 20),
                      const SizedBox(width: 12),
                      Text(s.batchSelectNone),
                    ]),
                  ),
                ],
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // ملخص
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.movie_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.batchMergeIntro(_selectedWithSub, _items.length),
                          style: tt.bodyLarge,
                        ),
                      ),
                    ]),
                    if (_selectedWithSub > 0) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        Icon(Icons.storage_rounded,
                            size: 14, color: cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          s.batchEstimateSize(
                              _formatBytes(_estimatedOutputBytes)),
                          style: tt.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        Icon(Icons.folder_rounded,
                            size: 14, color: cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _buildOutputDir(),
                            style: tt.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontFamily: 'monospace'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ]),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // الإعدادات
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(s.modeSoft)),
                        ButtonSegment(value: true, label: Text(s.modeBurn)),
                      ],
                      selected: {_burn},
                      onSelectionChanged: _running
                          ? null
                          : (v) => setState(() => _burn = v.first),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _burn ? s.modeBurnHint : s.modeSoftHint,
                      style:
                          tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    if (!_burn) ...[
                      const SizedBox(height: 12),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                              value: false, label: Text(s.modeFullCtrl)),
                          ButtonSegment(
                              value: true, label: Text(s.modeCompat)),
                        ],
                        selected: {_preferCompat},
                        onSelectionChanged: _running
                            ? null
                            : (v) =>
                                setState(() => _preferCompat = v.first),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _preferCompat
                            ? s.modeCompatHint
                            : s.modeFullCtrlHint,
                        style: tt.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                    if (!_burn) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        Text(s.langLabel),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                  value: 0, label: Text(s.langAr)),
                              const ButtonSegment(
                                  value: 1, label: Text('English')),
                              const ButtonSegment(
                                  value: 2, label: Text('Français')),
                            ],
                            selected: {_langIdx},
                            onSelectionChanged: _running
                                ? null
                                : (v) =>
                                    setState(() => _langIdx = v.first),
                          ),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 12),
                    Row(children: [
                      const Icon(Icons.timer_outlined),
                      const SizedBox(width: 12),
                      Expanded(child: Text(s.delayLabel)),
                      IconButton(
                        icon: const Icon(Icons.remove_rounded),
                        onPressed: _running
                            ? null
                            : () => setState(() => _offsetSec -= 0.5),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          '${_offsetSec >= 0 ? '+' : ''}${_offsetSec.toStringAsFixed(1)}s',
                          textAlign: TextAlign.center,
                          style: tt.titleSmall,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: _running
                            ? null
                            : () => setState(() => _offsetSec += 0.5),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // زر التحديد الجماعي
            if (!_running && _withSub > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            _allSelected ? _deselectAll : _selectAll,
                        icon: Icon(_allSelected
                            ? Icons.deselect_rounded
                            : Icons.select_all_rounded),
                        label: Text(_allSelected
                            ? s.batchSelectNone
                            : s.batchSelectAll),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '$_selectedCount / $_withSub',
                        style: TextStyle(
                          color: cs.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // قائمة الحلقات
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    _buildItemTile(i, _items[i], cs, tt),
                ],
              ),
            ),
            const SizedBox(height: 20),

            if (_running) ...[
              LinearProgressIndicator(
                value: _selectedWithSub == 0
                    ? 0
                    : (_successCount + _failCount) / _selectedWithSub,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${_successCount + _failCount} / $_selectedWithSub',
                    style: tt.titleSmall,
                  ),
                  if (_eta != null) ...[
                    Text('  ·  ', style: tt.bodySmall),
                    Text(
                      '${s.batchEtaLabel} ${_formatEta(_eta)}',
                      style: tt.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _cancel,
                icon: const Icon(Icons.close_rounded),
                label: Text(s.batchMergeCancel),
              ),
            ] else
              FilledButton.icon(
                onPressed:
                    _selectedWithSub > 0 ? _start : null,
                icon: const Icon(Icons.merge_type_rounded),
                label: Text(s.batchMergeStart(_selectedWithSub)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemTile(int i, _Item item, ColorScheme cs, TextTheme tt) {
    final s = StreamStrings.of(context);
    final isCurrent = _currentIdx == i;
    final canSelect = item.hasSub && !_running;

    return ListTile(
      enabled: canSelect,
      onTap: canSelect ? () => _toggleSelect(i) : null,
      leading: canSelect
          ? Checkbox(
              value: item.selected,
              onChanged: (_) => _toggleSelect(i),
            )
          : Icon(
              item.hasSub
                  ? Icons.subtitles_rounded
                  : Icons.subtitles_off_rounded,
              color: item.hasSub ? cs.onSurfaceVariant : cs.error,
            ),
      title: Text(
        item.video.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isCurrent
              ? cs.primary
              : (item.hasSub
                  ? (item.selected ? cs.onSurface : cs.onSurfaceVariant)
                  : cs.error),
          fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      subtitle: Text(
        item.hasSub
            ? (item.srtPath!.split('/').last)
            : s.batchMergeNoSub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tt.bodySmall?.copyWith(
          color: item.hasSub ? cs.onSurfaceVariant : cs.error,
        ),
      ),
      trailing: isCurrent
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
    );
  }
}

class _Item {
  final VideoItem video;
  final String? srtPath;
  bool selected;

  _Item({
    required this.video,
    this.srtPath,
    this.selected = true,
  });

  bool get hasSub => srtPath != null;

  String get ext => (srtPath?.split('.').last ?? '').toLowerCase();
}