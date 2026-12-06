import 'dart:convert';
import 'dart:io';

class LrcLine {
  final Duration time;
  final String text;
  const LrcLine(this.time, this.text);
}

/// كلمات أغنية: [synced] = true إذا كانت الأسطر مؤرَّخة بالوقت (LRC).
class Lyrics {
  final List<LrcLine> lines;
  final bool synced;
  const Lyrics(this.lines, this.synced);

  /// فهرس السطر الحالي عند الموضع [pos] (-1 قبل أول سطر).
  int indexAt(Duration pos) {
    if (!synced || lines.isEmpty) return -1;
    var lo = 0;
    var hi = lines.length - 1;
    var ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time <= pos) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }
}

/// يقرأ ملف `.lrc` الموضوع بجانب الأغنية (بنفس الاسم) ويحلّله.
class LrcParser {
  static final _stamp = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
  static final _offset =
      RegExp(r'^\[offset:\s*(-?\d+)\s*\]', caseSensitive: false);
  static final _metaTag = RegExp(r'^\[[A-Za-z#]+:.*\]$');

  static Future<Lyrics?> loadFor(String songPath) async {
    final dot = songPath.lastIndexOf('.');
    final slash = songPath.lastIndexOf('/');
    final base = dot > slash ? songPath.substring(0, dot) : songPath;
    for (final ext in const ['.lrc', '.LRC', '.Lrc']) {
      final f = File('$base$ext');
      try {
        if (await f.exists()) {
          var text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
          if (text.startsWith('\uFEFF')) text = text.substring(1);
          final r = parse(text);
          if (r != null) return r;
        }
      } catch (_) {}
    }
    return null;
  }

  static Lyrics? parse(String content) {
    var offsetMs = 0;
    final timed = <({int ms, String text})>[];
    final plain = <String>[];

    for (final raw in content.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      final off = _offset.firstMatch(line);
      if (off != null) {
        offsetMs = int.tryParse(off.group(1)!) ?? 0;
        continue;
      }

      final stamps = _stamp.allMatches(line).toList();
      if (stamps.isEmpty) {
        if (_metaTag.hasMatch(line)) continue; // [ti:..] [ar:..] ...
        plain.add(line);
        continue;
      }

      final text = line.substring(stamps.last.end).trim();
      for (final m in stamps) {
        final mm = int.parse(m.group(1)!);
        final ss = int.parse(m.group(2)!);
        final frac = m.group(3);
        var ms = 0;
        if (frac != null) {
          final v = int.parse(frac);
          ms = frac.length == 1 ? v * 100 : (frac.length == 2 ? v * 10 : v);
        }
        timed.add((ms: (mm * 60 + ss) * 1000 + ms, text: text));
      }
    }

    if (timed.isNotEmpty) {
      timed.sort((a, b) => a.ms.compareTo(b.ms));
      return Lyrics([
        for (final t in timed)
          LrcLine(
            Duration(
                milliseconds: (t.ms - offsetMs).clamp(0, 1 << 31).toInt()),
            t.text,
          ),
      ], true);
    }
    if (plain.isNotEmpty) {
      return Lyrics([for (final p in plain) LrcLine(Duration.zero, p)], false);
    }
    return null;
  }
}
