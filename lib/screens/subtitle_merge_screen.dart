import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/stream_strings.dart';
import '../providers/settings_provider.dart';
import '../services/subtitle_encodings.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart';

/// دمج ملف ترجمة مع فيديو وحفظ النتيجة في المعرض.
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
    final found =
        SubtitleService.findSrt(widget.path, extraFolder: st.subtitleFolder);
    if (found != null) {
      _subPath = found;
      _reload();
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

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final subName = _subPath?.split('/').last;

    return PopScope(
      canPop: !_merging,
      child: Scaffold(
        appBar: AppBar(title: Text(s.menuMergeSubs)),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // الفيديو
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.movie_rounded),
                    title: Text(widget.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(height: 12),

                // ملف الترجمة
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.subtitles_rounded),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(subName ?? s.noSubtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodyLarge),
                          ),
                          FilledButton.tonal(
                              onPressed: _merging ? null : _pick,
                              child: Text(s.pickSubtitle)),
                        ]),
                        if (_subPath != null) ...[
                          const SizedBox(height: 12),
                          Row(children: [
                            Text(s.encodingLabel),
                            const SizedBox(width: 12),
                            DropdownButton<String>(
                              value: SubtitleEncodings.supportedNames
                                      .contains(_encoding)
                                  ? _encoding
                                  : 'UTF-8',
                              items: [
                                for (final e in SubtitleEncodings.supportedNames)
                                  DropdownMenuItem(value: e, child: Text(e)),
                              ],
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() => _encoding = v);
                                _reload();
                              },
                            ),
                          ]),
                          const SizedBox(height: 8),
                          if (_loading)
                            const LinearProgressIndicator()
                          else if (_entries.isEmpty)
                            Text(s.previewEmpty,
                                style: tt.bodySmall?.copyWith(color: cs.error))
                          else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final e in _entries.take(3))
                                    Padding(
                                      padding:
                                          const EdgeInsets.symmetric(vertical: 2),
                                      child: Text(e.text.replaceAll('\n', ' '),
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
                ),
                const SizedBox(height: 12),

                // التأخير
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(children: [
                      const Icon(Icons.timer_outlined),
                      const SizedBox(width: 12),
                      Expanded(child: Text(s.delayLabel)),
                      IconButton(
                        icon: const Icon(Icons.remove_rounded),
                        onPressed: () => setState(() => _offsetSec -= 0.5),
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
                        onPressed: () => setState(() => _offsetSec += 0.5),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),

                // النمط
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, label: Text(s.modeSoft)),
                    ButtonSegment(value: true, label: Text(s.modeBurn)),
                  ],
                  selected: {_burn},
                  onSelectionChanged: (v) => setState(() => _burn = v.first),
                ),
                const SizedBox(height: 6),
                Text(_burn ? s.modeBurnHint : s.modeSoftHint,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                if (!_burn) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Text(s.langLabel),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(value: 0, label: Text(s.langAr)),
                          const ButtonSegment(value: 1, label: Text('English')),
                          const ButtonSegment(value: 2, label: Text('Français')),
                        ],
                        selected: {_langIdx},
                        onSelectionChanged: (v) =>
                            setState(() => _langIdx = v.first),
                      ),
                    ),
                  ]),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: (_entries.isNotEmpty && !_merging) ? _merge : null,
                  icon: const Icon(Icons.merge_type_rounded),
                  label: Text(s.mergeAction),
                ),
              ],
            ),
            if (_merging)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                                width: 160, child: LinearProgressIndicator()),
                            const SizedBox(height: 16),
                            Text(s.clipExporting),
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
