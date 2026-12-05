/// Tiện ích so khớp chép chính tả.
final _punct = RegExp(r'''[，。！？、；：“”‘’（）《》…—「」『』\-,.!?;:"'()\s]''');

String stripPunct(String s) => s.replaceAll(_punct, '');

const _tones = {
  'āáǎà': 'a', 'ēéěè': 'e', 'īíǐì': 'i', 'ōóǒò': 'o', 'ūúǔù': 'u', 'ǖǘǚǜü': 'v',
};

/// "Shēngchǎnxiàn" -> "shengchanxian" (bỏ dấu thanh, khoảng trắng, số)
String plainPinyin(String s) {
  var out = s.toLowerCase();
  _tones.forEach((k, v) {
    for (final ch in k.split('')) {
      out = out.replaceAll(ch, v);
    }
  });
  return out.replaceAll(RegExp(r'[^a-z]'), '');
}

/// Đúng nếu gõ đúng chữ (bỏ qua dấu câu, hoa/thường) hoặc đúng pinyin (không cần dấu thanh).
bool dictationOk(String guess, String target, {String reading = ''}) {
  final g = stripPunct(guess).toLowerCase();
  final t = stripPunct(target).toLowerCase();
  if (g.isEmpty) return false;
  if (g == t) return true;
  if (reading.isNotEmpty && plainPinyin(guess) == plainPinyin(reading) && plainPinyin(guess).isNotEmpty) return true;
  return false;
}

/// Đánh dấu từng ký tự (tiếng Trung) / từng từ (tiếng Anh) của đáp án:
/// true nếu người học gõ đúng theo thứ tự (so khớp dãy con chung dài nhất).
List<MapEntry<String, bool>> diffUnits(String guess, String target, {required bool zh}) {
  List<String> units(String s) => zh
      ? stripPunct(s).split('')
      : s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final g = units(guess);
  final t = units(target);
  final m = g.length, n = t.length;
  final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      dp[i][j] = g[i - 1] == t[j - 1] ? dp[i - 1][j - 1] + 1 : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
    }
  }
  final ok = List.filled(n, false);
  var i = m, j = n;
  while (i > 0 && j > 0) {
    if (g[i - 1] == t[j - 1]) {
      ok[j - 1] = true;
      i--;
      j--;
    } else if (dp[i - 1][j] >= dp[i][j - 1]) {
      i--;
    } else {
      j--;
    }
  }
  return [for (var k = 0; k < n; k++) MapEntry(t[k], ok[k])];
}
