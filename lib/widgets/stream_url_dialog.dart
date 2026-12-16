import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/settings/settings_widgets.dart';
import '../l10n/stream_strings.dart';

const String _kHistoryKey = 'stream_url_history';

/// يقبل http/https/rtsp/rtmp وما شابه، ويرجع null لأي نص آخر.
Uri? parseStreamUrl(String raw) {
  final u = Uri.tryParse(raw.trim());
  if (u == null || !u.hasScheme || u.host.isEmpty) return null;
  const ok = {'http', 'https', 'rtsp', 'rtmp', 'rtmps', 'rtp', 'udp', 'mms', 'mmsh'};
  return ok.contains(u.scheme.toLowerCase()) ? u : null;
}

/// اسم العرض: آخر جزء من المسار (بدون ترميز)، وإلا اسم المضيف.
String streamDisplayName(Uri uri) {
  var name = '';
  if (uri.pathSegments.isNotEmpty) {
    name = uri.pathSegments.last;
    try {
      name = Uri.decodeComponent(name);
    } catch (_) {}
  }
  return name.isEmpty ? uri.host : name;
}

/// ورقة إدخال رابط بنمط Material 3 Expressive.
/// ترجع الرابط الصالح أو null عند الإلغاء، وتحفظ آخر 8 روابط.
Future<String?> showStreamUrlDialog(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final history = prefs.getStringList(_kHistoryKey) ?? <String>[];
  if (!context.mounted) return null;
  final s = StreamStrings.of(context);
  final ctrl = TextEditingController();
  String? error;

  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      final cs = Theme.of(ctx).colorScheme;

      void fill(String text) {
        ctrl.text = text;
        ctrl.selection = TextSelection.collapsed(offset: text.length);
        setS(() => error = null);
      }

      void submit() {
        final u = parseStreamUrl(ctrl.text);
        if (u == null) {
          setS(() => error = s.invalidUrl);
          return;
        }
        Navigator.pop(ctx, u.toString());
      }

      final recent = history.take(5).toList();

      return SafeArea(
        child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHeader(title: s.title, icon: Symbols.link_rounded),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    textDirection: TextDirection.ltr,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => submit(),
                    onChanged: (_) {
                      if (error != null) setS(() => error = null);
                    },
                    decoration: InputDecoration(
                      hintText: s.hint,
                      errorText: error,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                          22, 18, 8, 18),
                      suffixIcon: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: IconButton.filledTonal(
                          icon: const Icon(Symbols.content_paste_rounded,
                              size: 20),
                          tooltip: s.paste,
                          onPressed: () async {
                            final d =
                                await Clipboard.getData(Clipboard.kTextPlain);
                            final t = d?.text?.trim();
                            if (t != null && t.isNotEmpty) fill(t);
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                if (recent.isNotEmpty) ...[
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(28, 20, 24, 8),
                    child: Text(
                      s.recent,
                      style: TextStyle(
                        color: cs.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < recent.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                                bottom: i == recent.length - 1 ? 0 : 3),
                            child: Material(
                              color: cs.surfaceContainerHigh,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(i == 0 ? 24 : 8),
                                bottom: Radius.circular(
                                    i == recent.length - 1 ? 24 : 8),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => fill(recent[i]),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 56),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: cs.surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                          child: Icon(Symbols.history_rounded,
                                              size: 19,
                                              color: cs.onSurfaceVariant),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Text(
                                            recent[i],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textDirection: TextDirection.ltr,
                                            style: TextStyle(
                                                color: cs.onSurface,
                                                fontSize: 14),
                                          ),
                                        ),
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
                ],
                const SizedBox(height: 8),
                SheetActions(
                  cancelLabel: s.cancel,
                  confirmLabel: s.play,
                  onCancel: () => Navigator.pop(ctx),
                  onConfirm: submit,
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );

  if (result != null) {
    final list = [result, ...history.where((h) => h != result)].take(8).toList();
    await prefs.setStringList(_kHistoryKey, list);
  }
  return result;
}
