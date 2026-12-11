import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../services/smart_rename_service.dart';

/// شاشة مستقلة لإعادة التسمية الجماعية (تُستخدم عند تحديد ملفين أو أكثر).
/// تعيد قائمة [VideoItem] المحدّثة بعد التنفيذ، أو null عند الإلغاء.
class BatchRenameScreen extends StatefulWidget {
  final List<VideoItem> videos;

  const BatchRenameScreen({
    super.key,
    required this.videos,
  });

  @override
  State<BatchRenameScreen> createState() => _BatchRenameScreenState();
}

class _BatchRenameScreenState extends State<BatchRenameScreen> {
  late List<VideoItem> _orderedVideos;
  BatchSortField _sortField = BatchSortField.name;
  bool _sortAscending = true;

  final List<RenameOperationRule> _rules = [];
  List<RenamePreset> _presets = [];
  String? _selectedPresetId;

  bool _executing = false;
  int _activeTab = 0; // 0: المعاينة والملفات، 1: العمليات والقوالب

  @override
  void initState() {
    super.initState();
    _orderedVideos = List<VideoItem>.from(widget.videos);
    // Keep one dedicated TV-series naming rule as the primary naming pattern.
    _rules.add(_createSeriesRule());
    _applySort();
    _loadPresets();
  }

  Future<void> _loadPresets() async {
    final loaded = await SmartRenameService.loadPresets();
    if (!mounted) return;
    setState(() {
      _presets = loaded;
    });
  }

  void _applySort() {
    final list = List<VideoItem>.from(_orderedVideos);
    list.sort((a, b) {
      int cmp;
      switch (_sortField) {
        case BatchSortField.name:
          cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case BatchSortField.size:
          cmp = a.size.compareTo(b.size);
        case BatchSortField.date:
          cmp = a.modified.compareTo(b.modified);
        case BatchSortField.duration:
          cmp = a.duration.compareTo(b.duration);
      }
      return _sortAscending ? cmp : -cmp;
    });
    _orderedVideos = list;
  }

  void _setSort(BatchSortField field) {
    setState(() {
      if (_sortField == field) {
        _sortAscending = !_sortAscending;
      } else {
        _sortField = field;
        _sortAscending = true;
      }
      _applySort();
    });
  }

  RenameOperationRule _createSeriesRule() => RenameOperationRule(
        id: 'series_pattern_${DateTime.now().microsecondsSinceEpoch}',
        type: RenameOperationType.tvSeries,
      )..enabled = false;

  RenameOperationRule get _seriesRule {
    return _rules.firstWhere(
      (rule) => rule.type == RenameOperationType.tvSeries,
      orElse: () {
        final rule = _createSeriesRule();
        _rules.insert(0, rule);
        return rule;
      },
    );
  }

  void _applyPreset(RenamePreset preset) {
    setState(() {
      _selectedPresetId = preset.id;
      _rules
        ..clear()
        ..addAll(
          preset.rules.map(
            (r) => r.copyWith(
              id: '${r.id}_${DateTime.now().microsecondsSinceEpoch}_${_rules.length}',
            ),
          ),
        );
      if (!_rules.any((r) => r.type == RenameOperationType.tvSeries)) {
        _rules.insert(0, _createSeriesRule());
      }
    });
  }

  Future<void> _saveCurrentAsPresetDialog() async {
    if (_rules.where((r) => r.type != RenameOperationType.tvSeries).isEmpty &&
        _seriesRule.seriesName.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل اسماً أو أضف عملية قبل حفظ القالب.')),
      );
      return;
    }

    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حفظ قالب جديد'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'اسم القالب',
            hintText: 'مثال: Anime S01',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (name == null || name.isEmpty || !mounted) return;
    await SmartRenameService.saveCustomPreset(name, _rules);
    await _loadPresets();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم حفظ القالب "$name".')),
    );
  }

  void _addOperation(RenameOperationType type) {
    if (type == RenameOperationType.tvSeries &&
        _rules.any((r) => r.type == RenameOperationType.tvSeries)) {
      return;
    }
    final idx = _rules.length;
    final id = 'op_${type.name}_${DateTime.now().microsecondsSinceEpoch}_$idx';
    setState(() {
      _selectedPresetId = null;
      _rules.add(RenameOperationRule(id: id, type: type));
    });
  }

  Future<void> _showAddOperationSheet() async {
    final cs = Theme.of(context).colorScheme;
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
              Text(
                'إضافة عملية إعادة تسمية',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              for (final type in RenameOperationType.values.where(
                (type) => type != RenameOperationType.tvSeries ||
                    !_rules.any((r) => r.type == RenameOperationType.tvSeries),
              ))
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: Icon(_iconForType(type), color: cs.primary),
                  title: Text(_labelForType(type)),
                  subtitle: Text(
                    _descForType(type),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  onTap: () => Navigator.pop(ctx, type),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      _addOperation(chosen);
    }
  }

  Future<void> _confirmAndExecute(List<VideoRenamePreviewItem> previews) async {
    if (_executing) return;
    final executable = previews.where((p) => p.canExecute).toList();
    final conflicts = previews.where((p) => p.hasConflict).toList();

    if (executable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا توجد ملفات جاهزة للتسمية أو توجد تعارضات يجب حلها.'),
        ),
      );
      return;
    }

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد إعادة التسمية الجماعية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('سيتم تحديث ${executable.length} ملف/ملفات.'),
            if (conflicts.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'تنبيه: يوجد ${conflicts.length} ملف/ملفات بها تعارض أو خطأ وسيتم تخطيها حتى يتم إصلاحها.',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.error,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد التنفيذ'),
          ),
        ],
      ),
    );

    if (proceed != true || !mounted) return;
    setState(() => _executing = true);

    final lib = context.read<LibraryProvider>();
    final execResult = await SmartRenameService.executeBatch(previews);

    final finalVideos = <VideoItem>[];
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

    for (final v in _orderedVideos) {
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
    setState(() {
      _orderedVideos = finalVideos;
      _executing = false;
    });

    if (execResult.errors.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تمت تسمية ${execResult.successCount} وفشل ${execResult.failedCount}: ${execResult.errors.first}',
          ),
        ),
      );
    }

    Navigator.pop(context, finalVideos);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final previews = SmartRenameService.buildBatchPreview(
      videos: _orderedVideos,
      rules: _rules,
    );
    final readyCount = previews.where((p) => p.canExecute).length;
    final conflictCount = previews.where((p) => p.hasConflict).length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Batch Rename',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(
              '${_orderedVideos.length} ملفات محددة',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'حفظ كقالب',
            icon: const Icon(Symbols.bookmark_add_rounded),
            onPressed: _executing ? null : _saveCurrentAsPresetDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط القوالب الجاهزة والمحفوظة (Presets)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final preset in _presets) ...[
                  ChoiceChip(
                    label: Text(preset.name),
                    selected: _selectedPresetId == preset.id,
                    onSelected: _executing ? null : (_) => _applyPreset(preset),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),

          // Primary naming pattern: the series name is entered here, not as a Prefix operation.
          _buildNamingPatternCard(cs),

          // التبديل بين تبويب المعاينة/الملفات وتبويب العمليات
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Live Preview'),
                  icon: Icon(Symbols.preview_rounded, size: 18),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Operations'),
                  icon: Icon(Symbols.tune_rounded, size: 18),
                ),
              ],
              selected: {_activeTab},
              onSelectionChanged: (s) => setState(() => _activeTab = s.first),
            ),
          ),

          // شريط الترتيب
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Icon(Symbols.sort_rounded,
                      size: 16, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  _sortChip('الاسم', BatchSortField.name),
                  const SizedBox(width: 6),
                  _sortChip('الحجم', BatchSortField.size),
                  const SizedBox(width: 6),
                  _sortChip('التاريخ', BatchSortField.date),
                  const SizedBox(width: 6),
                  _sortChip('المدة', BatchSortField.duration),
                ],
              ),
            ),
          ),

          if (conflictCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.errorContainer.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Symbols.warning_rounded,
                        color: cs.onErrorContainer, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'يوجد $conflictCount تعارض/خطأ في الأسماء الجديدة.',
                        style: TextStyle(
                          color: cs.onErrorContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          Expanded(
            child: _activeTab == 0
                ? _buildPreviewList(cs, previews)
                : _buildOperationsEditor(cs),
          ),
        ],
      ),
      floatingActionButton: _activeTab == 1
          ? FloatingActionButton.extended(
              onPressed: _executing ? null : _showAddOperationSheet,
              icon: const Icon(Symbols.add_rounded),
              label: const Text('إضافة عملية'),
            )
          : null,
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
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _executing || readyCount == 0
                      ? null
                      : () => _confirmAndExecute(previews),
                  icon: _executing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onPrimary,
                          ),
                        )
                      : const Icon(Symbols.check_rounded),
                  label: Text('تطبيق ($readyCount)'),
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
    );
  }

  Widget _sortChip(String label, BatchSortField field) {
    final selected = _sortField == field;
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          if (selected) ...[
            const SizedBox(width: 4),
            Icon(
              _sortAscending
                  ? Symbols.arrow_upward_rounded
                  : Symbols.arrow_downward_rounded,
              size: 14,
            ),
          ],
        ],
      ),
      selected: selected,
      onSelected: _executing ? null : (_) => _setSort(field),
    );
  }

  Widget _buildPreviewList(
      ColorScheme cs, List<VideoRenamePreviewItem> previews) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
      itemCount: previews.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = previews[index];
        final isError = item.hasConflict;
        final isChanged = item.isChanged;

        Color borderColor = Colors.transparent;
        Color cardBg = cs.surfaceContainerHigh;
        if (isError) {
          borderColor = cs.error;
          cardBg = cs.errorContainer.withOpacity(0.25);
        } else if (isChanged) {
          borderColor = cs.primary.withOpacity(0.45);
        }

        String? statusMessage;
        if (item.validationError != null) {
          statusMessage = item.validationError;
        } else if (item.hasDuplicateInBatch) {
          statusMessage = 'اسم مكرر ضمن الدفعة المحددة.';
        } else if (item.existsOnDisk) {
          statusMessage = 'يوجد ملف آخر بنفس الاسم على الجهاز.';
        }

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        color: cs.onSecondaryContainer,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.oldFileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    isError
                        ? Symbols.error_rounded
                        : isChanged
                            ? Symbols.arrow_forward_rounded
                            : Symbols.remove_rounded,
                    size: 16,
                    color: isError
                        ? cs.error
                        : isChanged
                            ? cs.primary
                            : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.newFileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isError ? cs.error : cs.onSurface,
                        fontSize: 13.5,
                        fontWeight:
                            isChanged ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
              if (statusMessage != null) ...[
                const SizedBox(height: 6),
                Text(
                  statusMessage,
                  style: TextStyle(
                    color: cs.error,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildNamingPatternCard(ColorScheme cs) {
    final rule = _seriesRule;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Symbols.text_fields_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Naming Pattern',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                ),
                Text('الاسم الأساسي',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              key: ValueKey('series_name_${rule.id}'),
              initialValue: rule.seriesName,
              enabled: !_executing,
              decoration: const InputDecoration(
                labelText: 'اسم الفيلم أو المسلسل',
                hintText: 'مثال: Breaking Bad',
                prefixIcon: Icon(Symbols.edit_rounded),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => setState(() {
                rule.seriesName = value;
                rule.enabled = value.trim().isNotEmpty;
              }),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('season_${rule.id}'),
                    initialValue: rule.seasonNumber.toString().padLeft(2, '0'),
                    enabled: !_executing,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الموسم',
                      prefixText: 'S',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() =>
                        rule.seasonNumber = int.tryParse(value) ?? 1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('episode_${rule.id}'),
                    initialValue: rule.startEpisode.toString().padLeft(2, '0'),
                    enabled: !_executing,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'بداية الحلقة',
                      prefixText: 'E',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() =>
                        rule.startEpisode = int.tryParse(value) ?? 1),
                  ),
                ),
              ],
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('استخراج أرقام الحلقات من الأسماء الأصلية إن أمكن',
                  style: TextStyle(fontSize: 12)),
              value: rule.extractExistingEpisode,
              onChanged: _executing
                  ? null
                  : (value) => setState(() =>
                      rule.extractExistingEpisode = value ?? false),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Symbols.visibility_rounded, color: cs.primary, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${rule.seriesName.trim().isEmpty ? 'اسم العمل' : rule.seriesName.trim()} - S${rule.seasonNumber.toString().padLeft(2, '0')}E${rule.startEpisode.toString().padLeft(2, '0')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text('.ext', style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'يُحافظ التطبيق على امتداد كل ملف الأصلي تلقائياً. لا تضف Prefix بالاسم نفسه مرة أخرى.',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOperationsEditor(ColorScheme cs) {
    final editableRules = _rules
        .where((rule) => rule.type != RenameOperationType.tvSeries)
        .toList();
    if (editableRules.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.auto_fix_normal_rounded,
                  size: 48, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                'لم يتم إضافة أي عملية بعد',
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اختر قالباً من الأعلى أو اضغط "إضافة عملية" لبناء سلسلة التعديلات.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 92),
      itemCount: editableRules.length,
      onReorder: (oldIndex, newIndex) {
        setState(() {
          var target = newIndex;
          if (target > oldIndex) target -= 1;
          final moved = editableRules.removeAt(oldIndex);
          editableRules.insert(target, moved);
          final series = _rules.where((r) => r.type == RenameOperationType.tvSeries).toList();
          _rules..clear()..addAll(series)..addAll(editableRules);
        });
      },
      itemBuilder: (context, index) {
        final rule = editableRules[index];
        return Card(
          key: ValueKey(rule.id),
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Symbols.drag_handle_rounded, size: 20),
                    const SizedBox(width: 8),
                    Icon(_iconForType(rule.type),
                        size: 20, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _labelForType(rule.type),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Switch(
                      value: rule.enabled,
                      onChanged: (v) => setState(() => rule.enabled = v),
                    ),
                    IconButton(
                      icon: Icon(Symbols.delete_outline_rounded,
                          color: cs.error, size: 20),
                      onPressed: () => setState(() => _rules.remove(rule)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildRuleFields(cs, rule),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRuleFields(ColorScheme cs, RenameOperationRule rule) {
    switch (rule.type) {
      case RenameOperationType.addPrefix:
      case RenameOperationType.addSuffix:
        return TextFormField(
          initialValue: rule.text,
          decoration: InputDecoration(
            labelText: rule.type == RenameOperationType.addPrefix
                ? 'البادئة'
                : 'اللاحقة',
            isDense: true,
          ),
          onChanged: (v) => setState(() => rule.text = v),
        );

      case RenameOperationType.remove:
        return Column(
          children: [
            TextFormField(
              initialValue: rule.text,
              decoration: const InputDecoration(
                labelText: 'النص المراد حذفه',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.text = v),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('مطابقة حالة الأحرف', style: TextStyle(fontSize: 12.5)),
              value: rule.caseSensitive,
              onChanged: (v) =>
                  setState(() => rule.caseSensitive = v ?? false),
            ),
          ],
        );

      case RenameOperationType.replace:
      case RenameOperationType.regex:
        return Column(
          children: [
            TextFormField(
              initialValue: rule.text,
              decoration: InputDecoration(
                labelText: rule.type == RenameOperationType.regex
                    ? 'نمط Regex'
                    : 'البحث عن',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.text = v),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: rule.replacement,
              decoration: const InputDecoration(
                labelText: 'الاستبدال بـ',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.replacement = v),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('مطابقة حالة الأحرف', style: TextStyle(fontSize: 12.5)),
              value: rule.caseSensitive,
              onChanged: (v) =>
                  setState(() => rule.caseSensitive = v ?? false),
            ),
          ],
        );

      case RenameOperationType.insert:
        return Column(
          children: [
            TextFormField(
              initialValue: rule.text,
              decoration: const InputDecoration(
                labelText: 'النص المراد إدراجه',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.text = v),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: rule.insertIndex.toString(),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'الموضع (رقم الحرف)',
                isDense: true,
              ),
              onChanged: (v) => setState(
                  () => rule.insertIndex = int.tryParse(v) ?? 0),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('العد من النهاية', style: TextStyle(fontSize: 12.5)),
              value: rule.fromEnd,
              onChanged: (v) => setState(() => rule.fromEnd = v ?? false),
            ),
          ],
        );

      case RenameOperationType.numbering:
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: rule.startNumber.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'رقم البداية',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(
                        () => rule.startNumber = int.tryParse(v) ?? 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: rule.digits.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'عدد الخانات (1-6)',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(
                        () => rule.digits = (int.tryParse(v) ?? 2).clamp(1, 6)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: rule.separator,
              decoration: const InputDecoration(
                labelText: 'الفاصل',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.separator = v),
            ),
            const SizedBox(height: 8),
            SegmentedButton<NumberPosition>(
              segments: const [
                ButtonSegment(
                    value: NumberPosition.suffix, label: Text('في النهاية')),
                ButtonSegment(
                    value: NumberPosition.prefix, label: Text('في البداية')),
              ],
              selected: {rule.numberPosition},
              onSelectionChanged: (s) =>
                  setState(() => rule.numberPosition = s.first),
            ),
          ],
        );

      case RenameOperationType.changeCase:
        return DropdownButtonFormField<CaseStyle>(
          value: rule.caseStyle,
          decoration: const InputDecoration(
            labelText: 'نمط الحالة',
            isDense: true,
          ),
          items: const [
            DropdownMenuItem(value: CaseStyle.title, child: Text('Title Case')),
            DropdownMenuItem(value: CaseStyle.upper, child: Text('UPPERCASE')),
            DropdownMenuItem(value: CaseStyle.lower, child: Text('lowercase')),
            DropdownMenuItem(
                value: CaseStyle.sentence, child: Text('Sentence case')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => rule.caseStyle = v);
          },
        );

      case RenameOperationType.trimSpaces:
        return Column(
          children: [
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('دمج المسافات المتكررة وإزالة الزوائد',
                  style: TextStyle(fontSize: 12.5)),
              value: rule.collapseMultipleSpaces,
              onChanged: (v) =>
                  setState(() => rule.collapseMultipleSpaces = v ?? true),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('تحويل النقاط والشرطات السفلية (._) إلى مسافة',
                  style: TextStyle(fontSize: 12.5)),
              value: rule.replaceDotsAndUnderscores,
              onChanged: (v) =>
                  setState(() => rule.replaceDotsAndUnderscores = v ?? false),
            ),
          ],
        );

      case RenameOperationType.metadataTokens:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              initialValue: rule.pattern,
              decoration: const InputDecoration(
                labelText: 'النمط بالرموز',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.pattern = v),
            ),
            const SizedBox(height: 6),
            Text(
              'الرموز المتاحة: {name} {folder} {date} {size} {duration} {season} {episode}',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
        );

      case RenameOperationType.dateAndTime:
        return DropdownButtonFormField<DateSourceMode>(
          value: rule.dateMode,
          decoration: const InputDecoration(
            labelText: 'مصدر التاريخ/الوقت',
            isDense: true,
          ),
          items: const [
            DropdownMenuItem(
                value: DateSourceMode.fileModified,
                child: Text('تاريخ تعديل الملف')),
            DropdownMenuItem(
                value: DateSourceMode.currentDate,
                child: Text('التاريخ الحالي (YYYY-MM-DD)')),
            DropdownMenuItem(
                value: DateSourceMode.currentDateTime,
                child: Text('التاريخ والوقت الحالي')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => rule.dateMode = v);
          },
        );

      case RenameOperationType.tvSeries:
        return Column(
          children: [
            TextFormField(
              initialValue: rule.seriesName,
              decoration: const InputDecoration(
                labelText: 'اسم المسلسل (مثال: Breaking Bad)',
                isDense: true,
              ),
              onChanged: (v) => setState(() => rule.seriesName = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: rule.seasonNumber.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'رقم الموسم',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(
                        () => rule.seasonNumber = int.tryParse(v) ?? 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: rule.startEpisode.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'رقم البداية',
                      isDense: true,
                    ),
                    onChanged: (v) => setState(
                        () => rule.startEpisode = int.tryParse(v) ?? 1),
                  ),
                ),
              ],
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('استخراج أرقام الحلقات الموجودة إن وُجدت',
                  style: TextStyle(fontSize: 12.5)),
              value: rule.extractExistingEpisode,
              onChanged: (v) =>
                  setState(() => rule.extractExistingEpisode = v ?? true),
            ),
          ],
        );
    }
  }

  IconData _iconForType(RenameOperationType type) {
    switch (type) {
      case RenameOperationType.addPrefix:
      case RenameOperationType.addSuffix:
        return Symbols.text_fields_rounded;
      case RenameOperationType.replace:
        return Symbols.find_replace_rounded;
      case RenameOperationType.remove:
        return Symbols.backspace_rounded;
      case RenameOperationType.insert:
        return Symbols.add_box_rounded;
      case RenameOperationType.numbering:
        return Symbols.format_list_numbered_rounded;
      case RenameOperationType.changeCase:
        return Symbols.match_case_rounded;
      case RenameOperationType.trimSpaces:
        return Symbols.cleaning_services_rounded;
      case RenameOperationType.regex:
        return Symbols.code_rounded;
      case RenameOperationType.metadataTokens:
        return Symbols.data_object_rounded;
      case RenameOperationType.dateAndTime:
        return Symbols.schedule_rounded;
      case RenameOperationType.tvSeries:
        return Symbols.live_tv_rounded;
    }
  }

  String _labelForType(RenameOperationType type) {
    switch (type) {
      case RenameOperationType.addPrefix:
        return 'Add Prefix';
      case RenameOperationType.addSuffix:
        return 'Add Suffix';
      case RenameOperationType.replace:
        return 'Replace';
      case RenameOperationType.remove:
        return 'Remove';
      case RenameOperationType.insert:
        return 'Insert';
      case RenameOperationType.numbering:
        return 'Numbering';
      case RenameOperationType.changeCase:
        return 'Change Case';
      case RenameOperationType.trimSpaces:
        return 'Trim Spaces';
      case RenameOperationType.regex:
        return 'Regex';
      case RenameOperationType.metadataTokens:
        return 'Metadata Tokens';
      case RenameOperationType.dateAndTime:
        return 'Date and Time';
      case RenameOperationType.tvSeries:
        return 'TV Series (S01E01)';
    }
  }

  String _descForType(RenameOperationType type) {
    switch (type) {
      case RenameOperationType.addPrefix:
        return 'إضافة نص في بداية اسم الملف';
      case RenameOperationType.addSuffix:
        return 'إضافة نص في نهاية اسم الملف';
      case RenameOperationType.replace:
        return 'استبدال نص محدد بنص آخر';
      case RenameOperationType.remove:
        return 'حذف نص أو مقطع من الاسم';
      case RenameOperationType.insert:
        return 'إدراج نص عند موضع محدد';
      case RenameOperationType.numbering:
        return 'ترقيم تلقائي مع البداية وعدد الخانات';
      case RenameOperationType.changeCase:
        return 'تحويل حالة الأحرف';
      case RenameOperationType.trimSpaces:
        return 'تنظيف المسافات والفواصل الزائدة';
      case RenameOperationType.regex:
        return 'بحث واستبدال باستخدام التعبيرات النمطية';
      case RenameOperationType.metadataTokens:
        return 'استخدام رموز البيانات الوصفية والملف';
      case RenameOperationType.dateAndTime:
        return 'إلحاق التاريخ أو الوقت';
      case RenameOperationType.tvSeries:
        return 'تنسيق الحلقات بنمط Series - S01E01';
    }
  }
}
