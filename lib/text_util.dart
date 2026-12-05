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

const _toneOf = {
  'ā': 1, 'á': 2, 'ǎ': 3, 'à': 4, 'ē': 1, 'é': 2, 'ě': 3, 'è': 4, 'ī': 1, 'í': 2, 'ǐ': 3, 'ì': 4,
  'ō': 1, 'ó': 2, 'ǒ': 3, 'ò': 4, 'ū': 1, 'ú': 2, 'ǔ': 3, 'ù': 4, 'ǖ': 1, 'ǘ': 2, 'ǚ': 3, 'ǜ': 4,
};

/// Dãy thanh điệu theo thứ tự: "xiémiàn" hoặc "xie2mian4" -> [2, 4] (bỏ thanh nhẹ).
List<int> toneSeq(String s) {
  final out = <int>[];
  for (final ch in s.toLowerCase().split('')) {
    final t = _toneOf[ch] ?? int.tryParse(ch);
    if (t != null && t >= 1 && t <= 4) out.add(t);
  }
  return out;
}

/// Kiểm tra pinyin gõ vào: đúng chữ cái, và (nếu strict) đúng thanh điệu.
/// Chấp nhận dấu thanh (xiémiàn) hoặc số (xie2mian4), có/không khoảng trắng, ü = v.
bool pinyinOk(String guess, String answer, {bool strict = true}) {
  final g = plainPinyin(guess), a = plainPinyin(answer);
  if (g.isEmpty || g != a) return false;
  if (!strict) return true;
  return toneSeq(guess).join() == toneSeq(answer).join();
}

// ---------- Tách âm tiết pinyin (để tô màu theo thanh) ----------
const _initialsPy = ['zh', 'ch', 'sh', 'b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', 'h', 'j', 'q', 'x', 'r', 'z', 'c', 's', 'y', 'w'];
const _finalsPy = [
  'iang', 'iong', 'uang', 'ueng', 'ang', 'eng', 'ing', 'ong', 'ian', 'iao', 'uai', 'uan', 'van', 'ai', 'ei', 'ao', 'ou', 'an', 'en', 'er',
  'ia', 'ie', 'iu', 'in', 'ua', 'uo', 'ui', 'un', 've', 'vn', 'ue', 'a', 'o', 'e', 'i', 'u', 'v', 'r',
];

/// Một âm tiết: chữ gốc + thanh (1-4, 5 = thanh nhẹ, 0 = không phải pinyin).
class PySyl {
  final String text;
  final int tone;
  const PySyl(this.text, this.tone);
}

String _plainChar(String ch) {
  final p = plainPinyin(ch);
  return p.isEmpty ? ch.toLowerCase() : p;
}

/// "xiémiàn" -> [xié(2), miàn(4)]; giữ nguyên khoảng trắng, dấu câu (tone 0).
List<PySyl> splitPinyin(String s) {
  final chars = s.split('');
  final plain = chars.map(_plainChar).join();
  // plain có cùng độ dài với chars (mỗi nguyên âm có dấu -> 1 chữ cái)
  if (plain.length != chars.length) return [PySyl(s, 0)];
  final out = <PySyl>[];
  var i = 0;
  bool isVowel(int k) => k < plain.length && 'aeiouv'.contains(plain[k]);
  int matchAt(int k) {
    // trả về độ dài âm tiết hợp lệ dài nhất tại k (có xét chữ sau)
    for (final ini in [..._initialsPy, '']) {
      if (!plain.startsWith(ini, k)) continue;
      final cands = <int>[];
      for (final fin in _finalsPy) {
        if (plain.startsWith(fin, k + ini.length)) cands.add(ini.length + fin.length);
      }
      cands.sort((a, b) => b.compareTo(a));
      for (final len in cands) {
        // không cắt "n"/"g" của âm sau: nếu chữ kế tiếp là nguyên âm thì thử ngắn hơn
        final end = k + len;
        final digitOk = end < plain.length && RegExp(r'[1-5]').hasMatch(plain[end]);
        if (end >= plain.length || !isVowel(end) || digitOk || len == cands.last) return len;
      }
    }
    return 0;
  }

  final buf = StringBuffer();
  void flushOther() {
    if (buf.isNotEmpty) {
      out.add(PySyl(buf.toString(), 0));
      buf.clear();
    }
  }

  while (i < chars.length) {
    final len = RegExp(r'[a-z]').hasMatch(plain[i]) ? matchAt(i) : 0;
    if (len == 0) {
      buf.write(chars[i]);
      i++;
      continue;
    }
    flushOther();
    var end = i + len;
    var syl = chars.sublist(i, end).join();
    var tone = toneSeq(syl).isEmpty ? 5 : toneSeq(syl).first;
    if (end < chars.length && RegExp(r'[1-5]').hasMatch(chars[end])) {
      tone = int.parse(chars[end]);
      syl += chars[end];
      end++;
    }
    out.add(PySyl(syl, tone));
    i = end;
  }
  flushOther();
  return out;
}

// ---------- Chấm nói không cần AI ----------
final _hanRe = RegExp(r'[㐀-鿿]');

/// So câu mẫu với chữ máy nghe được (khớp chuỗi con chung dài nhất).
/// Trả về dạng giống AI: {"score","label","words":[{"w","ok"}],"tips"}.
Map<String, dynamic> offlineSpeakScore(String target, String heard, String lang) {
  final zh = lang == 'zh';
  List<String> units(String s) => zh
      ? s.split('').where(_hanRe.hasMatch).toList()
      : s.toLowerCase().replaceAll(RegExp(r"[^a-z0-9' ]"), ' ').split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  final t = units(target), h = units(heard);
  if (t.isEmpty) return {'score': 0, 'label': '—', 'words': [], 'tips': ''};
  final dp = List.generate(t.length + 1, (_) => List.filled(h.length + 1, 0));
  for (var i = 1; i <= t.length; i++) {
    for (var j = 1; j <= h.length; j++) {
      dp[i][j] = t[i - 1] == h[j - 1] ? dp[i - 1][j - 1] + 1 : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
    }
  }
  // dò ngược để biết đơn vị nào khớp
  final ok = List.filled(t.length, false);
  var i = t.length, j = h.length;
  while (i > 0 && j > 0) {
    if (t[i - 1] == h[j - 1]) {
      ok[i - 1] = true;
      i--;
      j--;
    } else if (dp[i - 1][j] >= dp[i][j - 1]) {
      i--;
    } else {
      j--;
    }
  }
  final matched = ok.where((x) => x).length;
  // trừ nhẹ nếu nói thừa nhiều
  final extra = (h.length - matched).clamp(0, 99);
  final score = ((matched / t.length) * 100 - extra * 3).clamp(0, 100).round();
  final bad = [for (var k = 0; k < t.length; k++) if (!ok[k]) t[k]];
  return {
    'score': score,
    'label': score >= 90 ? 'Rất tốt' : score >= 75 ? 'Khá tốt' : score >= 50 ? 'Cần luyện thêm' : 'Nói lại nhé',
    'words': [for (var k = 0; k < t.length; k++) {'w': t[k], 'ok': ok[k] ? 'good' : 'bad'}],
    'tips': bad.isEmpty
        ? 'Máy nghe đúng cả câu. Giữ thanh điệu rõ ràng như vậy!'
        : 'Máy chưa nghe đúng: ${bad.take(6).join(zh ? '、' : ', ')}. Bấm nghe chậm rồi đọc lại${zh ? ', chú ý thanh điệu của các chữ này' : ''}. (Chấm offline theo chữ máy nghe được)',
  };
}
