import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../services/smart_rename_service.dart';

/// يعرض لوحة Smart Rename لملف فيديو واحد فقط.
/// يعيد [VideoItem] المحدّث عند نجاح إعادة التسمية، أو null عند الإلغاء.
Future<VideoItem?> showSmartRenameSheet(
  BuildContext context, {
  required VideoItem video,
}) {
  return showModalBottomSheet<VideoItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _SmartRenameSheet(video: video),
  );
}

class _SmartRenameSheet extends StatefulWidget {
  final VideoItem video;
  const _SmartRenameSheet({required this.video});

  @override
  State<_SmartRenameSheet> createState() => _SmartRenameSheetState();
}

class _SmartRenameSheetState extends State<_SmartRenameSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _extController;
  late final String _originalExt;
  late final String _originalBase;
  late final List<String> _suggestions;

  bool _advancedOpen = false;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final rawName = widget.video.name.trim();
    final dotIdx = rawName.lastIndexOf('.');
    if (dotIdx > 0 && dotIdx < rawName.length - 1) {
      _originalBase = rawName.substring(0, dotIdx);
      _originalExt = rawName.substring(dotIdx + 1).toLowerCase();
    } else {
      _originalBase = rawName;
      _originalExt = widget.video.extension.toLowerCase();
    }

    _nameController = TextEditingController(text: _originalBase)
      ..addListener(() {
        if (_errorText != null) {
          setState(() => _errorText = null);
        } else {
          setState(() {});
        }
      });
    _extController = TextEditingController(text: _originalExt)
      ..addListener(() => setState(() {}));

    _suggestions = SmartRenameService.buildSmartSuggestions(widget.video);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _extController.dispose();
    super.dispose();
  }

  String get _activeExt {
    final custom = _extController.text.trim().replaceFirst('.', '').toLowerCase();
    return custom.isNotEmpty ? custom : _originalExt;
  }

  String get _previewFileName {
    final base = _nameController.text.trim();
    if (base.isEmpty) return '—.$_activeExt';
    return '$base.$_activeExt';
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final newBase = _nameController.text.trim();
    final validationError = SmartRenameService.validateBaseName(newBase);
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    setState(() => _submitting = true);

    final playerProv = context.read<PlayerProvider>();
    final libProv = context.read<LibraryProvider>();
    final isCurrentlyPlayingFile =
        playerProv.currentVideo?.path == widget.video.path;

    // إذا كان الملف قيد التشغيل في جلسة المشغل، نوقف/نغلق الجلسة بأمان قبل إعادة التسمية
    if (isCurrentlyPlayingFile) {
      try {
        playerProv.player?.pause();
      } catch (_) {}
      playerProv.closePlayer();
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    final result = await SmartRenameService.renameSingleVideo(
      video: widget.video,
      newBaseName: newBase,
      forcedExtension: _activeExt,
    );

    if (!mounted) return;
    if (!result.ok || result.newVideo == null) {
      setState(() {
        _submitting = false;
        _errorText = result.message;
      });
      return;
    }

    final migrated = await libProv.migratePath(
      widget.video.path,
      result.newVideo!.path,
      updatedItem: result.newVideo,
    );

    if (!mounted) return;
    Navigator.pop(context, migrated ?? result.newVideo);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isPlayingThisFile =
        context.watch<PlayerProvider>().currentVideo?.path == widget.video.path;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Symbols.auto_fix_high_rounded,
                      color: cs.onPrimaryContainer, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rename Video',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                      ),
                      Text(
                        'Smart Rename',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // عرض الاسم الحالي
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current name',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.video.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // حقل الاسم الجديد + الامتداد الثابت افتراضياً
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    autofocus: true,
                    enabled: !_submitting,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'New name',
                      hintText: _originalBase,
                      errorText: _errorText,
                      filled: true,
                      fillColor: cs.surfaceContainerHighest.withOpacity(0.55),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      suffixIcon: _nameController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Symbols.close_rounded, size: 18),
                              onPressed: _submitting
                                  ? null
                                  : () => _nameController.clear(),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '.${_activeExt.toUpperCase()}',
                    style: TextStyle(
                      color: cs.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),

            // اقتراحات ذكية مستخرجة من بيانات الملف
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Smart suggestions',
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _suggestions.map((sug) {
                  final selected = _nameController.text.trim() == sug;
                  return ChoiceChip(
                    label: Text(
                      sug,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: selected,
                    onSelected: _submitting
                        ? null
                        : (_) {
                            _nameController.text = sug;
                            _nameController.selection =
                                TextSelection.fromPosition(
                              TextPosition(offset: sug.length),
                            );
                          },
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 12),

            // معاينة الاسم النهائي قبل التنفيذ
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withOpacity(0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.primary.withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  Icon(Symbols.preview_rounded, color: cs.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preview',
                          style: TextStyle(
                            color: cs.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _previewFileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (isPlayingThisFile) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cs.tertiaryContainer.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Symbols.info_rounded,
                        size: 18, color: cs.onTertiaryContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الملف قيد التشغيل حالياً؛ سيتم إيقاف جلسة المشغل بأمان قبل إعادة التسمية.',
                        style: TextStyle(
                          color: cs.onTertiaryContainer,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // قسم Advanced للإعدادات الإضافية عند الحاجة
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _advancedOpen = !_advancedOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Icon(Symbols.tune_rounded,
                        size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text(
                      'Advanced',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      _advancedOpen
                          ? Symbols.expand_less_rounded
                          : Symbols.expand_more_rounded,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (_advancedOpen) ...[
              const SizedBox(height: 6),
              TextField(
                controller: _extController,
                enabled: !_submitting,
                decoration: InputDecoration(
                  labelText: 'Extension (default: $_originalExt)',
                  filled: true,
                  fillColor: cs.surfaceContainerHighest.withOpacity(0.45),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _submitting ? null : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    child: _submitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.onPrimary,
                            ),
                          )
                        : const Text('Rename'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
