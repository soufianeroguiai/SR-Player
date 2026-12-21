/// مقارنة طبيعية للأسماء: "Ep2" قبل "Ep10" ولا تتأثر بحالة الأحرف.
int naturalCompare(String a, String b) {
  final re = RegExp(r'\d+|\D+');
  final ta = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final tb = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  final n = ta.length < tb.length ? ta.length : tb.length;
  for (var i = 0; i < n; i++) {
    final x = ta[i], y = tb[i];
    final xd = x.codeUnitAt(0) >= 48 && x.codeUnitAt(0) <= 57;
    final yd = y.codeUnitAt(0) >= 48 && y.codeUnitAt(0) <= 57;
    int r;
    if (xd && yd) {
      final xs = x.replaceFirst(RegExp(r'^0+'), '');
      final ys = y.replaceFirst(RegExp(r'^0+'), '');
      r = xs.length != ys.length
          ? xs.length.compareTo(ys.length)
          : xs.compareTo(ys);
    } else {
      r = x.compareTo(y);
    }
    if (r != 0) return r;
  }
  return ta.length.compareTo(tb.length);
}
