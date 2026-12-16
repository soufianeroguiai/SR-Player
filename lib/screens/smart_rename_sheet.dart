import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../services/smart_rename_service.dart';
import '../l10n/smart_rename_strings.dart';
import 'settings/settings_widgets.dart';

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
    final str = SmartRenameStrings.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isPlayingThisFile =
        context.watch<PlayerProvider>().currentVideo?.path == widget.video.path;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: str.title,
                subtitle: str.subtitle,
                icon: Symbols.auto_fix_high_rounded,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الاسم الحالي + المعاينة: مجموعة متصلة
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                          bottom: Radius.circular(8),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str.currentName,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.video.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                TextStyle(color: cs.onSurface, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                          bottom: Radius.circular(28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Symbols.preview_rounded,
                              color: cs.onPrimaryContainer, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  str.preview,
                                  style: TextStyle(
                                    color: cs.onPrimaryContainer
                                        .withValues(alpha: 0.75),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _previewFileName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: cs.onPrimaryContainer,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // حقل الاسم الجديد + الامتداد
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
                              labelText: str.newName,
                              hintText: _originalBase,
                              errorText: _errorText,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsetsDirectional
                                  .fromSTEB(22, 16, 8, 16),
                              suffixIcon: _nameController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Symbols.close_rounded,
                                          size: 18),
                                      onPressed: _submitting
                                          ? null
                                          : () => _nameController.clear(),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          height: 56,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cs.tertiaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '.${_activeExt.toUpperCase()}',
                            style: TextStyle(
                              color: cs.onTertiaryContainer,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // اقتراحات ذكية
                    if (_suggestions.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Padding(
                        padding:
                            const EdgeInsetsDirectional.only(start: 4, bottom: 8),
                        child: Text(
                          str.suggestions,
                          style: TextStyle(
                            color: cs.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _suggestions.map((sug) {
                          final selected = _nameController.text.trim() == sug;
                          return ChoiceChip(
                            showCheckmark: false,
                            shape: const StadiumBorder(),
                            side: BorderSide.none,
                            backgroundColor: cs.surfaceContainerHigh,
                            selectedColor: cs.primary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 8),
                            label: Text(
                              sug,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected ? cs.onPrimary : cs.onSurface,
                              ),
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

                    if (isPlayingThisFile) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cs.tertiaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(Symbols.info_rounded,
                                size: 20, color: cs.onTertiaryContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                str.playingNotice,
                                style: TextStyle(
                                  color: cs.onTertiaryContainer,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // الخيارات المتقدمة
                    const SizedBox(height: 16),
                    Material(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      clipBehavior: Clip.antiAlias,
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeInOut,
                        alignment: Alignment.topCenter,
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () => setState(
                                  () => _advancedOpen = !_advancedOpen),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 56),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 8),
                                  child: Row(
                                    children: [
                                      Icon(Symbols.tune_rounded,
                                          size: 22,
                                          color: cs.onSurfaceVariant),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          str.advanced,
                                          style: TextStyle(
                                            color: cs.onSurface,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      AnimatedRotation(
                                        turns: _advancedOpen ? 0.5 : 0,
                                        duration:
                                            const Duration(milliseconds: 260),
                                        child: Icon(
                                            Symbols.expand_more_rounded,
                                            color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (_advancedOpen)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                child: TextField(
                                  controller: _extController,
                                  enabled: !_submitting,
                                  decoration: InputDecoration(
                                    labelText:
                                        str.extensionLabel(_originalExt),
                                    fillColor: cs.surfaceContainerHighest,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed:
                                _submitting ? null : () => Navigator.pop(context),
                            style: TextButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                            child: Text(str.cancel),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: _submitting ? null : _submit,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600),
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
                                : Text(str.rename),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
