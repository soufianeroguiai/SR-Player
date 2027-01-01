import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/stream_strings.dart';
import '../l10n/studio_strings.dart';
import '../models/subtitle_settings.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/smart_rename_service.dart';
import '../services/subtitle_export.dart';
import '../services/subtitles.dart';
import '../widgets/expressive_header.dart';
import '../widgets/video_thumbnail_loader.dart';

// ───────── subtitle merge screen ─────────

class SubtitleMergeScreen extends StatefulWidget {
  final String path;
  final String name;
  const SubtitleMergeScreen({super.key, required this.path, required this.name});

  @override
  State<SubtitleMergeScreen> createState() => _SubtitleMergeScreenState();
}

class _SubtitleMergeScreenState extends State<SubtitleMergeScreen> {
  static const _langs = ['ara', 'eng', 'fra'];

  String? _subPath;
  String _encoding = 'UTF-8';
  List<SubtitleEntry> _entries = [];
  double _offsetSec = 0;
  bool _burn = false;
  int _langIdx = 0;
  bool _loading = false;
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    final st = context.read<SettingsProvider>();
    _encoding = st.subtitleEncoding;
    if (st.externalSubtitlesEnabled) {
      final found = SubtitleService.findSrt(widget.path,
          extraFolder: st.subtitleFolder);
      if (found != null) {
        _subPath = found;
        _reload();
      }
    }
  }

  Future<void> _reload() async {
    final path = _subPath;
    if (path == null) return;
    setState(() => _loading = true);
    final settings = context.read<SettingsProvider>().subtitleSettings;
    final entries = await SubtitleMergeService.parse(path, _encoding, settings);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _pick() async {
    final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['srt', 'SRT', 'ssa', 'ass']);
    if (result.isEmpty) return;
    final path = result.first.path;
    if (path == null) return;
    setState(() => _subPath = path);
    await _reload();
  }

  Future<void> _merge() async {
    if (_merging || _entries.isEmpty) return;
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _merging = true);
    final ok = await SubtitleMergeService.merge(
      videoPath: widget.path,
      videoName: widget.name,
      entries: _entries,
      offset: Duration(milliseconds: (_offsetSec * 1000).round()),
      burnIn: _burn,
      lang: _langs[_langIdx],
    );
    if (!mounted) return;
    setState(() => _merging = false);
    messenger.showSnackBar(
        SnackBar(content: Text(ok ? s.mergeDone : s.mergeFailed)));
  }

  Widget _card(ColorScheme cs, {required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: child,
    );
  }

  Widget _iconBox(IconData icon, Color bg, Color fg) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Icon(icon, size: 23, color: fg),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final subName = _subPath?.split('/').last;
    final canMerge = _entries.isNotEmpty && !_merging;

    return PopScope(
      canPop: !_merging,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                ExpressiveHeader(title: s.menuMergeSubs),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      // الفيديو
                      _card(
                        cs,
                        child: Row(children: [
                          _iconBox(Symbols.movie_rounded,
                              cs.tertiaryContainer, cs.onTertiaryContainer),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(widget.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // الترجمة
                      _card(
                        cs,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              _iconBox(Symbols.subtitles_rounded,
                                  cs.primaryContainer, cs.onPrimaryContainer),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(subName ?? s.noSubtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: cs.onSurface, fontSize: 14.5)),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: _merging ? null : _pick,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(s.pickSubtitle),
                              ),
                            ]),
                            if (_subPath != null) ...[
                              const SizedBox(height: 14),
                              Row(children: [
                                Text(s.encodingLabel,
                                    style: TextStyle(
                                        color: cs.onSurfaceVariant,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      borderRadius: BorderRadius.circular(20),
                                      dropdownColor: cs.surfaceContainerHigh,
                                      style: TextStyle(
                                          color: cs.onSecondaryContainer,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14),
                                      value: SubtitleEncodings.supportedNames
                                              .contains(_encoding)
                                          ? _encoding
                                          : 'UTF-8',
                                      items: [
                                        for (final e
                                            in SubtitleEncodings.supportedNames)
                                          DropdownMenuItem(
                                              value: e,
                                              child: Text(e,
                                                  style: TextStyle(
                                                      color: cs.onSurface))),
                                      ],
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setState(() => _encoding = v);
                                        _reload();
                                      },
                                    ),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 12),
                              if (_loading)
                                const ClipRRect(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(8)),
                                  child: LinearProgressIndicator(minHeight: 6),
                                )
                              else if (_entries.isEmpty)
                                Text(s.previewEmpty,
                                    style: tt.bodySmall
                                        ?.copyWith(color: cs.error))
                              else
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final e in _entries.take(3))
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 2),
                                          child: Text(
                                              e.text.replaceAll('\n', ' '),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: tt.bodyMedium),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // التأخير
                      _card(
                        cs,
                        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                        child: Row(children: [
                          _iconBox(Symbols.timer_rounded,
                              cs.secondaryContainer, cs.onSecondaryContainer),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(s.delayLabel,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Symbols.remove_rounded),
                            onPressed: () => setState(() => _offsetSec -= 0.5),
                          ),
                          SizedBox(
                            width: 68,
                            child: Text(
                              '${_offsetSec >= 0 ? '+' : ''}${_offsetSec.toStringAsFixed(1)}s',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: cs.primary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Symbols.add_rounded),
                            onPressed: () => setState(() => _offsetSec += 0.5),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // النمط واللغة
                      _card(
                        cs,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                    value: false, label: Text(s.modeSoft)),
                                ButtonSegment(
                                    value: true, label: Text(s.modeBurn)),
                              ],
                              selected: {_burn},
                              onSelectionChanged: (v) =>
                                  setState(() => _burn = v.first),
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(start: 4),
                              child: Text(_burn ? s.modeBurnHint : s.modeSoftHint,
                                  style: tt.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant)),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeInOut,
                              alignment: Alignment.topCenter,
                              child: _burn
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Row(children: [
                                        Text(s.langLabel,
                                            style: TextStyle(
                                                color: cs.onSurfaceVariant,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: SegmentedButton<int>(
                                            showSelectedIcon: false,
                                            segments: [
                                              ButtonSegment(
                                                  value: 0,
                                                  label: Text(s.langAr)),
                                              const ButtonSegment(
                                                  value: 1,
                                                  label: Text('English')),
                                              const ButtonSegment(
                                                  value: 2,
                                                  label: Text('Français')),
                                            ],
                                            selected: {_langIdx},
                                            onSelectionChanged: (v) => setState(
                                                () => _langIdx = v.first),
                                          ),
                                        ),
                                      ]),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: canMerge ? _merge : null,
                        icon: const Icon(Symbols.merge_type_rounded),
                        label: Text(s.mergeAction),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 15.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_merging)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Material(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 160,
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.all(Radius.circular(8)),
                                child: LinearProgressIndicator(minHeight: 6),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(s.clipExporting,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────── subtitle batch merge screen ─────────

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

// ───────── subtitle editor screen ─────────

final _arabic = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]');

TextDirection _textDirection(String text, BuildContext context) =>
    _arabic.hasMatch(text) ? TextDirection.rtl : Directionality.of(context);

String _bidiText(String text) {
  const mark = '\u200F';
  return text.split('\n').map((line) {
    final clean = line.replaceAll(mark, '');
    return clean.trim().isNotEmpty && _arabic.hasMatch(clean)
        ? '$mark$clean$mark'
        : clean;
  }).join('\n');
}

class SubtitleEditorScreen extends StatefulWidget {
  final String filePath;
  final String fileName;
  final String? videoPath;

  const SubtitleEditorScreen({
    super.key,
    required this.filePath,
    required this.fileName,
    this.videoPath,
  });

  @override
  State<SubtitleEditorScreen> createState() => _SubtitleEditorScreenState();
}

class _SubtitleEditorScreenState extends State<SubtitleEditorScreen> {
  List<SubtitleEntry> _entries = [];
  final _undoStack = <List<SubtitleEntry>>[];
  final _redoStack = <List<SubtitleEntry>>[];
  final _listController = ScrollController();
  final _timelineController = ScrollController();
  final _subscriptions = <StreamSubscription<dynamic>>[];

  int? _selectedIndex;
  int? _typingIndex;
  bool _dirty = false;
  bool _loading = true;
  bool _saving = false;
  bool _leaving = false;
  bool _videoError = false;
  String? _videoErrorMessage;
  String? _loadError;
  Player? _player;
  VideoController? _videoController;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  double _pixelsPerSecond = 16;

  // A gesture keeps the original line index fixed until drag end.
  int? _draggedIndex;
  String? _dragMode;
  Duration? _dragStart;
  Duration? _dragEnd;
  double _dragDistance = 0;
  bool _dragChanged = false;

  bool get _isModified => _dirty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _player?.dispose();
    _listController.dispose();
    _timelineController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final entries = await SubtitleMergeService.parse(
        widget.filePath,
        'UTF-8',
        SubtitleSettings(),
      );
      if (!mounted) return;
      setState(() {
        _entries = _sorted(entries);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = '$e';
        _loading = false;
      });
      return;
    }
    await _loadVideo();
  }

  Future<void> _loadVideo() async {
    File? file;
    if (widget.videoPath != null && await File(widget.videoPath!).exists()) {
      file = File(widget.videoPath!);
    } else {
      final dir = File(widget.filePath).parent;
      final name = widget.fileName.replaceFirst(RegExp(r'\.[^.]+$'), '');
      for (final ext in [
        'mp4',
        'mkv',
        'avi',
        'webm',
        'mov',
        'ts',
        'm4v',
        '3gp',
      ]) {
        final candidate = File('${dir.path}/$name.$ext');
        if (await candidate.exists()) {
          file = candidate;
          break;
        }
      }
    }
    if (!mounted || file == null) return;
    final player = Player();
    final controller = VideoController(player);
    setState(() {
      _player = player;
      _videoController = controller;
    });
    _subscriptions.add(player.stream.position.listen((p) {
      if (mounted && p != _position) setState(() => _position = p);
    }));
    _subscriptions.add(player.stream.duration.listen((d) {
      if (!mounted) return;
      setState(() {
        _duration = d;
        if (d > Duration.zero) _videoError = false;
      });
    }));
    _subscriptions.add(player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    }));
    _subscriptions.add(player.stream.error.listen((message) {
      if (mounted) setState(() => _videoErrorMessage = message);
    }));
    try {
      await player.open(Media(file.path), play: false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _videoError = true;
          _videoErrorMessage = '$e';
        });
      }
      return;
    }
    for (var i = 0; i < 32 && mounted; i++) {
      if (_duration > Duration.zero || player.state.duration > Duration.zero) {
        return;
      }
      await Future.delayed(const Duration(milliseconds: 250));
    }
    if (mounted &&
        _duration == Duration.zero &&
        player.state.duration == Duration.zero) {
      setState(() => _videoError = true);
    }
  }

  List<SubtitleEntry> _sorted(Iterable<SubtitleEntry> source) =>
      source.toList()..sort((a, b) => a.start.compareTo(b.start));

  List<SubtitleEntry> _snapshot() => _entries
      .map((e) => SubtitleEntry(start: e.start, end: e.end, text: e.text))
      .toList();

  void _checkpoint() {
    _undoStack.add(_snapshot());
    if (_undoStack.length > 50) _undoStack.removeAt(0);
    _redoStack.clear();
    _dirty = true;
  }

  void _finishTyping() => _typingIndex = null;

  void _undo() {
    if (_undoStack.isEmpty) return;
    HapticFeedback.selectionClick();
    _finishTyping();
    setState(() {
      _redoStack.add(_snapshot());
      _entries = _undoStack.removeLast();
      _selectedIndex = null;
      _dirty = true;
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    HapticFeedback.selectionClick();
    _finishTyping();
    setState(() {
      _undoStack.add(_snapshot());
      _entries = _redoStack.removeLast();
      _selectedIndex = null;
      _dirty = true;
    });
  }

  void _replaceEntry(int index, SubtitleEntry value, {bool typing = false}) {
    if (index < 0 || index >= _entries.length) return;
    final old = _entries[index];
    if (old.text == value.text &&
        old.start == value.start &&
        old.end == value.end) return;
    if (!typing || _typingIndex != index) {
      _checkpoint();
    }
    _typingIndex = typing ? index : null;
    setState(() {
      _entries[index] = value;
      _dirty = true;
    });
  }

  void _select(int index, {bool seek = true}) {
    HapticFeedback.selectionClick();
    _finishTyping();
    setState(() => _selectedIndex = index);
    if (seek) _seek(_entries[index].start);
  }

  void _seek(Duration value) {
    final end = _duration > Duration.zero ? _duration : value;
    final target = value < Duration.zero
        ? Duration.zero
        : (value > end ? end : value);
    _player?.seek(target);
    if (mounted) setState(() => _position = target);
  }

  void _togglePlay() {
    final player = _player;
    if (player == null) return;
    HapticFeedback.lightImpact();
    if (_playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  void _delete(int index) {
    HapticFeedback.mediumImpact();
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries.removeAt(index);
      _selectedIndex = null;
    });
  }

  void _split(int index) {
    final e = _entries[index];
    final half = e.start +
        Duration(milliseconds: (e.end - e.start).inMilliseconds ~/ 2);
    if (half <= e.start || half >= e.end) return;
    HapticFeedback.selectionClick();
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries[index] = SubtitleEntry(start: e.start, end: half, text: e.text);
      _entries.insert(
        index + 1,
        SubtitleEntry(start: half, end: e.end, text: e.text),
      );
    });
  }

  void _merge(int index) {
    if (index >= _entries.length - 1) return;
    final a = _entries[index], b = _entries[index + 1];
    HapticFeedback.selectionClick();
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries[index] = SubtitleEntry(
        start: a.start < b.start ? a.start : b.start,
        end: a.end > b.end ? a.end : b.end,
        text: '${a.text}\n${b.text}',
      );
      _entries.removeAt(index + 1);
    });
  }

  void _add() {
    HapticFeedback.lightImpact();
    _finishTyping();
    _checkpoint();
    final newEntry = SubtitleEntry(
      start: _position,
      end: _position + const Duration(seconds: 2),
      text: 'New line',
    );
    setState(() {
      _entries.add(newEntry);
      _entries = _sorted(_entries);
      _selectedIndex = _entries.indexOf(newEntry);
    });
    _scrollToSelected();
  }

  void _scrollToSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listController.hasClients || _selectedIndex == null) return;
      final target = (_selectedIndex! * 92.0)
          .clamp(0.0, _listController.position.maxScrollExtent);
      _listController.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _shiftDialog() async {
    final ctrl = TextEditingController(text: '100');
    final ms = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Shift all lines'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: const InputDecoration(
            labelText: 'Milliseconds',
            helperText: 'Positive = later, negative = earlier',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || ms == null || ms == 0 || _entries.isEmpty) return;
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries = _entries.map((e) {
        final start = e.start + Duration(milliseconds: ms);
        final end = e.end + Duration(milliseconds: ms);
        final safeStart = start < Duration.zero ? Duration.zero : start;
        final safeEnd = end <= safeStart
            ? safeStart + const Duration(milliseconds: 100)
            : end;
        return SubtitleEntry(start: safeStart, end: safeEnd, text: e.text);
      }).toList();
      _dirty = true;
    });
  }

  Future<void> _searchDialog() async {
    final find = TextEditingController();
    final replace = TextEditingController();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Search & replace'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: find,
              decoration: const InputDecoration(labelText: 'Find'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: replace,
              decoration: const InputDecoration(labelText: 'Replace with'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, [find.text, replace.text]),
            child: const Text('Replace all'),
          ),
        ],
      ),
    );
    find.dispose();
    replace.dispose();
    if (!mounted || result == null || result[0].isEmpty) return;
    if (!_entries.any((e) => e.text.contains(result[0]))) return;
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries = _entries
          .map((e) => SubtitleEntry(
                start: e.start,
                end: e.end,
                text: e.text.replaceAll(result[0], result[1]),
              ))
          .toList();
    });
  }

  String _fixLeadingPunctuation(String text) => text.split('\n').map((line) {
        final match = RegExp(r'^([.?!,;،؛…]+)\s*(.+)$').firstMatch(line.trim());
        if (match == null || !_arabic.hasMatch(match.group(2)!)) return line;
        return '${match.group(2)}${match.group(1)}';
      }).join('\n');

  void _autoFix() {
    if (_entries.isEmpty) return;
    final sorted = _sorted(_entries);
    final cleaned = <SubtitleEntry>[];
    for (var i = 0; i < sorted.length; i++) {
      final e = sorted[i];
      var text = _fixLeadingPunctuation(e.text.trim());
      if (text.isEmpty) continue;
      var end = e.end;
      if (i + 1 < sorted.length &&
          end > sorted[i + 1].start &&
          sorted[i + 1].start > e.start) {
        end = sorted[i + 1].start;
      }
      if (end <= e.start) end = e.start + const Duration(milliseconds: 100);
      cleaned.add(SubtitleEntry(start: e.start, end: end, text: text));
    }
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries = cleaned;
      _selectedIndex = null;
    });
    _notice('Timing checked; leading Arabic punctuation adjusted.');
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _assTime(Duration d) {
    final ms = math.max(0, d.inMilliseconds);
    final h = ms ~/ 3600000;
    final m = ms ~/ 60000 % 60;
    final s = ms ~/ 1000 % 60;
    final cs = ms % 1000 ~/ 10;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
  }

  String _toAss() {
    final out = StringBuffer()
      ..writeln('[Script Info]')
      ..writeln('ScriptType: v4.00+')
      ..writeln('PlayResX: 384')
      ..writeln('PlayResY: 288')
      ..writeln()
      ..writeln('[V4+ Styles]')
      ..writeln(
          'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding')
      ..writeln(
          'Style: Default,Arial,20,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1')
      ..writeln()
      ..writeln('[Events]')
      ..writeln(
          'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text');
    for (final e in _sorted(_entries)) {
      final text = e.text
          .replaceAll('\\', r'\\')
          .replaceAll('{', r'\{')
          .replaceAll('}', r'\}')
          .replaceAll('\n', r'\N');
      out.writeln(
          'Dialogue: 0,${_assTime(e.start)},${_assTime(e.end)},Default,,0,0,0,,$text');
    }
    return out.toString();
  }

  Future<bool> _save({String extension = 'srt'}) async {
    if (_saving) return false;
    _finishTyping();
    final invalid = _entries
        .where((e) => e.start < Duration.zero || e.end <= e.start)
        .length;
    if (invalid > 0) {
      _notice('$invalid lines have invalid timing. Fix them before saving.');
      return false;
    }
    setState(() => _saving = true);
    try {
      final original = File(widget.filePath);
      final newPath =
          widget.filePath.replaceFirst(RegExp(r'\.[^.]+$'), '.$extension');
      final target = File(newPath);
      final content = extension == 'srt'
          ? SubtitleMergeService.toSrt(_sorted(_entries), Duration.zero)
          : _toAss();
      if (await target.exists()) {
        await target.copy('$newPath.bak');
      }
      final temp = File('$newPath.tmp');
      await temp.writeAsString(content, flush: true);
      try {
        await temp.rename(newPath);
      } on FileSystemException {
        await target.writeAsString(content, flush: true);
        if (await temp.exists()) await temp.delete();
      }
      if (!mounted) return true;
      setState(() {
        if (newPath == original.path) _dirty = false;
      });
      HapticFeedback.mediumImpact();
      _notice('Saved: ${target.uri.pathSegments.last}');
      return true;
    } catch (e) {
      _notice('Save failed: $e');
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmExit() async {
    if (_leaving) return;
    if (_dirty) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Unsaved changes'),
          content: const Text('Save your subtitles before leaving?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (!mounted || choice == null || choice == 'cancel') return;
      if (choice == 'save' && !await _save()) return;
    }
    if (!mounted) return;
    _leaving = true;
    Navigator.of(context).pop();
  }

  void _more() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.save_alt_rounded),
              title: const Text('Export SRT'),
              onTap: () {
                Navigator.pop(ctx);
                _save(extension: 'srt');
              },
            ),
            ListTile(
              leading: const Icon(Icons.subtitles_rounded),
              title: const Text('Export ASS'),
              onTap: () {
                Navigator.pop(ctx);
                _save(extension: 'ass');
              },
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final ms = math.max(0, d.inMilliseconds);
    final h = ms ~/ 3600000;
    final m = ms ~/ 60000 % 60;
    final s = ms ~/ 1000 % 60;
    final cs = ms % 1000 ~/ 10;
    return '${h > 0 ? '$h:' : ''}${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
  }

  bool _overlap(int i) {
    if (i < 0 || i >= _entries.length) return false;
    final entry = _entries[i];
    return (i > 0 && _entries[i - 1].end > entry.start) ||
        (i < _entries.length - 1 && entry.end > _entries[i + 1].start);
  }

  @override
  Widget build(BuildContext context) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: Theme.of(context).colorScheme.primary,
      brightness: Brightness.dark,
    );

    return PopScope(
      canPop: _leaving || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Theme(
        data: Theme.of(context).copyWith(
          colorScheme: baseScheme,
          scaffoldBackgroundColor: baseScheme.surfaceContainerLowest,
        ),
        child: Builder(
          builder: (ctx) {
            final cs = Theme.of(ctx).colorScheme;
            return Scaffold(
              backgroundColor: cs.surfaceContainerLowest,
              appBar: ExpressiveAppBar(
                title: widget.fileName,
                subtitle:
                    '${_entries.length} lines${_isModified ? " • Unsaved Changes" : ""}',
                actions: [
                  ActionCapsule(items: [
                    ActionCapsuleItem(
                      Symbols.undo_rounded,
                      'Undo',
                      _undoStack.isNotEmpty ? _undo : null,
                    ),
                    ActionCapsuleItem(
                      Symbols.redo_rounded,
                      'Redo',
                      _redoStack.isNotEmpty ? _redo : null,
                    ),
                    ActionCapsuleItem(
                      Symbols.save_rounded,
                      _saving ? 'Saving' : 'Save',
                      (_isModified && !_saving)
                          ? () => _save(extension: 'srt')
                          : null,
                      color: _isModified ? const Color(0xFF34C759) : null,
                    ),
                  ]),
                ],
              ),
              body: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Unable to open subtitle file:\n$_loadError',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : Stack(
                          children: [
                            Column(
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 8, 12, 6),
                                  child: _buildVideoCard(cs),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 2, 12, 8),
                                  child: _buildTimelineCard(cs),
                                ),
                                Expanded(child: _buildList(cs)),
                              ],
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _expressiveFloatingBar(cs),
                            ),
                          ],
                        ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildVideoCard(ColorScheme cs) {
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: _videoController == null || _videoError
          ? Container(
              height: 152,
              alignment: Alignment.center,
              color: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _videoError ? 'Unable to play video' : 'Video not found',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  if (_videoError && _videoErrorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _videoErrorMessage!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            )
          : Builder(
              builder: (context) {
                String overlay = '';
                for (final e in _entries) {
                  if (_position >= e.start && _position < e.end) {
                    overlay = e.text;
                    break;
                  }
                }
                final maxMs = math.max(1, _duration.inMilliseconds).toDouble();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 196,
                      width: double.infinity,
                      child: ColoredBox(
                        color: Colors.black,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Video(
                                controller: _videoController!,
                                controls: NoVideoControls,
                              ),
                            ),
                            if (overlay.isNotEmpty)
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 14,
                                child: IgnorePointer(
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.72),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        _bidiText(overlay),
                                        textDirection:
                                            _textDirection(overlay, context),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: IconButton.filledTonal(
                                  key: ValueKey(_playing),
                                  onPressed: _togglePlay,
                                  icon: Icon(
                                    _playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Row(
                        children: [
                          Text(
                            '${_fmt(_position)} / ${_fmt(_duration)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: _position.inMilliseconds
                                  .toDouble()
                                  .clamp(0.0, maxMs),
                              max: maxMs,
                              onChanged: _duration == Duration.zero
                                  ? null
                                  : (v) =>
                                      _seek(Duration(milliseconds: v.round())),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  void _startTimelineDrag(int index, String mode) {
    if (index < 0 || index >= _entries.length) return;
    HapticFeedback.lightImpact();
    _finishTyping();
    final e = _entries[index];
    _draggedIndex = index;
    _dragMode = mode;
    _dragStart = e.start;
    _dragEnd = e.end;
    _dragDistance = 0;
    _dragChanged = false;
    setState(() => _selectedIndex = index);
  }

  void _updateTimelineDrag(DragUpdateDetails details) {
    final index = _draggedIndex;
    if (index == null || _dragStart == null || _dragEnd == null) return;
    _dragDistance += details.delta.dx;
    final deltaMs = (_dragDistance / _pixelsPerSecond * 1000).round();
    final delta = Duration(milliseconds: deltaMs);
    const minimum = Duration(milliseconds: 100);
    Duration start = _dragStart!;
    Duration end = _dragEnd!;

    switch (_dragMode) {
      case 'move':
        final safeDelta = start + delta < Duration.zero ? -start : delta;
        start += safeDelta;
        end += safeDelta;
        break;
      case 'start':
        start += delta;
        if (start < Duration.zero) start = Duration.zero;
        if (start >= end - minimum) start = end - minimum;
        break;
      case 'end':
        end += delta;
        if (end <= start + minimum) end = start + minimum;
        break;
    }
    final old = _entries[index];
    if (start == old.start && end == old.end) return;
    if (!_dragChanged) {
      _checkpoint();
      _dragChanged = true;
    }
    setState(() {
      _entries[index] = SubtitleEntry(start: start, end: end, text: old.text);
      _dirty = true;
    });
  }

  void _endTimelineDrag() {
    final index = _draggedIndex;
    if (index != null && _dragChanged && index < _entries.length) {
      final moved = _entries[index];
      setState(() {
        _entries = _sorted(_entries);
        _selectedIndex = _entries.indexOf(moved);
      });
    }
    _draggedIndex = null;
    _dragMode = null;
    _dragStart = null;
    _dragEnd = null;
    _dragDistance = 0;
    _dragChanged = false;
  }

  Widget _timelineDragHandle(
    int index,
    String mode,
    Alignment alignment,
    ColorScheme cs,
  ) {
    return Align(
      alignment: alignment,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _startTimelineDrag(index, mode),
        onHorizontalDragUpdate: _updateTimelineDrag,
        onHorizontalDragEnd: (_) => _endTimelineDrag(),
        onHorizontalDragCancel: _endTimelineDrag,
        child: Container(
          width: 14,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cs.onPrimary,
            borderRadius: BorderRadius.circular(7),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 4,
              ),
            ],
          ),
          child: Container(
            width: 2.5,
            height: 16,
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineCard(ColorScheme cs) {
    final maxEndMs = _entries.isEmpty
        ? 10000
        : _entries.map((e) => e.end.inMilliseconds).reduce(math.max);
    final totalMs = math.max<int>(_duration.inMilliseconds, maxEndMs);
    final width =
        math.max<double>(320.0, totalMs / 1000 * _pixelsPerSecond + 72);

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Interactive Timeline',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_pixelsPerSecond.round()} px/s',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
              ),
              const Spacer(),
              IconButton.filledTonal(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom out',
                icon: const Icon(Icons.remove_rounded, size: 18),
                onPressed: () => setState(
                  () => _pixelsPerSecond =
                      math.max(4, _pixelsPerSecond / 1.5),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                visualDensity: VisualDensity.compact,
                tooltip: 'Zoom in',
                icon: const Icon(Icons.add_rounded, size: 18),
                onPressed: () => setState(
                  () => _pixelsPerSecond =
                      math.min(80, _pixelsPerSecond * 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 82,
            child: SingleChildScrollView(
              controller: _timelineController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: Stack(
                  children: [
                    ...List.generate(totalMs ~/ 10000 + 1, (i) {
                      final second = i * 10;
                      return Positioned(
                        left: 12 + second * _pixelsPerSecond,
                        bottom: 0,
                        child: Column(
                          children: [
                            Container(
                              width: 1,
                              height: 10,
                              color: cs.outlineVariant,
                            ),
                            Text(
                              '${second}s',
                              style: TextStyle(
                                fontSize: 10,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    ..._entries.asMap().entries.map((item) {
                      final i = item.key;
                      final e = item.value;
                      final left =
                          12 + e.start.inMilliseconds / 1000 * _pixelsPerSecond;
                      final exactWidth = (e.end - e.start).inMilliseconds /
                          1000 *
                          _pixelsPerSecond;
                      final blockWidth = math.max(48.0, exactWidth);
                      final selected = _selectedIndex == i;
                      final overlapping = _overlap(i);
                      return Positioned(
                        left: left,
                        top: 12,
                        width: blockWidth,
                        height: 40,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  _select(i);
                                  _scrollToSelected();
                                },
                                onHorizontalDragStart: (_) =>
                                    _startTimelineDrag(i, 'move'),
                                onHorizontalDragUpdate: _updateTimelineDrag,
                                onHorizontalDragEnd: (_) => _endTimelineDrag(),
                                onHorizontalDragCancel: _endTimelineDrag,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  alignment: Alignment.center,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? cs.primary
                                        : overlapping
                                            ? cs.errorContainer
                                            : cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? cs.onPrimary.withValues(alpha: 0.7)
                                          : overlapping
                                              ? cs.error
                                              : cs.primary
                                                  .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    '#${i + 1}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: selected
                                          ? cs.onPrimary
                                          : overlapping
                                              ? cs.onErrorContainer
                                              : cs.onPrimaryContainer,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (selected) ...[
                              _timelineDragHandle(
                                i,
                                'start',
                                Alignment.centerLeft,
                                cs,
                              ),
                              _timelineDragHandle(
                                i,
                                'end',
                                Alignment.centerRight,
                                cs,
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                    Positioned(
                      left: 12 +
                          _position.inMilliseconds / 1000 * _pixelsPerSecond,
                      top: 0,
                      bottom: 16,
                      child: IgnorePointer(
                        child: Column(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: cs.tertiary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Expanded(
                              child: Container(
                                width: 2,
                                color: cs.tertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(ColorScheme cs) => ListView.separated(
        controller: _listController,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 108),
        itemCount: _entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final e = _entries[index];
          final selected = _selectedIndex == index;
          final current = _position >= e.start && _position < e.end;
          final direction = _textDirection(e.text, context);
          final overlapping = _overlap(index);

          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: selected
                  ? cs.surfaceContainerHigh
                  : current
                      ? cs.primaryContainer.withValues(alpha: 0.25)
                      : cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(selected ? 24 : 20),
              border: Border.all(
                color: selected
                    ? cs.primary.withValues(alpha: 0.65)
                    : overlapping
                        ? cs.error.withValues(alpha: 0.5)
                        : cs.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              children: [
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(selected ? 24 : 20),
                  ),
                  leading: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: selected
                          ? cs.primaryContainer
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '#${index + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  title: Text(
                    _bidiText(e.text),
                    textDirection: direction,
                    textAlign: direction == TextDirection.rtl
                        ? TextAlign.right
                        : TextAlign.left,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${_fmt(e.start)}  →  ${_fmt(e.end)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: cs.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  trailing: overlapping
                      ? Icon(Icons.warning_amber_rounded, color: cs.error)
                      : null,
                  onTap: () => _select(index),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: selected
                      ? _SubtitleEditPanel(
                          key: ValueKey(index),
                          entry: e,
                          currentPos: _position,
                          onTextChanged: (value) =>
                              _replaceEntry(index, value, typing: true),
                          onTimingChanged: (value) =>
                              _replaceEntry(index, value),
                          onTextEditingFinished: _finishTyping,
                          onDelete: () => _delete(index),
                          onMerge: () => _merge(index),
                          onSplit: () => _split(index),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        },
      );

  Widget _expressiveFloatingBar(ColorScheme cs) {
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + viewInsetsBottom),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Material(
                color: cs.surfaceContainerHigh,
                elevation: 6,
                shadowColor: Colors.black54,
                borderRadius: BorderRadius.circular(32),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _toolbarButton(
                        cs,
                        Icons.swap_vert_rounded,
                        'Shift',
                        _shiftDialog,
                      ),
                      _toolbarButton(
                        cs,
                        Icons.search_rounded,
                        'Replace',
                        _searchDialog,
                      ),
                      _toolbarButton(
                        cs,
                        Icons.auto_fix_high_rounded,
                        'Auto Fix',
                        _autoFix,
                      ),
                      _toolbarButton(
                        cs,
                        Icons.more_horiz_rounded,
                        'More',
                        _more,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FloatingActionButton(
              heroTag: 'sr_subtitle_add_cue',
              onPressed: _add,
              backgroundColor: cs.primaryContainer,
              foregroundColor: cs.onPrimaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbarButton(
    ColorScheme cs,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: cs.onSurfaceVariant),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubtitleEditPanel extends StatefulWidget {
  final SubtitleEntry entry;
  final Duration currentPos;
  final ValueChanged<SubtitleEntry> onTextChanged;
  final ValueChanged<SubtitleEntry> onTimingChanged;
  final VoidCallback onTextEditingFinished;
  final VoidCallback onDelete;
  final VoidCallback onMerge;
  final VoidCallback onSplit;

  const _SubtitleEditPanel({
    super.key,
    required this.entry,
    required this.currentPos,
    required this.onTextChanged,
    required this.onTimingChanged,
    required this.onTextEditingFinished,
    required this.onDelete,
    required this.onMerge,
    required this.onSplit,
  });

  @override
  State<_SubtitleEditPanel> createState() => _SubtitleEditPanelState();
}

class _SubtitleEditPanelState extends State<_SubtitleEditPanel> {
  late final TextEditingController _textController;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.entry.text);
    _focus = FocusNode()
      ..addListener(() {
        if (!_focus.hasFocus) widget.onTextEditingFinished();
      });
  }

  @override
  void didUpdateWidget(covariant _SubtitleEditPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entry.text != _textController.text) {
      final previous = _textController.selection;
      _textController.value = TextEditingValue(
        text: widget.entry.text,
        selection: TextSelection.collapsed(
          offset: previous.baseOffset.clamp(0, widget.entry.text.length).toInt(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _setTimes(Duration start, Duration end) {
    HapticFeedback.selectionClick();
    if (start < Duration.zero) start = Duration.zero;
    if (end <= start) end = start + const Duration(milliseconds: 100);
    widget.onTimingChanged(
      SubtitleEntry(start: start, end: end, text: _textController.text),
    );
  }

  void _adjust(bool start, int delta) {
    final amount = Duration(milliseconds: delta);
    if (start) {
      var newStart = widget.entry.start + amount;
      if (newStart < Duration.zero) newStart = Duration.zero;
      if (newStart >= widget.entry.end) {
        newStart = widget.entry.end - const Duration(milliseconds: 100);
      }
      _setTimes(newStart, widget.entry.end);
    } else {
      _setTimes(widget.entry.start, widget.entry.end + amount);
    }
  }

  void _setNow(bool start) {
    if (start) {
      if (widget.currentPos >= widget.entry.end) {
        _setTimes(
          widget.currentPos,
          widget.currentPos + const Duration(seconds: 1),
        );
      } else {
        _setTimes(widget.currentPos, widget.entry.end);
      }
    } else {
      if (widget.currentPos <= widget.entry.start) {
        final newStart = widget.currentPos > const Duration(seconds: 1)
            ? widget.currentPos - const Duration(seconds: 1)
            : Duration.zero;
        _setTimes(
          newStart,
          widget.currentPos > newStart
              ? widget.currentPos
              : newStart + const Duration(milliseconds: 100),
        );
      } else {
        _setTimes(widget.entry.start, widget.currentPos);
      }
    }
  }

  String _fmt(Duration d) {
    final ms = math.max(0, d.inMilliseconds);
    return '${(ms ~/ 60000).toString().padLeft(2, '0')}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}.${(ms % 1000 ~/ 10).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final direction = _textDirection(_textController.text, context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _textController,
            focusNode: _focus,
            maxLines: 3,
            textDirection: direction,
            textAlign:
                direction == TextDirection.rtl ? TextAlign.right : TextAlign.left,
            onChanged: (text) {
              setState(() {});
              widget.onTextChanged(
                SubtitleEntry(
                  start: widget.entry.start,
                  end: widget.entry.end,
                  text: text,
                ),
              );
            },
            decoration: InputDecoration(
              labelText: 'Subtitle text',
              counterText: '${_textController.text.length} chars',
            ),
          ),
          const SizedBox(height: 10),
          _timeChipRow(cs, 'Start', widget.entry.start, true),
          const SizedBox(height: 6),
          _timeChipRow(cs, 'End', widget.entry.end, false),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                onPressed: widget.onDelete,
                style: FilledButton.styleFrom(
                  backgroundColor: cs.errorContainer,
                  foregroundColor: cs.onErrorContainer,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete'),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onSplit,
                icon: const Icon(Icons.call_split_rounded, size: 18),
                label: const Text('Split'),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onMerge,
                icon: const Icon(Icons.merge_type_rounded, size: 18),
                label: const Text('Merge Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeChipRow(
    ColorScheme cs,
    String label,
    Duration value,
    bool start,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$label: ',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              Text(
                _fmt(value),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _miniStep(cs, '-0.1s', () => _adjust(start, -100)),
              const SizedBox(width: 4),
              _miniStep(cs, '+0.1s', () => _adjust(start, 100)),
              const SizedBox(width: 4),
              _miniStep(cs, 'Set Now', () => _setNow(start), filled: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStep(
    ColorScheme cs,
    String label,
    VoidCallback onTap, {
    bool filled = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? cs.primaryContainer : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: filled ? cs.onPrimaryContainer : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

// ───────── subtitle studio screen ─────────

enum _Phase { edit, running, done }
enum _JobState { waiting, running, ok, failed, cancelled }

class _Job {
  final VideoItem video;
  final List<StudioTrack> tracks = [];
  bool expanded = false;
  _JobState state = _JobState.waiting;
  double progress = 0;
  String? error;
  String? savedPath;
  int outBytes = 0;
  bool containerChanged = false;
  _Job(this.video);
}

class SubtitleStudioScreen extends StatefulWidget {
  final List<VideoItem> videos;
  final Map<String, String>? prematchedSubtitles;

  const SubtitleStudioScreen({
    super.key,
    required this.videos,
    this.prematchedSubtitles,
  });

  @override
  State<SubtitleStudioScreen> createState() => _SubtitleStudioScreenState();
}

class _SubtitleStudioScreenState extends State<SubtitleStudioScreen> {
  late List<_Job> _jobs;
  final StudioOptions _opt = StudioOptions();
  final TextEditingController _nameCtrl = TextEditingController();
  _Phase _phase = _Phase.edit;
  int? _free;
  bool _cancelling = false;
  bool _matching = false;
  final Stopwatch _clock = Stopwatch();
  Timer? _ticker;

  bool get _batch => widget.videos.length > 1;

  @override
  void initState() {
    super.initState();
    _jobs = [for (final v in widget.videos) _Job(v)];
    if (_jobs.isNotEmpty) _jobs.first.expanded = true;
    _nameCtrl.text =
        _batch ? '{name}_sub' : '${_base(widget.videos.first.name)}_sub';
    _loadPrefs();
    SubtitleStudioService.freeBytes().then((v) {
      if (mounted) setState(() => _free = v);
    });
    _autoAttach();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _nameCtrl.dispose();
    super.dispose();
  }

  static String _base(String name) => name.replaceAll(RegExp(r'\.[^.]+$'), '');

  String _fmtSize(int b) {
    if (b >= 1 << 30) return '${(b / (1 << 30)).toStringAsFixed(1)} GB';
    if (b >= 1 << 20) return '${(b / (1 << 20)).toStringAsFixed(0)} MB';
    return '${(b / 1024).toStringAsFixed(0)} KB';
  }

  String _fmtDur(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  String _langName(String code) => StudioStrings.languages[code] ?? code;

  SettingsProvider get _settings => context.read<SettingsProvider>();

  String? _episodeKey(String fileName) {
    final num = SmartRenameService.extractEpisodeNumber(fileName);
    return num != null ? 'EP$num' : null;
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _opt.burn = p.getBool('studio_burn') ?? false;
      _opt.container = p.getString('studio_container') ?? 'mkv';
      _opt.keepOriginalSubs = p.getBool('studio_keepOrig') ?? true;
      _opt.quality = p.getInt('studio_quality') ?? 1;
      _opt.x264 = p.getBool('studio_x264') ?? true;
      final st = _opt.style;
      st.fontSize = p.getDouble('studio_fontSize') ?? 22;
      st.colorValue = p.getInt('studio_color') ?? 0xFFFFFFFF;
      st.outline = p.getDouble('studio_outline') ?? 2;
      st.shadow = p.getBool('studio_shadow') ?? false;
      st.box = p.getBool('studio_box') ?? false;
      st.boxOpacity = p.getDouble('studio_boxOpacity') ?? 0.6;
      st.top = p.getBool('studio_top') ?? false;
      st.marginV = p.getDouble('studio_margin') ?? 24;
      st.arabicFont = p.getBool('studio_arabicFont') ?? true;
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    final st = _opt.style;
    await p.setBool('studio_burn', _opt.burn);
    await p.setString('studio_container', _opt.container);
    await p.setBool('studio_keepOrig', _opt.keepOriginalSubs);
    await p.setInt('studio_quality', _opt.quality);
    await p.setBool('studio_x264', _opt.x264);
    await p.setDouble('studio_fontSize', st.fontSize);
    await p.setInt('studio_color', st.colorValue);
    await p.setDouble('studio_outline', st.outline);
    await p.setBool('studio_shadow', st.shadow);
    await p.setBool('studio_box', st.box);
    await p.setDouble('studio_boxOpacity', st.boxOpacity);
    await p.setBool('studio_top', st.top);
    await p.setDouble('studio_margin', st.marginV);
    await p.setBool('studio_arabicFont', st.arabicFont);
  }

  Future<void> _autoAttach() async {
    final st = _settings;
    final prematched = widget.prematchedSubtitles ?? const <String, String>{};
    final enabled = st.externalSubtitlesEnabled;

    for (final job in _jobs) {
      final explicitPath = prematched[job.video.path];
      if (explicitPath != null && File(explicitPath).existsSync()) {
        final t = await SubtitleStudioService.loadTrack(
            explicitPath, st.subtitleSettings, st.subtitleEncoding);
        if (t != null && mounted) {
          setState(() {
            if (!job.tracks.any((existing) => existing.path == t.path)) {
              _addTrack(job, t);
            }
          });
          continue;
        }
      }

      if (!enabled) continue;

      final found = SubtitleService.findSrt(job.video.path,
          extraFolder: st.subtitleFolder);
      if (found == null) continue;
      final t = await SubtitleStudioService.loadTrack(
          found, st.subtitleSettings, st.subtitleEncoding);
      if (t != null && mounted) {
        setState(() {
          if (!job.tracks.any((existing) => existing.path == t.path)) {
            _addTrack(job, t);
          }
        });
      }
    }
  }

  Future<void> _smartMatchSubtitles() async {
    if (_matching) return;
    final messenger = ScaffoldMessenger.of(context);
    final st = _settings;

    final picked = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (picked == null || picked.isEmpty || !mounted) return;

    final paths = [
      for (final f in picked)
        if (f.path != null) f.path!,
    ];
    if (paths.isEmpty) return;

    paths.sort((a, b) {
      final ka = _episodeKey(a.split('/').last) ?? '';
      final kb = _episodeKey(b.split('/').last) ?? '';
      return ka.compareTo(kb);
    });

    setState(() => _matching = true);
    var matchedCount = 0;
    final usedPaths = <String>{};

    try {
      for (final job in _jobs) {
        final vKey = _episodeKey(job.video.name);
        if (vKey == null) continue;
        final matchIdx = paths.indexWhere(
          (p) =>
              !usedPaths.contains(p) && _episodeKey(p.split('/').last) == vKey,
        );
        if (matchIdx != -1) {
          final p = paths[matchIdx];
          final track = await SubtitleStudioService.loadTrack(
              p, st.subtitleSettings, st.subtitleEncoding);
          if (track != null) {
            usedPaths.add(p);
            if (!job.tracks.any((t) => t.path == p)) {
              _addTrack(job, track);
              matchedCount++;
            }
          }
        }
      }

      final remainingJobs = _jobs.where((j) => j.tracks.isEmpty).toList();
      final remainingSubs = paths.where((p) => !usedPaths.contains(p)).toList();

      for (var i = 0; i < remainingJobs.length && i < remainingSubs.length; i++) {
        final job = remainingJobs[i];
        final subPath = remainingSubs[i];
        final track = await SubtitleStudioService.loadTrack(
            subPath, st.subtitleSettings, st.subtitleEncoding);
        if (track != null) {
          usedPaths.add(subPath);
          if (!job.tracks.any((t) => t.path == subPath)) {
            _addTrack(job, track);
            matchedCount++;
          }
        }
      }

      if (paths.length == 1 && _jobs.where((j) => j.tracks.isEmpty).length > 1) {
        final singlePath = paths.first;
        for (final job in _jobs.where((j) => j.tracks.isEmpty)) {
          final copyTrack = await SubtitleStudioService.loadTrack(
              singlePath, st.subtitleSettings, st.subtitleEncoding);
          if (copyTrack != null &&
              !job.tracks.any((t) => t.path == singlePath)) {
            _addTrack(job, copyTrack);
            matchedCount++;
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() => _matching = false);
        messenger.showSnackBar(
          SnackBar(content: Text('Matched $matchedCount subtitle(s)')),
        );
      }
    }
  }

  void _addTrack(_Job job, StudioTrack t) {
    if (job.tracks.isEmpty) t.isDefault = true;
    job.tracks.add(t);
  }

  void _removeTrack(_Job job, StudioTrack t) {
    setState(() {
      job.tracks.remove(t);
      if (t.isDefault && job.tracks.isNotEmpty) {
        job.tracks.first.isDefault = true;
      }
    });
  }

  Future<void> _pickSubtitles(_Job job) async {
    final s = StudioStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final st = _settings;

    final result = await FilePicker.pickFiles(
      type: FileType.any,
    );
    if (result == null || result.isEmpty) return;

    for (final f in result) {
      final path = f.path;
      if (path == null) continue;
      if (job.tracks.any((t) => t.path == path)) {
        messenger.showSnackBar(SnackBar(content: Text(s.alreadyAdded)));
        continue;
      }
      final t = await SubtitleStudioService.loadTrack(
          path, st.subtitleSettings, st.subtitleEncoding);
      if (!mounted) return;
      if (t == null) {
        messenger.showSnackBar(
            SnackBar(content: Text('${s.cantRead}: ${path.split('/').last}')));
        continue;
      }
      setState(() {
        _addTrack(job, t);
        job.expanded = true;
      });
    }
  }

  void _openTrackEditor(_Job job, StudioTrack t) {
    final s = StudioStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final titleCtrl = TextEditingController(text: t.title);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(t.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 14),
                InputDecorator(
                  decoration: InputDecoration(
                      labelText: s.trackLang, border: const OutlineInputBorder()),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      isDense: true,
                      value: StudioStrings.languages.containsKey(t.lang)
                          ? t.lang
                          : 'und',
                      items: [
                        for (final e in StudioStrings.languages.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setSheet(() => t.lang = v);
                        setState(() {});
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  onChanged: (v) {
                    t.title = v;
                    setState(() {});
                  },
                  decoration: InputDecoration(
                      labelText: s.trackTitle, border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: InputDecoration(
                      labelText: s.encoding, border: const OutlineInputBorder()),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      isDense: true,
                      value: SubtitleEncodings.supportedNames.contains(t.encoding)
                          ? t.encoding
                          : 'UTF-8',
                      items: [
                        for (final e in SubtitleEncodings.supportedNames)
                          DropdownMenuItem(value: e, child: Text(e)),
                      ],
                      onChanged: (v) async {
                        if (v == null) return;
                        await SubtitleStudioService.reparse(
                            t, v, _settings.subtitleSettings);
                        setSheet(() {});
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    t.entries
                        .take(3)
                        .map((e) => e.text.replaceAll('\n', ' '))
                        .join('\n'),
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.trackDefault),
                  value: t.isDefault,
                  onChanged: (v) {
                    setSheet(() {
                      if (v) {
                        for (final o in job.tracks) {
                          o.isDefault = false;
                        }
                      }
                      t.isDefault = v;
                    });
                    setState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.trackForced),
                  value: t.forced,
                  onChanged: (v) {
                    setSheet(() => t.forced = v);
                    setState(() {});
                  },
                ),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx), child: Text(s.done)),
              ],
            ),
          ),
        );
      }),
    );
  }

  int get _readyJobsCount => _jobs.where((j) => j.tracks.isNotEmpty).length;
  bool get _allHaveTracks => _jobs.every((j) => j.tracks.isNotEmpty);
  int get _totalBytes => _jobs.fold(0, (a, j) => a + j.video.size);
  int get _neededBytes => (_totalBytes * (_opt.burn ? 1.2 : 1.05)).round();
  bool get _spaceOk => _free == null || _free! > _neededBytes;

  String get _ext => (!_opt.burn && _opt.container == 'mp4')
      ? 'mp4'
      : (_opt.burn ? 'mp4' : 'mkv');

  String _outName(_Job job, int index) {
    var n = _nameCtrl.text.trim();
    if (n.isEmpty) n = '{name}_sub';
    n = n.replaceAll('{name}', _base(job.video.name));
    var clean = n.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final duplicateInQueue = _jobs.take(index).any((other) =>
        _base(other.video.name).toLowerCase() ==
        _base(job.video.name).toLowerCase());
    if (duplicateInQueue) {
      clean = '${clean}_${index + 1}';
    }
    return clean;
  }

  bool _nameExists(_Job job, int index) {
    final lib = context.read<LibraryProvider>();
    final out = _outName(job, index);
    final target = '$out.$_ext'.toLowerCase();
    return lib.allVideos.any((v) {
      final n = v.name.toLowerCase();
      return n == target || n == out.toLowerCase();
    });
  }

  Future<void> _start() async {
    if (!_allHaveTracks || !_spaceOk) return;
    await _savePrefs();
    SubtitleStudioService.resetCancel();
    _cancelling = false;
    for (final j in _jobs) {
      j.state = _JobState.waiting;
      j.progress = 0;
      j.error = null;
    }
    setState(() => _phase = _Phase.running);
    _clock
      ..reset()
      ..start();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });

    for (var i = 0; i < _jobs.length; i++) {
      final job = _jobs[i];
      if (_cancelling) {
        job.state = _JobState.cancelled;
        continue;
      }
      setState(() => job.state = _JobState.running);
      final res = await SubtitleStudioService.mergeJob(
        videoPath: job.video.path,
        videoBytes: job.video.size,
        tracks: job.tracks,
        opt: _opt,
        outBase: _outName(job, i),
        onProgress: (p) {
          job.progress = p;
          if (mounted) setState(() {});
        },
      );
      if (!mounted) return;
      setState(() {
        if (res.ok) {
          job.state = _JobState.ok;
          job.progress = 1;
          job.savedPath = res.savedPath;
          job.outBytes = res.outBytes;
          job.containerChanged = res.containerChanged;
        } else if (res.error == 'cancelled') {
          job.state = _JobState.cancelled;
        } else {
          job.state = _JobState.failed;
          job.error = res.error;
        }
      });
    }

    _ticker?.cancel();
    _clock.stop();
    if (!mounted) return;
    setState(() => _phase = _Phase.done);
    try {
      unawaited(context.read<LibraryProvider>().scan());
    } catch (_) {}
  }

  Future<void> _cancel() async {
    final s = StudioStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.cancelConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.keepGoing)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(s.cancel)),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _cancelling = true);
    await SubtitleStudioService.cancel();
  }

  void _reset() {
    setState(() {
      for (final j in _jobs) {
        j.tracks.clear();
        j.state = _JobState.waiting;
        j.progress = 0;
        j.error = null;
        j.savedPath = null;
      }
      _phase = _Phase.edit;
    });
    _autoAttach();
  }

  Future<void> _openResult(_Job job) async {
    final path = job.savedPath;
    if (path == null) return;
    final nav = Navigator.of(context);
    final provider = context.read<PlayerProvider>();
    final v = VideoItem.fromPath(
        path: path, size: job.outBytes, modified: DateTime.now());
    nav.popUntil((r) => r.isFirst);
    provider.openVideo(v);
  }

  @override
  Widget build(BuildContext context) {
    final s = StudioStrings.of(context);
    return PopScope(
      canPop: _phase != _Phase.running,
      child: Scaffold(
        appBar: ExpressiveAppBar(
          title: _batch ? '${s.title} (${_jobs.length})' : s.title,
          showBack: _phase != _Phase.running,
          actions: [
            if (_phase == _Phase.edit && _batch)
              FilledButton.tonalIcon(
                onPressed: _matching ? null : _smartMatchSubtitles,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  shape: const StadiumBorder(),
                ),
                icon: _matching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Symbols.auto_awesome_rounded, size: 18),
                label: const Text('Smart Match'),
              ),
          ],
        ),
        body: switch (_phase) {
          _Phase.edit => _buildEdit(s),
          _Phase.running => _buildRunning(s),
          _Phase.done => _buildDone(s),
        },
        bottomNavigationBar: _phase == _Phase.edit ? _buildBottomBar(s) : null,
      ),
    );
  }

  Widget _section(String title, List<Widget> children, {Widget? trailing}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: cs.primary, fontWeight: FontWeight.w700)),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
        ...children,
      ]),
    );
  }

  Widget _card(Widget child, {EdgeInsets padding = const EdgeInsets.all(14)}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
  }

  Widget _chip(String text, {Color? bg, Color? fg}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(fontSize: 11, color: fg ?? cs.onSurfaceVariant)),
    );
  }

  Widget _buildEdit(StudioStrings s) {
    final hasAnyTrack = _jobs.any((j) => j.tracks.isNotEmpty);
    final hasEmptyJob = _jobs.any((j) => j.tracks.isEmpty);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (_batch && hasAnyTrack && hasEmptyJob)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: _applyFirstTrackToEmpty,
                  icon: const Icon(Icons.copy_all_rounded, size: 18),
                  label: const Text('Copy first sub to empty videos'),
                ),
              ],
            ),
          ),
        _section(
          '${s.secVideos} ($_readyJobsCount/${_jobs.length})',
          [
            for (var i = 0; i < _jobs.length; i++) _jobCard(_jobs[i], i, s),
          ],
        ),
        _section(s.secType, [_typeCards(s)]),
        _section(s.secSettings, [_settingsPanel(s)]),
        _section(s.secOutput, [_outputPanel(s)]),
        _section(s.secSummary, [_summaryCard(s)]),
      ],
    );
  }

  Future<void> _applyFirstTrackToEmpty() async {
    final sourceJob = _jobs.cast<_Job?>().firstWhere(
          (j) => j != null && j.tracks.isNotEmpty,
          orElse: () => null,
        );
    if (sourceJob == null) return;
    final sourceTrack = sourceJob.tracks.first;
    final st = _settings;
    var added = 0;

    for (final job in _jobs) {
      if (job.tracks.isNotEmpty) continue;
      final t = await SubtitleStudioService.loadTrack(
          sourceTrack.path, st.subtitleSettings, st.subtitleEncoding);
      if (t != null) {
        t.lang = sourceTrack.lang;
        t.title = sourceTrack.title;
        t.forced = sourceTrack.forced;
        _addTrack(job, t);
        added++;
      }
    }
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Applied to $added video(s)')),
    );
  }

  Widget _jobCard(_Job job, int index, StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final v = job.video;
    final mp4 = !_opt.burn && _opt.container == 'mp4';
    final hasTracks = job.tracks.isNotEmpty;
    final epTag = _episodeKey(v.name);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => job.expanded = !job.expanded),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                    width: 68,
                    height: 46,
                    child:
                        VideoThumbnailLoader(video: v, width: 68, height: 46)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Wrap(spacing: 5, runSpacing: 4, children: [
                        if (epTag != null)
                          _chip(epTag,
                              bg: cs.secondaryContainer,
                              fg: cs.onSecondaryContainer),
                        _chip(v.extension.toUpperCase()),
                        _chip(_fmtSize(v.size)),
                        if (v.duration > Duration.zero)
                          _chip(_fmtDur(v.duration)),
                        if (hasTracks)
                          _chip(
                            '${job.tracks.length} sub',
                            bg: cs.primaryContainer,
                            fg: cs.onPrimaryContainer,
                          )
                        else
                          _chip(
                            s.noTracks,
                            bg: cs.errorContainer,
                            fg: cs.onErrorContainer,
                          ),
                      ]),
                    ]),
              ),
              const SizedBox(width: 4),
              Icon(
                job.expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                color: cs.onSurfaceVariant,
              ),
            ]),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: !job.expanded
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      if (job.tracks.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(s.noTracks,
                              style: TextStyle(color: cs.error, fontSize: 12.5)),
                        )
                      else
                        ReorderableListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          onReorder: (a, b) {
                            setState(() {
                              if (b > a) b -= 1;
                              job.tracks.insert(b, job.tracks.removeAt(a));
                            });
                          },
                          children: [
                            for (var i = 0; i < job.tracks.length; i++)
                              _trackTile(job, job.tracks[i], i, s, mp4),
                          ],
                        ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _pickSubtitles(job),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(s.addSubtitle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '→ ${_outName(job, index)}.$_ext',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                  fontSize: 11, color: cs.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ]),
        padding: const EdgeInsets.all(12),
      ),
    );
  }

  Widget _trackTile(_Job job, StudioTrack t, int i, StudioStrings s, bool mp4) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('${t.path}_$i'),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openTrackEditor(job, t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Row(children: [
            ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.drag_indicator_rounded, size: 20),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  _chip(t.ext.toUpperCase()),
                  _chip(_langName(t.lang),
                      bg: cs.primaryContainer, fg: cs.onPrimaryContainer),
                  _chip(s.lines(t.entries.length)),
                  _chip(t.encoding),
                  if (t.isDefault)
                    _chip(s.trackDefault,
                        bg: cs.tertiaryContainer, fg: cs.onTertiaryContainer),
                  if (t.forced) _chip(s.trackForced),
                  if (t.title.isNotEmpty) _chip(t.title),
                ]),
                if (mp4 && t.isAss)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(s.warnAssMp4,
                        style: TextStyle(fontSize: 11, color: cs.error)),
                  ),
              ]),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => _removeTrack(job, t),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _typeCards(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    Widget card(
        bool hard, String title, List<String> bullets, {bool rec = false}) {
      final sel = _opt.burn == hard;
      return GestureDetector(
        onTap: () => setState(() => _opt.burn = hard),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: sel ? cs.primaryContainer : cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: sel ? cs.primary : Colors.transparent, width: 1.5),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(
                  sel
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: sel ? cs.primary : cs.outline,
                  size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: sel ? cs.onPrimaryContainer : cs.onSurface)),
              ),
              if (rec) _chip(s.recommended, bg: cs.primary, fg: cs.onPrimary),
            ]),
            const SizedBox(height: 8),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 32, right: 32),
                child: Text('• $b',
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: sel
                            ? cs.onPrimaryContainer
                            : cs.onSurfaceVariant)),
              ),
          ]),
        ),
      );
    }

    return Column(children: [
      card(false, s.softTitle, [s.softB1, s.softB2, s.softB3], rec: true),
      card(true, s.hardTitle, [s.hardB1, s.hardB2]),
    ]);
  }

  Widget _settingsPanel(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final st = _opt.style;

    Widget labeled(String label, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            child,
          ]),
        );

    Widget slider(double v, double min, double max, ValueChanged<double> on,
            String shown) =>
        Row(children: [
          Expanded(
              child: Slider(
                  value: v.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  onChanged: (x) => setState(() => on(x)))),
          SizedBox(
              width: 44,
              child: Text(shown,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 12))),
        ]);

    Widget seg<T>(T value, List<(T, String)> items, ValueChanged<T> on) =>
        SegmentedButton<T>(
          showSelectedIcon: false,
          segments: [
            for (final e in items)
              ButtonSegment(
                  value: e.$1,
                  label: Text(e.$2, style: const TextStyle(fontSize: 12)))
          ],
          selected: {value},
          onSelectionChanged: (v) => setState(() => on(v.first)),
        );

    final secs = _opt.delay.inMilliseconds / 1000;
    Widget stepBtn(String label, int ms) => OutlinedButton(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8)),
          onPressed: () =>
              setState(() => _opt.delay += Duration(milliseconds: ms)),
          child: Text(label, style: const TextStyle(fontSize: 12)),
        );
    final delayRow = labeled(
      s.delay,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          stepBtn('-1s', -1000),
          stepBtn('-0.1', -100),
          Text('${secs >= 0 ? '+' : ''}${secs.toStringAsFixed(1)}s',
              style: Theme.of(context).textTheme.titleMedium),
          stepBtn('+0.1', 100),
          stepBtn('+1s', 1000),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
              child: Text(s.delayHint,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant))),
          TextButton(
              onPressed: () => setState(() => _opt.delay = Duration.zero),
              child: Text(s.reset)),
        ]),
      ]),
    );

    if (!_opt.burn) {
      return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.container,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        seg<String>(_opt.container, const [('mkv', 'MKV'), ('mp4', 'MP4')],
            (v) => _opt.container = v),
        const SizedBox(height: 6),
        Text(_opt.container == 'mkv' ? s.mkvNote : s.mp4Note,
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.keepOriginal, style: const TextStyle(fontSize: 13)),
          value: _opt.keepOriginalSubs,
          onChanged: (v) => setState(() => _opt.keepOriginalSubs = v),
        ),
        delayRow,
      ]));
    }

    const swatches = [0xFFFFFFFF, 0xFFFFEB3B, 0xFF4DD0E1, 0xFF81C784, 0xFFFFB74D];
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: cs.errorContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12)),
        child: Text(s.hardWarn,
            style: TextStyle(fontSize: 12, color: cs.onErrorContainer)),
      ),
      labeled(s.preview, _hardPreview(s)),
      labeled(
          s.fontSize,
          slider(st.fontSize, 14, 40, (x) => st.fontSize = x,
              '${st.fontSize.round()}')),
      labeled(
        s.textColor,
        Wrap(spacing: 10, children: [
          for (final c in swatches)
            GestureDetector(
              onTap: () => setState(() => st.colorValue = c),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: st.colorValue == c ? cs.primary : cs.outlineVariant,
                      width: st.colorValue == c ? 3 : 1),
                ),
              ),
            ),
        ]),
      ),
      labeled(
          s.font,
          seg<bool>(st.arabicFont,
              [(true, s.fontArabic), (false, s.fontSans)], (v) => st.arabicFont = v)),
      labeled(
          s.outline,
          slider(st.outline, 0, 4, (x) => st.outline = x,
              st.outline.round().toString())),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.shadow, style: const TextStyle(fontSize: 13)),
        value: st.shadow,
        onChanged: (v) => setState(() => st.shadow = v),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.box, style: const TextStyle(fontSize: 13)),
        value: st.box,
        onChanged: (v) => setState(() => st.box = v),
      ),
      if (st.box)
        labeled(
            s.boxOpacity,
            slider(st.boxOpacity, 0.1, 1, (x) => st.boxOpacity = x,
                '${(st.boxOpacity * 100).round()}%')),
      labeled(
          s.position,
          seg<bool>(
              st.top, [(false, s.posBottom), (true, s.posTop)], (v) => st.top = v)),
      labeled(
          s.margin,
          slider(
              st.marginV, 0, 80, (x) => st.marginV = x, '${st.marginV.round()}')),
      delayRow,
      labeled(
          s.quality,
          seg<int>(_opt.quality, [(0, s.qHigh), (1, s.qBalanced), (2, s.qSmall)],
              (v) => _opt.quality = v)),
      labeled(
          s.codec,
          seg<bool>(_opt.x264, [(true, s.codecH264), (false, s.codecMpeg4)],
              (v) => _opt.x264 = v)),
    ]));
  }

  Widget _hardPreview(StudioStrings s) {
    final st = _opt.style;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        final k = h / 288;
        final fontPx = st.fontSize * k;
        final textColor = Color(st.colorValue);
        final style = TextStyle(
            fontSize: fontPx, height: 1.2, fontWeight: FontWeight.w600);
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(fit: StackFit.expand, children: [
            Container(color: Colors.black),
            VideoThumbnailLoader(
                video: _jobs.first.video, width: box.maxWidth, height: h),
            Positioned(
              left: 8,
              right: 8,
              top: st.top ? st.marginV * k : null,
              bottom: st.top ? null : st.marginV * k,
              child: Center(
                child: Container(
                  padding: st.box
                      ? EdgeInsets.symmetric(horizontal: 8 * k, vertical: 3 * k)
                      : EdgeInsets.zero,
                  decoration: st.box
                      ? BoxDecoration(
                          color: Colors.black.withValues(alpha: st.boxOpacity),
                          borderRadius: BorderRadius.circular(4))
                      : null,
                  child: Stack(children: [
                    if (st.outline > 0 && !st.box)
                      Text(s.previewSample,
                          textAlign: TextAlign.center,
                          style: style.copyWith(
                              foreground: Paint()
                                ..style = PaintingStyle.stroke
                                ..strokeWidth = st.outline * k * 1.6
                                ..color = Colors.black)),
                    Text(s.previewSample,
                        textAlign: TextAlign.center,
                        style: style.copyWith(color: textColor, shadows: [
                          if (st.shadow)
                            Shadow(
                                color: Colors.black,
                                offset: Offset(k * 1.5, k * 1.5),
                                blurRadius: k),
                        ])),
                  ]),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }

  Widget _outputPanel(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final exists = List.generate(
      _jobs.length,
      (i) => _nameExists(_jobs[i], i),
    ).any((e) => e);
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(
        controller: _nameCtrl,
        onChanged: (_) => setState(() {}),
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(
          labelText: _batch ? s.outTemplate : s.outName,
          suffixText: '.$_ext',
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      _infoRow(Icons.folder_outlined, s.saveTo, s.saveToValue),
      _infoRow(Icons.verified_outlined, '', s.keepOriginalNote),
      if (_free != null) ...[
        _infoRow(Icons.sd_storage_outlined, s.freeSpace, _fmtSize(_free!)),
        _infoRow(Icons.data_usage_rounded, s.needSpace, _fmtSize(_neededBytes)),
      ],
      if (!_spaceOk)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(s.notEnoughSpace,
              style: TextStyle(color: cs.error, fontSize: 12)),
        ),
      if (exists)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(s.nameExists,
              style: TextStyle(color: cs.tertiary, fontSize: 12)),
        ),
    ]));
  }

  Widget _infoRow(IconData icon, String label, String value) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: cs.onSurfaceVariant),
        const SizedBox(width: 8),
        if (label.isNotEmpty)
          Text('$label: ',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
      ]),
    );
  }

  Widget _summaryCard(StudioStrings s) {
    final tracks = _jobs.fold<int>(0, (a, j) => a + j.tracks.length);
    final langs = <String>{
      for (final j in _jobs) for (final t in j.tracks) _langName(t.lang)
    };
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _infoRow(Icons.movie_outlined, '', s.sumVideos(_jobs.length)),
      _infoRow(Icons.subtitles_outlined, '', s.sumTracks(tracks)),
      _infoRow(Icons.translate_rounded, s.sumLangs,
          langs.isEmpty ? '—' : langs.join(' · ')),
      _infoRow(
          Icons.tune_rounded, s.sumType, _opt.burn ? s.typeHard : s.typeSoft),
      _infoRow(Icons.inventory_2_outlined, s.sumFormat, _ext.toUpperCase()),
      _infoRow(Icons.folder_outlined, s.saveTo, s.saveToValue),
    ]));
  }

  Widget _buildBottomBar(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final ready = _allHaveTracks && _spaceOk;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          border: Border(
              top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5))),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!_allHaveTracks)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(s.needTracks,
                  style: TextStyle(fontSize: 12, color: cs.error)),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: ready ? _start : null,
              icon: const Icon(Icons.merge_type_rounded),
              label: Text(
                  _batch ? '${s.startMerge} (${_jobs.length})' : s.startMerge),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildRunning(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final idx = _jobs.indexWhere((j) => j.state == _JobState.running);
    final current = idx >= 0 ? _jobs[idx] : null;
    final doneCount = _jobs
        .where((j) =>
            j.state == _JobState.ok ||
            j.state == _JobState.failed ||
            j.state == _JobState.cancelled)
        .length;
    final overall = (doneCount + (current?.progress ?? 0)) / _jobs.length;
    final elapsed = _clock.elapsed;
    final etaText = overall > 0.03
        ? _fmtDur(Duration(
            seconds: (elapsed.inSeconds * (1 - overall) / overall).round()))
        : '—';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.merging, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
              s.fileOf(
                  (idx < 0 ? doneCount : idx) + 1 > _jobs.length
                      ? _jobs.length
                      : (idx < 0 ? doneCount : idx) + 1,
                  _jobs.length),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: overall.clamp(0.0, 1.0), minHeight: 10),
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${(overall * 100).round()}%',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
                '${s.elapsed} ${_fmtDur(elapsed)} · ${s.remaining} $etaText',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ]),
          if (_opt.burn)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(s.approx,
                  style: TextStyle(fontSize: 11, color: cs.outline)),
            ),
        ])),
        if (current != null) ...[
          const SizedBox(height: 12),
          _card(Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                  width: 72,
                  height: 48,
                  child: VideoThumbnailLoader(
                      video: current.video, width: 72, height: 48)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(current.video.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                        value: current.progress.clamp(0.0, 1.0)),
                  ]),
            ),
          ])),
        ],
        const SizedBox(height: 12),
        for (final j in _jobs) _jobStatusRow(j, s),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _cancelling ? null : _cancel,
          icon: const Icon(Icons.close_rounded),
          label: Text(_cancelling ? s.cancelling : s.cancel),
        ),
      ],
    );
  }

  Widget _jobStatusRow(_Job j, StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    late final IconData icon;
    late final Color color;
    late final String label;
    switch (j.state) {
      case _JobState.waiting:
        icon = Icons.schedule_rounded;
        color = cs.outline;
        label = s.waiting;
      case _JobState.running:
        icon = Icons.sync_rounded;
        color = cs.primary;
        label = '${(j.progress * 100).round()}%';
      case _JobState.ok:
        icon = Icons.check_circle_rounded;
        color = cs.primary;
        label = j.outBytes > 0 ? _fmtSize(j.outBytes) : '';
      case _JobState.failed:
        icon = Icons.error_rounded;
        color = cs.error;
        label = '';
      case _JobState.cancelled:
        icon = Icons.cancel_outlined;
        color = cs.outline;
        label = s.stCancelled;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
            child: Text(j.video.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13))),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ]),
    );
  }

  Widget _buildDone(StudioStrings s) {
    final cs = Theme.of(context).colorScheme;
    final ok = _jobs.where((j) => j.state == _JobState.ok).toList();
    final failed = _jobs.where((j) => j.state == _JobState.failed).length;
    String errText(String? e) => switch (e) {
          'save' => s.errSave,
          'verify' => s.errVerify,
          _ => s.errFfmpeg,
        };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(Column(children: [
          Icon(
              failed == 0 && ok.isNotEmpty
                  ? Icons.check_circle_rounded
                  : Icons.info_outline_rounded,
              size: 56,
              color: failed == 0 && ok.isNotEmpty ? cs.primary : cs.tertiary),
          const SizedBox(height: 10),
          Text(s.doneTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(s.doneSummary(ok.length, failed),
              style: TextStyle(color: cs.onSurfaceVariant)),
          Text('${s.elapsed}: ${_fmtDur(_clock.elapsed)}',
              style: TextStyle(color: cs.outline, fontSize: 12)),
        ])),
        const SizedBox(height: 12),
        for (final j in _jobs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _card(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _jobStatusRow(j, s),
                if (j.state == _JobState.failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(errText(j.error),
                        style: TextStyle(fontSize: 12, color: cs.error)),
                  ),
                if (j.containerChanged)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(s.containerChanged,
                        style: TextStyle(fontSize: 12, color: cs.tertiary)),
                  ),
                if (j.state == _JobState.ok && j.savedPath != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => _openResult(j),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(s.openVideo),
                    ),
                  ),
              ]),
              padding: const EdgeInsets.all(12),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          icon: const Icon(Icons.video_library_rounded),
          label: Text(s.viewLibrary),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.add_rounded),
          label: Text(s.mergeAnother),
        ),
      ],
    );
  }
}
