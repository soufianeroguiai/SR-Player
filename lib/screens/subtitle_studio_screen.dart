import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/studio_strings.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/subtitle_encodings.dart';
import '../services/subtitle_service.dart';
import '../services/subtitle_studio_service.dart';
import '../widgets/video_thumbnail_loader.dart';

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

/// أداة دمج الترجمة مع الفيديو: فيديو واحد أو عدة فيديوهات (طابور).
class SubtitleStudioScreen extends StatefulWidget {
  final List<VideoItem> videos;

  /// ترجمات محددة أو مطابقة مسبقاً من شاشة المجلد: {videoPath: subtitlePath}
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

  // ───────────────────────── مساعدات ─────────────────────────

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

  /// استخراج رقم الحلقة/الموسم للمطابقة الذكية حتى لو اختلف اسم الفيديو عن الترجمة.
  String? _episodeKey(String fileName) {
    final base = _base(fileName);
    final se =
        RegExp(r'[Ss](\d{1,2})\s*[Ee×x-]?\s*(\d{1,3})').firstMatch(base);
    if (se != null) {
      final sNum = int.parse(se.group(1)!);
      final eNum = int.parse(se.group(2)!);
      return 'S${sNum.toString().padLeft(2, '0')}E${eNum.toString().padLeft(2, '0')}';
    }
    final ep = RegExp(
      r'(?:^|[^a-zA-Z0-9])(?:ep?|episode|ch|第)\s*0*(\d{1,3})(?:[^a-zA-Z0-9]|$)',
      caseSensitive: false,
    ).firstMatch(base);
    if (ep != null) {
      return 'E${int.parse(ep.group(1)!).toString().padLeft(2, '0')}';
    }
    final standalone = RegExp(
      r'(?:^|[\s._\-\[\(])0*(\d{1,3})(?=[\s._\-\]\)]|$)',
    )
        .allMatches(base)
        .map((m) => int.tryParse(m.group(1)!))
        .whereType<int>()
        .toList();
    if (standalone.isNotEmpty) {
      final candidate = standalone.firstWhere(
        (n) => n > 0 && n < 500 && n != 720 && n != 480,
        orElse: () => -1,
      );
      if (candidate > 0) {
        return 'E${candidate.toString().padLeft(2, '0')}';
      }
    }
    return null;
  }

  // ───────────────────────── الإعدادات المحفوظة ─────────────────────────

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

  // ───────────────────────── المسارات والمطابقة الذكية ─────────────────────────

  Future<void> _autoAttach() async {
    final st = _settings;
    final prematched = widget.prematchedSubtitles ?? const <String, String>{};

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
      type: FileType.custom,
      allowedExtensions: ['srt', 'SRT', 'ass', 'ASS', 'ssa', 'SSA', 'vtt', 'VTT'],
    );
    if (picked.isEmpty || !mounted) return;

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
      type: FileType.custom,
      allowedExtensions: ['srt', 'SRT', 'ass', 'ASS', 'ssa', 'SSA', 'vtt', 'VTT'],
    );
    if (result.isEmpty) return;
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

  // ───────────────────────── الحسابات ─────────────────────────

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

  // ───────────────────────── التنفيذ ─────────────────────────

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

  // ───────────────────────── البناء ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = StudioStrings.of(context);
    return PopScope(
      canPop: _phase != _Phase.running,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_batch ? '${s.title} (${_jobs.length})' : s.title),
          automaticallyImplyLeading: _phase != _Phase.running,
          actions: [
            if (_phase == _Phase.edit && _batch)
              TextButton.icon(
                onPressed: _matching ? null : _smartMatchSubtitles,
                icon: _matching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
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
    final cs = Theme.of(context).colorScheme;
    final hasAnyTrack = _jobs.any((j) => j.tracks.isNotEmpty);
    final hasEmptyJob = _jobs.any((j) => j.tracks.isEmpty);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        if (_batch) ...[
          const SizedBox(height: 8),
          _smartToolbar(s, cs,
              hasAnyTrack: hasAnyTrack, hasEmptyJob: hasEmptyJob),
        ],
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

  Widget _smartToolbar(
    StudioStrings s,
    ColorScheme cs, {
    required bool hasAnyTrack,
    required bool hasEmptyJob,
  }) {
    return _card(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$_readyJobsCount of ${_jobs.length} videos ready with subtitles',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (hasAnyTrack && hasEmptyJob)
                TextButton(
                  onPressed: _applyFirstTrackToEmpty,
                  child: const Text('Copy 1st to empty'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _matching ? null : _smartMatchSubtitles,
                  icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                  label: const Text('Auto-match batch subtitles'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Expand / Collapse all',
                onPressed: () {
                  final expand = _jobs.any((j) => !j.expanded);
                  setState(() {
                    for (final j in _jobs) {
                      j.expanded = expand;
                    }
                  });
                },
                icon: const Icon(Icons.unfold_more_rounded),
              ),
            ],
          ),
        ],
      ),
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
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: s.addSubtitle,
                onPressed: () => _pickSubtitles(job),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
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

  // ───────────────────────── شاشة التقدم ─────────────────────────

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

  // ───────────────────────── شاشة النتيجة ─────────────────────────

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
