import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit_video/media_kit_video.dart';

import '../models/subtitle_settings.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart' show SubtitleEntry;
import '../widgets/expressive_header.dart';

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
