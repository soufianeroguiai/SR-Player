import 'package:material_symbols_icons/symbols.dart';
import '../widgets/expressive_header.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit_video/media_kit_video.dart';

import '../models/subtitle_settings.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart' show SubtitleEntry;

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
        '3gp'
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
      // أخطاء mpv غير القاتلة (مسار صوت أو ترجمة، تبديل فك الترميز...)
      // تُسجَّل فقط ولا تُخفي فيديو يعمل.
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
    // الفشل الحقيقي: لا مدة للفيديو بعد انتظار معقول (8 ثوانٍ).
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
    if (_playing) {
      player.pause();
    } else {
      player.play();
    }
  }

  void _delete(int index) {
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
    _finishTyping();
    _checkpoint();
    setState(() {
      _entries[index] = SubtitleEntry(start: e.start, end: half, text: e.text);
      _entries.insert(
          index + 1, SubtitleEntry(start: half, end: e.end, text: e.text));
    });
  }

  void _merge(int index) {
    if (index >= _entries.length - 1) return;
    final a = _entries[index], b = _entries[index + 1];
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
      // Estimates list tiles; the selected tile may be taller when expanded.
      final target = (_selectedIndex! * 76.0)
          .clamp(0.0, _listController.position.maxScrollExtent);
      _listController.animateTo(target,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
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
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
              child: const Text('Apply')),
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
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: find, decoration: const InputDecoration(labelText: 'Find')),
          TextField(
              controller: replace,
              decoration: const InputDecoration(labelText: 'Replace with')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, [find.text, replace.text]),
              child: const Text('Replace all')),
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
      // Preserve previous destination once before replacing it.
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
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'discard'),
                child: const Text('Discard')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, 'save'),
                child: const Text('Save')),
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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Export SRT'),
            onTap: () {
              Navigator.pop(ctx);
              _save(extension: 'srt');
            }),
        ListTile(
            leading: const Icon(Icons.subtitles),
            title: const Text('Export ASS'),
            onTap: () {
              Navigator.pop(ctx);
              _save(extension: 'ass');
            }),
      ])),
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
    return PopScope(
      canPop: _leaving || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Theme(
            // المحرر داكن دائماً بصرف النظر عن سمة التطبيق.
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.fromSeed(
                seedColor: Theme.of(context).colorScheme.primary,
                brightness: Brightness.dark,
              ),
            ),
            child: Builder(
              builder: (ctx) => ExpressiveHeader(
                title: widget.fileName,
                subtitle:
                    '${_entries.length} lines${_isModified ? " • Unsaved" : ""}',
                actions: [
                  ActionCapsule(items: [
                    ActionCapsuleItem(
                      Symbols.save_rounded,
                      'Save',
                      _isModified ? () => _save(extension: 'srt') : null,
                      color: _isModified ? Colors.greenAccent : null,
                    ),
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
                  ]),
                ],
              ),
            ),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                            'Unable to open subtitle file:\n$_loadError',
                            textAlign: TextAlign.center)))
                : Column(children: [
                    _buildVideo(),
                    _buildTimeline(),
                    const Divider(height: 1, color: Colors.white12),
                    Expanded(child: _buildList()),
                  ]),
        bottomNavigationBar:
            _loading || _loadError != null ? null : _bottomBar(),
      ),
    );
  }

  Widget _buildVideo() {
    if (_videoController == null || _videoError) {
      return Container(
          height: 145,
          alignment: Alignment.center,
          color: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_videoError ? 'Unable to play video' : 'Video not found',
                style: const TextStyle(color: Colors.grey)),
            if (_videoError && _videoErrorMessage != null)
              Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_videoErrorMessage!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 11))),
          ]));
    }
    String overlay = '';
    for (final e in _entries) {
      if (_position >= e.start && _position < e.end) {
        overlay = e.text;
        break;
      }
    }
    final maxMs = math.max(1, _duration.inMilliseconds).toDouble();
    return SizedBox(
        height: 224,
        child: ColoredBox(
          color: Colors.black,
          child: Stack(children: [
            Positioned.fill(
                child: Video(
                    controller: _videoController!, controls: NoVideoControls)),
            if (overlay.isNotEmpty)
              Positioned(
                  left: 12,
                  right: 12,
                  bottom: 52,
                  child: IgnorePointer(
                      child: Text(_bidiText(overlay),
                          textDirection: _textDirection(overlay, context),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              shadows: [
                                Shadow(
                                    color: Colors.black,
                                    blurRadius: 5,
                                    offset: Offset(1, 2))
                              ])))),
            Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                    onPressed: _togglePlay,
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow))),
            Positioned(
                left: 4,
                right: 4,
                bottom: 0,
                child: Row(children: [
                  Text(_fmt(_position), style: const TextStyle(fontSize: 11)),
                  Expanded(
                      child: Slider(
                    value: _position.inMilliseconds.toDouble().clamp(0.0, maxMs),
                    max: maxMs,
                    onChanged: _duration == Duration.zero
                        ? null
                        : (v) => _seek(Duration(milliseconds: v.round())),
                  )),
                  Text(_fmt(_duration), style: const TextStyle(fontSize: 11)),
                ])),
          ]),
        ));
  }

  void _startTimelineDrag(int index, String mode) {
    if (index < 0 || index >= _entries.length) return;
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
      _checkpoint(); // One undo checkpoint for the entire drag gesture.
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

  Widget _timelineDragHandle(int index, String mode, Alignment alignment) {
    return Align(
        alignment: alignment,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => _startTimelineDrag(index, mode),
          onHorizontalDragUpdate: _updateTimelineDrag,
          onHorizontalDragEnd: (_) => _endTimelineDrag(),
          onHorizontalDragCancel: _endTimelineDrag,
          child: Container(
            width: 13,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.87),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Container(width: 2, height: 15, color: Colors.deepPurple),
          ),
        ));
  }

  Widget _buildTimeline() {
    final maxEndMs = _entries.isEmpty
        ? 10000
        : _entries.map((e) => e.end.inMilliseconds).reduce(math.max);
    final totalMs = math.max<int>(_duration.inMilliseconds, maxEndMs);
    final width =
        math.max<double>(320.0, totalMs / 1000 * _pixelsPerSecond + 72);
    // Blocks may extend a little past their actual duration to remain touchable.
    return Column(children: [
      SizedBox(
          height: 42,
          child: Row(children: [
            const SizedBox(width: 8),
            const Text('Timeline', style: TextStyle(fontSize: 12)),
            const Spacer(),
            IconButton(
                tooltip: 'Zoom out',
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => setState(() =>
                    _pixelsPerSecond = math.max(4, _pixelsPerSecond / 1.5))),
            Text('${_pixelsPerSecond.round()} px/s',
                style: const TextStyle(fontSize: 11)),
            IconButton(
                tooltip: 'Zoom in',
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => setState(() =>
                    _pixelsPerSecond = math.min(80, _pixelsPerSecond * 1.5))),
          ])),
      const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Text('Drag a subtitle to move it. Drag white handles to resize.',
            style: TextStyle(color: Colors.grey, fontSize: 11)),
      ),
      SizedBox(
        height: 87,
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
                    top: 0,
                    child: Column(children: [
                      Text('${second}s',
                          style: const TextStyle(
                              fontSize: 10, color: Colors.grey)),
                      Container(width: 1, height: 10, color: Colors.white24),
                    ]),
                  );
                }),
                ..._entries.asMap().entries.map((item) {
                  final i = item.key;
                  final e = item.value;
                  final left =
                      12 + e.start.inMilliseconds / 1000 * _pixelsPerSecond;
                  final exactWidth =
                      (e.end - e.start).inMilliseconds / 1000 * _pixelsPerSecond;
                  final blockWidth = math.max(46.0, exactWidth);
                  final selected = _selectedIndex == i;
                  return Positioned(
                    left: left,
                    top: 32,
                    width: blockWidth,
                    height: 38,
                    child: Stack(children: [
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
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.deepPurpleAccent
                                : _overlap(i)
                                    ? Colors.red.shade700
                                    : Colors.deepPurple.shade700,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white38),
                          ),
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11)),
                        ),
                      )),
                      if (selected) ...[
                        _timelineDragHandle(i, 'start', Alignment.centerLeft),
                        _timelineDragHandle(i, 'end', Alignment.centerRight),
                      ],
                    ]),
                  );
                }),
                Positioned(
                  left: 12 + _position.inMilliseconds / 1000 * _pixelsPerSecond,
                  top: 20,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(width: 2, color: Colors.amber),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _buildList() => ListView.builder(
        controller: _listController,
        itemCount: _entries.length,
        itemBuilder: (context, index) {
          final e = _entries[index];
          final selected = _selectedIndex == index;
          final current = _position >= e.start && _position < e.end;
          final direction = _textDirection(e.text, context);
          return Container(
            decoration: BoxDecoration(
              color: selected
                  ? Colors.deepPurple.withValues(alpha: .3)
                  : current
                      ? Colors.white10
                      : Colors.transparent,
              border: const Border(bottom: BorderSide(color: Colors.white12)),
            ),
            child: Column(children: [
              ListTile(
                leading: Text('${index + 1}',
                    style: const TextStyle(color: Colors.grey)),
                title: Text(_bidiText(e.text),
                    textDirection: direction,
                    textAlign: direction == TextDirection.rtl
                        ? TextAlign.right
                        : TextAlign.left,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                subtitle: Text('${_fmt(e.start)} - ${_fmt(e.end)}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
                trailing: _overlap(index)
                    ? const Icon(Icons.warning_amber, color: Colors.orange)
                    : null,
                onTap: () => _select(index),
              ),
              if (selected)
                _SubtitleEditPanel(
                  // Key by selection, not by changing entry objects.
                  key: ValueKey(index),
                  entry: e,
                  currentPos: _position,
                  onTextChanged: (value) =>
                      _replaceEntry(index, value, typing: true),
                  onTimingChanged: (value) => _replaceEntry(index, value),
                  onTextEditingFinished: _finishTyping,
                  onDelete: () => _delete(index),
                  onMerge: () => _merge(index),
                  onSplit: () => _split(index),
                ),
            ]),
          );
        },
      );

  Widget _bottomBar() => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: const Color(0xFF2C2C2C),
              borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _tool(Icons.add, 'Line', _add),
            _tool(Icons.swap_vert, 'Shift', _shiftDialog),
            _tool(Icons.search, 'Replace', _searchDialog),
            _tool(Icons.build, 'Fix', _autoFix),
            _tool(Icons.more_horiz, 'More', _more),
          ]),
        ),
      ));

  Widget _tool(IconData icon, String label, VoidCallback action) => TextButton(
      onPressed: action,
      style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 22, color: Colors.white70),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70)),
      ]));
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
            offset:
                previous.baseOffset.clamp(0, widget.entry.text.length).toInt()),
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
    if (start < Duration.zero) start = Duration.zero;
    if (end <= start) end = start + const Duration(milliseconds: 100);
    widget.onTimingChanged(
        SubtitleEntry(start: start, end: end, text: _textController.text));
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
            widget.currentPos, widget.currentPos + const Duration(seconds: 1));
      } else {
        _setTimes(widget.currentPos, widget.entry.end);
      }
    } else {
      if (widget.currentPos <= widget.entry.start) {
        // Avoid negative start times at the beginning of the video.
        final newStart = widget.currentPos > const Duration(seconds: 1)
            ? widget.currentPos - const Duration(seconds: 1)
            : Duration.zero;
        _setTimes(
            newStart,
            widget.currentPos > newStart
                ? widget.currentPos
                : newStart + const Duration(milliseconds: 100));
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
    final direction = _textDirection(_textController.text, context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        TextField(
          controller: _textController,
          focusNode: _focus,
          maxLines: 3,
          textDirection: direction,
          textAlign:
              direction == TextDirection.rtl ? TextAlign.right : TextAlign.left,
          onChanged: (text) {
            setState(() {});
            widget.onTextChanged(SubtitleEntry(
                start: widget.entry.start, end: widget.entry.end, text: text));
          },
          decoration: const InputDecoration(
              labelText: 'Subtitle text',
              filled: true,
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        _timeRow('Start', widget.entry.start, true),
        _timeRow('End', widget.entry.end, false),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          TextButton.icon(
              onPressed: widget.onDelete,
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              label: const Text('Delete')),
          TextButton.icon(
              onPressed: widget.onMerge,
              icon: const Icon(Icons.merge_type),
              label: const Text('Merge next')),
          TextButton.icon(
              onPressed: widget.onSplit,
              icon: const Icon(Icons.call_split),
              label: const Text('Split')),
        ]),
      ]),
    );
  }

  Widget _timeRow(String label, Duration value, bool start) => Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 5,
          runSpacing: 5,
          children: [
            SizedBox(
                width: 46,
                child: Text(label, style: const TextStyle(fontSize: 12))),
            Text(_fmt(value),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            _timeButton('-0.1', () => _adjust(start, -100)),
            _timeButton('+0.1', () => _adjust(start, 100)),
            _timeButton('Now', () => _setNow(start)),
          ]);

  Widget _timeButton(String label, VoidCallback callback) => OutlinedButton(
      onPressed: callback,
      style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(42, 32)),
      child: Text(label, style: const TextStyle(fontSize: 11)));
}
