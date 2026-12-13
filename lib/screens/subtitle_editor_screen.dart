import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit_video/media_kit_video.dart';
import '../models/subtitle_settings.dart'; // ✅ تم إضافة هذا الاستيراد
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart';

class SubtitleEditorScreen extends StatefulWidget {
  final String filePath;
  final String fileName;
  final String? videoPath; // اختياري: يمكن تمريره إذا كان معروفاً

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
  final List<List<SubtitleEntry>> _undoStack = [];
  final List<List<SubtitleEntry>> _redoStack = [];
  int? _selectedIndex;
  bool _isModified = false;
  bool _loading = true;

  // Video Player vars
  File? _videoFile;
  Player? _player;
  VideoController? _vc;
  Duration _currentPos = Duration.zero;
  Duration _videoDuration = Duration.zero;
  bool _isPlaying = false;
  final ScrollController _listScrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _player?.dispose();
    _listScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    // 1. تحميل الترجمة
    try {
      final entries = await SubtitleMergeService.parse(widget.filePath, 'UTF-8', SubtitleSettings());
      if (mounted) {
        setState(() {
          _entries = entries;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }

    // 2. البحث عن الفيديو المرتبط
    _findAndLoadVideo();
  }

  Future<void> _findAndLoadVideo() async {
    if (widget.videoPath != null && File(widget.videoPath!).existsSync()) {
      _videoFile = File(widget.videoPath!);
    } else {
      final dir = File(widget.filePath).parent;
      final base = widget.fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
      final exts = ['mp4', 'mkv', 'avi', 'webm', 'mov', 'ts', 'm4v', '3gp'];
      for (final ext in exts) {
        final f = File('${dir.path}/$base.$ext');
        if (f.existsSync()) {
          _videoFile = f;
          break;
        }
      }
    }

    if (_videoFile != null && mounted) {
      _player = Player();
      // ✅ تم إضافة علامة التعجب هنا لحل مشكلة Null Safety
      _vc = VideoController(_player!);
      _player!.open(Media(_videoFile!.path), play: false);
      
      _player!.stream.position.listen((p) {
        if (mounted) setState(() => _currentPos = p);
      });
      _player!.stream.duration.listen((d) {
        if (mounted) setState(() => _videoDuration = d);
      });
      _player!.stream.playing.listen((playing) {
        if (mounted) setState(() => _isPlaying = playing);
      });
    }
  }

  // ═══════════════════ أدوات مساعدة ═══════════════════

  String _fmt(Duration d) {
    final total = d.inMilliseconds;
    final h = total ~/ 3600000;
    final m = (total % 3600000) ~/ 60000;
    final s = (total % 60000) ~/ 1000;
    final ms = (total % 1000) ~/ 10; // Centiseconds
    final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
    final ss = s.toString().padLeft(2, '0');
    final mss = ms.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss.$mss' : '$mm:$ss.$mss';
  }

  void _seek(Duration d) {
    _player?.seek(d);
    setState(() => _currentPos = d);
  }

  void _togglePlay() {
    if (_player == null) return;
    if (_isPlaying) {
      _player!.pause();
    } else {
      _player!.play();
    }
  }

  void _pushUndo() {
    _undoStack.add(List.from(_entries));
    if (_undoStack.length > 50) _undoStack.removeAt(0);
    _redoStack.clear();
    _isModified = true;
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    setState(() {
      _redoStack.add(List.from(_entries));
      _entries = _undoStack.removeLast();
      _selectedIndex = null;
      _isModified = true;
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    setState(() {
      _undoStack.add(List.from(_entries));
      _entries = _redoStack.removeLast();
      _selectedIndex = null;
      _isModified = true;
    });
  }

  Future<void> _save() async {
    try {
      final content = SubtitleMergeService.toSrt(_entries, Duration.zero);
      await File(widget.filePath).writeAsString(content, flush: true);
      if (mounted) {
        setState(() => _isModified = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الترجمة بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الحفظ: $e')),
        );
      }
    }
  }

  // ═══════════════════ أدوات التعديل ═══════════════════

  void _updateEntry(int index, SubtitleEntry newEntry) {
    _pushUndo();
    setState(() {
      _entries[index] = newEntry;
      _isModified = true;
    });
  }

  void _deleteEntry(int index) {
    _pushUndo();
    setState(() {
      _entries.removeAt(index);
      _selectedIndex = null;
      _isModified = true;
    });
  }

  void _splitEntry(int index) {
    final e = _entries[index];
    final mid = e.start + Duration(milliseconds: (e.end - e.start).inMilliseconds ~/ 2);
    if (mid <= e.start || mid >= e.end) return;

    _pushUndo();
    setState(() {
      final first = SubtitleEntry(start: e.start, end: mid, text: e.text);
      final second = SubtitleEntry(start: mid, end: e.end, text: e.text);
      _entries[index] = first;
      _entries.insert(index + 1, second);
      _isModified = true;
    });
  }

  void _mergeWithNext(int index) {
    if (index >= _entries.length - 1) return;
    final current = _entries[index];
    final next = _entries[index + 1];
    
    _pushUndo();
    setState(() {
      final merged = SubtitleEntry(
        start: current.start,
        end: next.end,
        text: '${current.text}\n${next.text}',
      );
      _entries[index] = merged;
      _entries.removeAt(index + 1);
      _isModified = true;
    });
  }

  // ═══════════════════ شريط الأدوات السفلي ═══════════════════

  void _addEntry() {
    _pushUndo();
    final start = _currentPos;
    final end = start + const Duration(seconds: 2);
    final newEntry = SubtitleEntry(start: start, end: end, text: 'سطر جديد');
    
    setState(() {
      _entries.add(newEntry);
      _entries.sort((a, b) => a.start.compareTo(b.start));
      _selectedIndex = _entries.indexOf(newEntry);
      _isModified = true;
    });
    _scrollToSelected();
  }

  void _scrollToSelected() {
    if (_selectedIndex != null) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_listScrollCtrl.hasClients) {
          _listScrollCtrl.animateTo(
            _selectedIndex! * 70.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _showShiftDialog() {
    final ctrl = TextEditingController(text: '100');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إزاحة كل الأسطر'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'المقدار (مللي ثانية)',
            helperText: 'مثال: 100 للتقديم، أو -100 للتأخير',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final ms = int.tryParse(ctrl.text);
              if (ms != null && ms != 0) {
                _pushUndo();
                setState(() {
                  _entries = _entries.map((e) {
                    final newStart = e.start + Duration(milliseconds: ms);
                    final newEnd = e.end + Duration(milliseconds: ms);
                    return SubtitleEntry(
                      start: newStart.isNegative ? Duration.zero : newStart,
                      end: newEnd.isNegative ? Duration.zero : newEnd,
                      text: e.text,
                    );
                  }).toList();
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('تطبيق'),
          ),
        ],
      ),
    );
  }

  void _showSearchDialog() {
    final findCtrl = TextEditingController();
    final replaceCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بحث واستبدال'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: findCtrl, decoration: const InputDecoration(labelText: 'بحث عن')),
            const SizedBox(height: 8),
            TextField(controller: replaceCtrl, decoration: const InputDecoration(labelText: 'استبدال بـ')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final find = findCtrl.text;
              final replace = replaceCtrl.text;
              if (find.isNotEmpty) {
                _pushUndo();
                setState(() {
                  _entries = _entries.map((e) {
                    return SubtitleEntry(
                      start: e.start,
                      end: e.end,
                      text: e.text.replaceAll(find, replace),
                    );
                  }).toList();
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('استبدال الكل'),
          ),
        ],
      ),
    );
  }

  void _autoFix() {
    _pushUndo();
    final cleaned = <SubtitleEntry>[];
    for (var i = 0; i < _entries.length; i++) {
      var e = _entries[i];
      
      // إزالة أكواد HTML
      var text = e.text.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      // إصلاح علامات الترقيم العربية
      text = text.replaceAll('?', '؟').replaceAll(',', '،').replaceAll(';', '؛');
      
      if (text.isEmpty) continue;

      var end = e.end;
      // إصلاح التداخل مع السطر التالي
      if (i < _entries.length - 1) {
        if (end > _entries[i + 1].start) {
          end = _entries[i + 1].start;
        }
      }
      
      cleaned.add(SubtitleEntry(start: e.start, end: end, text: text));
    }
    
    setState(() {
      _entries = cleaned;
      _selectedIndex = null;
      _isModified = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الإصلاح التلقائي')));
  }

  // ═══════════════════ واجهة المستخدم ═══════════════════

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.fileName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('${_entries.length} سطر ${_isModified ? "• غير محفوظ" : ""}', 
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.save_rounded, color: _isModified ? Colors.green : Colors.grey),
            onPressed: _isModified ? _save : null,
            tooltip: 'حفظ',
          ),
          IconButton(
            icon: const Icon(Icons.undo_rounded),
            onPressed: _undoStack.isNotEmpty ? _undo : null,
            tooltip: 'تراجع',
          ),
          IconButton(
            icon: const Icon(Icons.redo_rounded),
            onPressed: _redoStack.isNotEmpty ? _redo : null,
            tooltip: 'إعادة',
          ),
        ],
      ),
      body: _loading 
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildVideoSection(),
                _buildTimeline(),
                const Divider(height: 1, color: Colors.white12),
                Expanded(child: _buildList()),
              ],
            ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildVideoSection() {
    if (_videoFile == null) {
      return Container(
        height: 150,
        color: Colors.black,
        child: const Center(
          child: Text('الفيديو غير موجود في نفس المجلد', style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    // البحث عن الترجمة المعروضة حالياً
    final currentEntry = _entries.firstWhere(
      (e) => _currentPos >= e.start && _currentPos <= e.end,
      orElse: () => SubtitleEntry(start: Duration.zero, end: Duration.zero, text: ''),
    );

    return Container(
      height: 220,
      color: Colors.black,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Video(controller: _vc!, controls: NoVideoControls),
          
          // زر التشغيل
          if (!_isPlaying)
            GestureDetector(
              onTap: _togglePlay,
              child: Container(
                width: 60, height: 60,
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
              ),
            ),
            
          // عرض الترجمة الحية فوق الفيديو
          if (currentEntry.text.isNotEmpty)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Text(
                currentEntry.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4, offset: Offset(2, 2))],
                ),
              ),
            ),
            
          // شريط التحكم السفلي للفيديو
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Row(
              children: [
                const SizedBox(width: 8),
                Text(_fmt(_currentPos), style: const TextStyle(color: Colors.white, fontSize: 12)),
                Expanded(
                  child: Slider(
                    value: _currentPos.inMilliseconds.toDouble().clamp(0, _videoDuration.inMilliseconds.toDouble()),
                    max: _videoDuration.inMilliseconds.toDouble().clamp(1, double.infinity),
                    onChanged: (v) => _seek(Duration(milliseconds: v.round())),
                  ),
                ),
                Text(_fmt(_videoDuration), style: const TextStyle(color: Colors.white, fontSize: 12)),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline() {
    if (_entries.isEmpty) return const SizedBox(height: 40);
    final maxEnd = _entries.last.end.inMilliseconds;
    const double pxPerSec = 15.0; // مقياس الرسم

    return Container(
      height: 40,
      color: const Color(0xFF1E1E1E),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: _entries.asMap().entries.map((map) {
            final i = map.key;
            final e = map.value;
            final isSelected = _selectedIndex == i;
            final isOverlap = i < _entries.length - 1 && e.end > _entries[i + 1].start;
            final width = ((e.end.inMilliseconds - e.start.inMilliseconds) / 1000.0) * pxPerSec;

            return GestureDetector(
              onTap: () {
                setState(() => _selectedIndex = i);
                _seek(e.start);
                _scrollToSelected();
              },
              child: Container(
                width: width.clamp(15.0, double.infinity),
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.purple : (isOverlap ? Colors.red.shade700 : Colors.purple.shade900),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.white24, width: 0.5),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      controller: _listScrollCtrl,
      itemCount: _entries.length,
      itemBuilder: (context, i) {
        final e = _entries[i];
        final isSelected = _selectedIndex == i;
        final isOverlap = i < _entries.length - 1 && e.end > _entries[i + 1].start;
        final isCurrent = _currentPos >= e.start && _currentPos <= e.end;

        return Container(
          decoration: BoxDecoration(
            color: isSelected ? Colors.deepPurple.shade900.withOpacity(0.5) : (isCurrent ? Colors.white10 : Colors.transparent),
            border: const Border(bottom: BorderSide(color: Colors.white12)),
          ),
          child: Column(
            children: [
              ListTile(
                leading: Text('${i + 1}', style: TextStyle(color: isSelected ? Colors.white : Colors.grey)),
                title: Text(e.text, style: const TextStyle(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text('${_fmt(e.start)} - ${_fmt(e.end)}', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                trailing: isOverlap ? const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 20) : null,
                onTap: () {
                  setState(() => _selectedIndex = isSelected ? null : i);
                  _seek(e.start);
                },
              ),
              if (isSelected) _buildEditorPanel(i, e),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEditorPanel(int index, SubtitleEntry e) {
    return _SubtitleEditPanel(
      key: ValueKey(e),
      entry: e,
      currentPos: _currentPos,
      onChanged: (newE) => _updateEntry(index, newE),
      onDelete: () => _deleteEntry(index),
      onMerge: () => _mergeWithNext(index),
      onSplit: () => _splitEntry(index),
    );
  }

  Widget _buildBottomBar() {
    return BottomAppBar(
      color: const Color(0xFF1E1E1E),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _toolbarBtn(Icons.add_rounded, 'سطر', _addEntry),
          _toolbarBtn(Icons.swap_vert_rounded, 'إزاحة', _showShiftDialog),
          _toolbarBtn(Icons.search_rounded, 'بحث', _showSearchDialog),
          _toolbarBtn(Icons.build_rounded, 'إصلاح', _autoFix),
          _toolbarBtn(Icons.more_horiz_rounded, 'المزيد', () {
            // يمكن إضافة المزيد هنا لاحقاً
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('المزيد من الأدوات قريباً')));
          }),
        ],
      ),
    );
  }

  Widget _toolbarBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 22),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════ لوحة التعديل المستقلة ═══════════════════

class _SubtitleEditPanel extends StatefulWidget {
  final SubtitleEntry entry;
  final Duration currentPos;
  final ValueChanged<SubtitleEntry> onChanged;
  final VoidCallback onDelete;
  final VoidCallback onMerge;
  final VoidCallback onSplit;

  const _SubtitleEditPanel({
    super.key,
    required this.entry,
    required this.currentPos,
    required this.onChanged,
    required this.onDelete,
    required this.onMerge,
    required this.onSplit,
  });

  @override
  State<_SubtitleEditPanel> createState() => _SubtitleEditPanelState();
}

class _SubtitleEditPanelState extends State<_SubtitleEditPanel> {
  late TextEditingController _textCtrl;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.entry.text);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final total = d.inMilliseconds;
    final h = total ~/ 3600000;
    final m = (total % 3600000) ~/ 60000;
    final s = (total % 60000) ~/ 1000;
    final ms = (total % 1000) ~/ 10;
    final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
    final ss = s.toString().padLeft(2, '0');
    final mss = ms.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss.$mss' : '$mm:$ss.$mss';
  }

  void _adjustTime(bool isStart, int deltaMs) {
    final newStart = isStart ? widget.entry.start + Duration(milliseconds: deltaMs) : widget.entry.start;
    final newEnd = !isStart ? widget.entry.end + Duration(milliseconds: deltaMs) : widget.entry.end;
    
    widget.onChanged(SubtitleEntry(
      start: newStart.isNegative ? Duration.zero : newStart,
      end: newEnd.isNegative ? Duration.zero : newEnd,
      text: _textCtrl.text,
    ));
  }

  void _setNow(bool isStart) {
    final newStart = isStart ? widget.currentPos : widget.entry.start;
    final newEnd = !isStart ? widget.currentPos : widget.entry.end;
    
    // تصحيح بسيط إذا كان الوقت الحالي أقل من البداية
    if (newEnd <= newStart) {
      if (isStart) {
        widget.onChanged(SubtitleEntry(start: newStart, end: newStart + const Duration(seconds: 1), text: _textCtrl.text));
      } else {
        widget.onChanged(SubtitleEntry(start: newEnd - const Duration(seconds: 1), end: newEnd, text: _textCtrl.text));
      }
      return;
    }

    widget.onChanged(SubtitleEntry(
      start: newStart,
      end: newEnd,
      text: _textCtrl.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.black38,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _textCtrl,
            maxLines: 3,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            onChanged: (v) {
              widget.onChanged(SubtitleEntry(start: widget.entry.start, end: widget.entry.end, text: v));
            },
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.black,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          
          // التحكم في وقت البداية
          _timeRow('بداية', widget.entry.start, true),
          const SizedBox(height: 8),
          
          // التحكم في وقت النهاية
          _timeRow('نهاية', widget.entry.end, false),
          const SizedBox(height: 16),
          
          // أزرار العمليات
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _actionBtn('حذف', Icons.delete_outline, Colors.red, widget.onDelete),
              _actionBtn('دمج مع التالي', Icons.merge_type, Colors.blue, widget.onMerge),
              _actionBtn('تقسيم', Icons.call_split, Colors.orange, widget.onSplit),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timeRow(String label, Duration time, bool isStart) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        const SizedBox(width: 8),
        Text(_fmt(time), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        const Spacer(),
        _timeBtn('-0.1', () => _adjustTime(isStart, -100)),
        const SizedBox(width: 4),
        _timeBtn('+0.1', () => _adjustTime(isStart, 100)),
        const SizedBox(width: 4),
        _timeBtn('الآن', () => _setNow(isStart)),
      ],
    );
  }

  Widget _timeBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.purple.shade900, borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ),
    );
  }

  Widget _actionBtn(String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontSize: 11)),
        ],
      ),
    );
  }
}