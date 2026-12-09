import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

/// نافذة إدخال رابط. ترجع الرابط الصالح أو null عند الإلغاء، وتحفظ آخر 8 روابط.
Future<String?> showStreamUrlDialog(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  final history = prefs.getStringList(_kHistoryKey) ?? <String>[];
  if (!context.mounted) return null;
  final s = StreamStrings.of(context);
  final ctrl = TextEditingController();
  String? error;

  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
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

      return AlertDialog(
        title: Text(s.title),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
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
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.content_paste_rounded),
                    tooltip: s.paste,
                    onPressed: () async {
                      final d = await Clipboard.getData(Clipboard.kTextPlain);
                      final t = d?.text?.trim();
                      if (t != null && t.isNotEmpty) fill(t);
                    },
                  ),
                ),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(s.recent, style: Theme.of(ctx).textTheme.labelLarge),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 160),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final h in history.take(5))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.history_rounded, size: 20),
                          title: Text(h,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr),
                          onTap: () => fill(h),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(onPressed: submit, child: Text(s.play)),
        ],
      );
    }),
  );

  if (result != null) {
    final list = [result, ...history.where((h) => h != result)].take(8).toList();
    await prefs.setStringList(_kHistoryKey, list);
  }
  return result;
}
