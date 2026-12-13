import 'dart:io';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../models/subtitle_settings.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart'; // لاستخدام SubtitleEntry

class SubtitleEditorScreen extends StatefulWidget {
  final String filePath;
  final String fileName;

  const SubtitleEditorScreen({
    super.key,
    required this.filePath,
    required this.fileName,
  });

  @override
  State<SubtitleEditorScreen> createState() => _SubtitleEditorScreenState();
}

class _SubtitleEditorScreenState extends State<SubtitleEditorScreen> {
  List<SubtitleEntry> _entries = [];
  bool _loading = true;
  bool _saving = false;
  bool _modified = false;

  @override
  void initState() {
    super.initState();
    _loadSubtitle();
  }

  Future<void> _loadSubtitle() async {
    try {
      final settings = SubtitleSettings();
      final entries = await SubtitleMergeService.parse(
          widget.filePath, 'UTF-8', settings);
      if (mounted) {
        setState(() {
          _entries = entries;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load subtitle: $e')),
        );
      }
    }
  }

  Future<void> _saveSubtitle() async {
    if (!_modified) return;
    setState(() => _saving = true);
    try {
      // تحويل الترجمة إلى صيغة SRT وحفظها (هذا يضمن التوافق مع جميع الملفات)
      // ملاحظة: إذا كان الملف ASS، فسيتم تحويله إلى SRT للحفاظ على النص المعدل
      final srtContent = SubtitleMergeService.toSrt(_entries, Duration.zero);
      final file = File(widget.filePath);
      await file.writeAsString(srtContent, flush: true);
      
      if (mounted) {
        setState(() {
          _saving = false;
          _modified = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subtitle saved successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    }
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final ms = d.inMilliseconds % 1000;
    return '${two(h)}:${two(m)}:${two(s)},${ms.toString().padLeft(3, '0')}';
  }

  void _editLine(int index) {
    final entry = _entries[index];
    final textCtrl = TextEditingController(text: entry.text);
    
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Line #${index + 1}', style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: textCtrl,
          maxLines: 4,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Enter subtitle text...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _entries[index] = SubtitleEntry(
                  start: entry.start,
                  end: entry.end,
                  text: textCtrl.text,
                );
                _modified = true;
              });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.fileName, style: const TextStyle(fontSize: 16)),
            Text('${_entries.length} lines',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ],
        ),
        actions: [
          if (_modified)
            IconButton(
              tooltip: 'Save Changes',
              icon: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Symbols.save_rounded, color: Colors.green),
              onPressed: _saving ? null : _saveSubtitle,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
              ? const Center(child: Text('No subtitle lines found.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _entries.length,
                  itemBuilder: (context, i) {
                    final e = _entries[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: cs.primaryContainer,
                          child: Text('${i + 1}',
                              style: TextStyle(
                                  color: cs.onPrimaryContainer, fontSize: 12)),
                        ),
                        title: Text(
                          e.text.replaceAll('\n', ' '),
                          style: const TextStyle(fontSize: 13, height: 1.4),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${_formatDuration(e.start)}  →  ${_formatDuration(e.end)}',
                            style: TextStyle(
                                fontSize: 10, color: cs.onSurfaceVariant),
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Symbols.edit_rounded, size: 18),
                          onPressed: () => _editLine(i),
                        ),
                        onTap: () => _editLine(i),
                      ),
                    );
                  },
                ),
    );
  }
}