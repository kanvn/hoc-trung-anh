import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';
import 'hanzi.dart';
import 'karaoke.dart';
import '../stt.dart';

/// Luyện pinyin: bảng âm (chạm để nghe), đọc chữ Hán → gõ pinyin, nghe → gõ pinyin, luyện viết chữ.
class PinyinScreen extends StatefulWidget {
  const PinyinScreen({super.key});
  @override
  State<PinyinScreen> createState() => _PinyinScreenState();
}

// Mỗi âm kèm 1 chữ ví dụ để máy đọc đúng âm (TTS không đọc pinyin rời).
const _initials = [
  ['b', '八', 'bā'], ['p', '爬', 'pá'], ['m', '妈', 'mā'], ['f', '发', 'fā'],
  ['d', '大', 'dà'], ['t', '他', 'tā'], ['n', '你', 'nǐ'], ['l', '拉', 'lā'],
  ['g', '哥', 'gē'], ['k', '可', 'kě'], ['h', '喝', 'hē'],
  ['j', '鸡', 'jī'], ['q', '七', 'qī'], ['x', '西', 'xī'],
  ['zh', '知', 'zhī'], ['ch', '吃', 'chī'], ['sh', '诗', 'shī'], ['r', '日', 'rì'],
  ['z', '字', 'zì'], ['c', '次', 'cì'], ['s', '四', 'sì'], ['y', '一', 'yī'], ['w', '五', 'wǔ'],
];
const _finals = [
  ['a', '啊', 'ā'], ['o', '哦', 'ó'], ['e', '饿', 'è'], ['i', '衣', 'yī'], ['u', '乌', 'wū'], ['ü', '鱼', 'yú'],
  ['ai', '爱', 'ài'], ['ei', '黑', 'hēi'], ['ao', '好', 'hǎo'], ['ou', '狗', 'gǒu'],
  ['an', '安', 'ān'], ['en', '门', 'mén'], ['ang', '忙', 'máng'], ['eng', '冷', 'lěng'], ['ong', '红', 'hóng'],
  ['ia', '家', 'jiā'], ['ie', '谢', 'xiè'], ['iao', '小', 'xiǎo'], ['iu', '六', 'liù'],
  ['ian', '天', 'tiān'], ['in', '新', 'xīn'], ['iang', '想', 'xiǎng'], ['ing', '听', 'tīng'], ['iong', '用', 'yòng'],
  ['ua', '花', 'huā'], ['uo', '我', 'wǒ'], ['uai', '快', 'kuài'], ['ui', '对', 'duì'],
  ['uan', '完', 'wán'], ['un', '问', 'wèn'], ['uang', '黄', 'huáng'],
  ['üe', '学', 'xué'], ['üan', '远', 'yuǎn'], ['ün', '云', 'yún'],
];
const _toneRows = [
  ['mā 妈', 'má 麻', 'mǎ 马', 'mà 骂', 'ma 吗'],
  ['shī 诗', 'shí 十', 'shǐ 使', 'shì 是', ''],
  ['yī 一', 'yí 姨', 'yǐ 椅', 'yì 亿', ''],
  ['tāng 汤', 'táng 糖', 'tǎng 躺', 'tàng 烫', ''],
];
const _toneNames = ['Thanh 1 ¯ (ngang, cao)', 'Thanh 2 ˊ (lên)', 'Thanh 3 ˇ (xuống rồi lên)', 'Thanh 4 ˋ (xuống mạnh)', 'Thanh nhẹ'];

class _PinyinScreenState extends State<PinyinScreen> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(children: [
              ListenableBuilder(
                listenable: Store.i,
                builder: (_, __) {
                  final s = Store.i;
                  final pct = s.pinyinTotal == 0 ? 0 : (s.pinyinRight * 100 / s.pinyinTotal).round();
                  return BackHeader('Luyện pinyin & viết',
                      sub: s.pinyinTotal == 0 ? 'Kết quả được lưu trên máy' : 'Đã làm ${s.pinyinTotal} câu · đúng $pct%',
                      showBack: true);
                },
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KaraokeListScreen())),
                  icon: const Icon(Icons.mic_external_on, size: 18),
                  label: const Text('Hát karaoke có pinyin'),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Bảng âm')),
                  ButtonSegment(value: 1, label: Text('Đọc chữ')),
                  ButtonSegment(value: 2, label: Text('Nghe')),
                  ButtonSegment(value: 3, label: Text('Thanh')),
                  ButtonSegment(value: 4, label: Text('Ghép')),
                  ButtonSegment(value: 5, label: Text('Nhớ')),
                ],
                selected: {_tab},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              ),
            ]),
          ),
          Expanded(
            child: IndexedStack(index: _tab, children: const [_Chart(), _Quiz(listen: false), _Quiz(listen: true), _ToneQuiz(), _Blend(), _Memo()]),
          ),
        ]),
      ),
    );
  }
}

// ---------- Bảng âm ----------
class _Chart extends StatelessWidget {
  const _Chart();

  Widget _cell(List<String> x, Color color) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Speaker.say(x[1], lang: 'zh', rate: 0.35),
          child: SizedBox(
            width: 74,
            height: 66,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(x[0], style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color)),
              Text('${x[1]} ${x[2]}', style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      const Text('4 THANH ĐIỆU — chạm để nghe', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 8),
      Panel(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            for (var i = 0; i < 5; i++)
              Expanded(child: Text(_toneNames[i], textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: C.muted))),
          ]),
          const SizedBox(height: 6),
          for (final row in _toneRows)
            Row(children: [
              for (final c in row)
                Expanded(
                  child: c.isEmpty
                      ? const SizedBox()
                      : InkWell(
                          onTap: () => Speaker.say(c.split(' ')[1], lang: 'zh', rate: 0.3),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(children: [
                              Text(c.split(' ')[0], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.red)),
                              Text(c.split(' ')[1], style: const TextStyle(fontSize: 14)),
                            ]),
                          ),
                        ),
                ),
            ]),
        ]),
      ),
      const SizedBox(height: 16),
      const Text('THANH MẪU (phụ âm đầu)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final x in _initials) _cell(x, C.blue)]),
      const SizedBox(height: 16),
      const Text('VẬN MẪU (vần)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final x in _finals) _cell(x, C.red)]),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(14)),
        child: const Text(
          'Mẹo: zh/ch/sh uốn lưỡi; j/q/x đặt lưỡi sau răng dưới; ü đọc như "uy" chụm môi. '
          'Hai thanh 3 đứng liền nhau thì thanh đầu đọc thành thanh 2 (nǐ hǎo → ní hǎo).',
          style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5A3A00)),
        ),
      ),
    ]);
  }
}

// ---------- Đọc chữ / Nghe → gõ pinyin ----------
class _Quiz extends StatefulWidget {
  final bool listen;
  const _Quiz({required this.listen});
  @override
  State<_Quiz> createState() => _QuizState();
}

class _QuizState extends State<_Quiz> {
  final _in = TextEditingController();
  final _rnd = Random();
  Map<String, String>? _cur;
  bool? _ok;
  int _streak = 0;

  /// Lấy từ trong thẻ (chủ yếu) + câu ngắn trong kho câu, chỉ tiếng Trung có pinyin.
  List<Map<String, String>> get _pool {
    final s = Store.i;
    final out = <Map<String, String>>[
      for (final c in s.cards)
        if (c.lang == 'zh' && c.reading.isNotEmpty && c.term.length <= 8) {'zh': c.term, 'py': c.reading, 'vi': c.vi},
      for (final x in s.sentences)
        if (x.lang == 'zh' && x.reading.isNotEmpty && x.text.length <= 10) {'zh': x.text, 'py': x.reading, 'vi': x.vi},
    ];
    if (out.isEmpty) {
      for (final x in _finals) {
        out.add({'zh': x[1], 'py': x[2], 'vi': ''});
      }
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    final p = _pool;
    setState(() {
      _cur = p[_rnd.nextInt(p.length)];
      _ok = null;
      _in.clear();
    });
    if (widget.listen) Future.delayed(const Duration(milliseconds: 300), _play);
  }

  void _play([double rate = 0.4]) {
    if (_cur != null) Speaker.say(_cur!['zh']!, lang: 'zh', rate: rate);
  }

  Future<void> _check() async {
    final c = _cur;
    if (c == null || _in.text.trim().isEmpty) return;
    final s = Store.i;
    final ok = pinyinOk(_in.text, c['py']!, strict: s.pinyinStrict);
    setState(() {
      _ok = ok;
      _streak = ok ? _streak + 1 : 0;
    });
    if (!widget.listen || !ok) _play(0.35);
    await s.addPinyinResult(ok, '${c['zh']} = ${c['py']} (gõ: ${_in.text.trim()})');
  }

  /// Gõ dấu thanh cho nguyên âm cuối cùng vừa gõ (dễ hơn bàn phím điện thoại).
  void _tone(int t) {
    const marks = {
      'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù', 'v': 'ǖǘǚǜ', 'ü': 'ǖǘǚǜ',
    };
    final text = _in.text;
    // tìm nguyên âm nhận dấu trong âm tiết cuối: a/e trước, "ou" → o, còn lại nguyên âm cuối
    final start = text.lastIndexOf(RegExp(r'[\s\d]')) + 1;
    final syl = text.substring(start);
    int idx = -1;
    for (final v in ['a', 'e']) {
      if (syl.contains(v)) {
        idx = syl.indexOf(v);
        break;
      }
    }
    if (idx < 0 && syl.contains('ou')) idx = syl.indexOf('o');
    if (idx < 0) idx = syl.lastIndexOf(RegExp(r'[iouvü]'));
    if (idx < 0) {
      _in.text = '$text$t';
    } else {
      final ch = syl[idx];
      _in.text = text.substring(0, start) + syl.substring(0, idx) + marks[ch]![t - 1] + syl.substring(idx + 1);
    }
    _in.selection = TextSelection.collapsed(offset: _in.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final c = _cur;
    final s = Store.i;
    if (c == null) return const SizedBox();
    final ok = _ok;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      Panel(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Text(widget.listen ? 'Nghe rồi gõ pinyin' : 'Đọc chữ rồi gõ pinyin', style: const TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (!widget.listen || ok != null)
            Text(c['zh']!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700))
          else
            IconButton.filled(
              iconSize: 40,
              style: IconButton.styleFrom(backgroundColor: C.redBg, minimumSize: const Size(84, 84)),
              onPressed: _play,
              icon: const SIcon(Ico.speaker, color: C.red, size: 40),
            ),
          if (widget.listen && ok == null)
            TextButton(onPressed: () => _play(0.25), child: const Text('Nghe chậm')),
          if (ok != null) ...[
            const SizedBox(height: 8),
            PinyinText(c['py']!, size: 22, weight: FontWeight.w600, color: C.red),
            if (c['vi']!.isNotEmpty) Text(c['vi']!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _in,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontSize: 20),
        onSubmitted: (_) => ok == null ? _check() : _next(),
        decoration: InputDecoration(
          hintText: 'vd: xie2 mian4  hoặc  xiémiàn',
          suffixIcon: ok == null ? null : Icon(ok ? Icons.check_circle : Icons.cancel, color: ok ? C.green : C.red),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        for (var t = 1; t <= 4; t++) ...[
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(40, 44), padding: EdgeInsets.zero),
              onPressed: ok == null ? () => _tone(t) : null,
              child: Text(['ā', 'á', 'ǎ', 'à'][t - 1], style: const TextStyle(fontSize: 18)),
            ),
          ),
          if (t < 4) const SizedBox(width: 6),
        ],
      ]),
      const SizedBox(height: 12),
      if (ok == null)
        FilledButton(onPressed: _check, child: const Text('Kiểm tra'))
      else ...[
        Text(ok ? 'Đúng rồi! Chuỗi đúng: $_streak' : 'Chưa đúng — đáp án: ${c['py']}  (đã ghi vào sổ lỗi sai)',
            textAlign: TextAlign.center, style: TextStyle(color: ok ? C.green : C.red, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        FilledButton(onPressed: _next, child: const Text('Câu tiếp')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HanziScreen(initial: c['zh']!))),
          icon: const Icon(Icons.draw_outlined, size: 18),
          label: const Text('Luyện viết chữ này (thứ tự nét)'),
        ),
      ],
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Chấm cả thanh điệu', style: TextStyle(fontSize: 14)),
        subtitle: const Text('Tắt để chỉ chấm chữ cái', style: TextStyle(fontSize: 12)),
        value: s.pinyinStrict,
        onChanged: (v) {
          setState(() => s.pinyinStrict = v);
          s.saveSettings(notify: false);
        },
      ),
    ]);
  }
}


// ---------- Luyện nghe phân biệt thanh điệu ----------
/// Đường cao độ chuẩn (thang 5 bậc của Chao): T1 55, T2 35, T3 214, T4 51.
const _contours = {
  1: [5.0, 5.0],
  2: [3.0, 5.0],
  3: [2.0, 1.0, 4.0],
  4: [5.0, 1.0],
};

class ToneContour extends CustomPainter {
  final int tone;
  final Color color;
  final bool dashed;
  ToneContour(this.tone, this.color, {this.dashed = false});
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = C.line
      ..strokeWidth = 1;
    for (var i = 1; i <= 5; i++) {
      final y = size.height - (i - 1) / 4 * size.height;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final pts = _contours[tone];
    if (pts == null) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 2 : 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = i / (pts.length - 1) * size.width;
      final y = size.height - (pts[i] - 1) / 4 * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ToneContour old) => old.tone != tone || old.color != color;
}

class _ToneQuiz extends StatefulWidget {
  const _ToneQuiz();
  @override
  State<_ToneQuiz> createState() => _ToneQuizState();
}

class _ToneQuizState extends State<_ToneQuiz> {
  final _rnd = Random();
  int _syl = 1; // 1 hoặc 2 âm tiết
  ({String zh, String py, String en, List<int> tones})? _cur;
  final List<int> _pick = [];
  bool _done = false;
  int _right = 0, _total = 0;

  @override
  void initState() {
    super.initState();
    Store.i.ensureHsk().then((_) => mounted ? _next() : null);
  }

  List<({String zh, String py, String en, List<int> tones})> get _pool {
    final s = Store.i;
    final out = <({String zh, String py, String en, List<int> tones})>[];
    for (final w in s.hsk) {
      if (w.level > 4) continue;
      final term = w.term(s.traditional);
      if (term.length != _syl) continue;
      final t = toneSeq(w.p);
      if (t.length != _syl) continue; // bỏ từ có thanh nhẹ
      out.add((zh: term, py: w.p, en: w.en, tones: t));
    }
    if (out.isEmpty) {
      for (final row in _toneRows) {
        for (final c in row.take(4)) {
          final p = c.split(' ');
          out.add((zh: p[1], py: p[0], en: '', tones: toneSeq(p[0])));
        }
      }
    }
    return out;
  }

  void _next() {
    final p = _pool;
    setState(() {
      _cur = p[_rnd.nextInt(p.length)];
      _pick.clear();
      _done = false;
    });
    Future.delayed(const Duration(milliseconds: 250), _play);
  }

  void _play([double rate = 0.35]) {
    if (_cur != null) Speaker.say(_cur!.zh, lang: 'zh', rate: rate);
  }

  Future<void> _choose(int t) async {
    final c = _cur;
    if (c == null || _done) return;
    setState(() => _pick.add(t));
    if (_pick.length < c.tones.length) return;
    final ok = _pick.join() == c.tones.join();
    setState(() {
      _done = true;
      _total++;
      if (ok) _right++;
    });
    await Store.i.addPinyinResult(ok, 'Thanh điệu ${c.zh} ${c.py} = ${c.tones.join('-')} (chọn ${_pick.join('-')})');
  }

  @override
  Widget build(BuildContext context) {
    final c = _cur;
    if (c == null) return const Center(child: CircularProgressIndicator());
    final ok = _done && _pick.join() == c.tones.join();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 1, label: Text('1 âm tiết')),
          ButtonSegment(value: 2, label: Text('2 âm tiết')),
        ],
        selected: {_syl},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          _syl = v.first;
          _next();
        },
      ),
      const SizedBox(height: 12),
      Panel(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Text(_total == 0 ? 'Nghe rồi chọn thanh' : 'Lượt này: đúng $_right / $_total',
              style: const TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          if (!_done)
            IconButton.filled(
              iconSize: 40,
              style: IconButton.styleFrom(backgroundColor: C.redBg, minimumSize: const Size(84, 84)),
              onPressed: _play,
              icon: const SIcon(Ico.speaker, color: C.red, size: 40),
            )
          else ...[
            Text(c.zh, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700)),
            PinyinText(c.py, size: 22, weight: FontWeight.w600),
            if (c.en.isNotEmpty) Text(c.en, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 12, color: C.muted)),
          ],
          TextButton(onPressed: () => _play(0.22), child: const Text('Nghe chậm')),
          const SizedBox(height: 4),
          // ô hiển thị thanh đã chọn / đáp án cho từng âm tiết
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < c.tones.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(children: [
                  SizedBox(
                    width: 70,
                    height: 44,
                    child: CustomPaint(
                      painter: _done
                          ? ToneContour(c.tones[i], toneColor(c.tones[i]))
                          : ToneContour(i < _pick.length ? _pick[i] : 0, C.muted, dashed: true),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _done ? 'Thanh ${c.tones[i]}' : (i < _pick.length ? 'chọn ${_pick[i]}' : 'âm ${i + 1}'),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _done ? (i < _pick.length && _pick[i] == c.tones[i] ? C.green : C.red) : C.muted),
                  ),
                ]),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 14),
      if (!_done)
        Row(children: [
          for (var t = 1; t <= 4; t++) ...[
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(40, 78), padding: const EdgeInsets.all(6), side: BorderSide(color: toneColor(t))),
                onPressed: () => _choose(t),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 44, height: 26, child: CustomPaint(painter: ToneContour(t, toneColor(t)))),
                  const SizedBox(height: 4),
                  Text('Thanh $t', style: TextStyle(fontSize: 12, color: toneColor(t), fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            if (t < 4) const SizedBox(width: 6),
          ],
        ])
      else ...[
        Text(ok ? 'Đúng rồi!' : 'Chưa đúng — đáp án: ${c.tones.map((t) => 'thanh $t').join(' + ')}',
            textAlign: TextAlign.center, style: TextStyle(color: ok ? C.green : C.red, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        FilledButton(onPressed: _next, child: const Text('Câu tiếp')),
      ],
      const SizedBox(height: 14),
      const Text(
        'Thanh 1: cao, đều · Thanh 2: đi lên (như hỏi "hả?") · Thanh 3: xuống thấp rồi lên · Thanh 4: rơi mạnh (như ra lệnh). '
        'Hai thanh 3 liền nhau: thanh đầu đọc như thanh 2.',
        style: TextStyle(fontSize: 12, color: C.muted, height: 1.5),
      ),
    ]);
  }
}


// ---------- Ghép âm (thanh mẫu) + vần (vận mẫu) + thanh điệu ----------
const _bIni = ['', 'b', 'p', 'm', 'f', 'd', 't', 'n', 'l', 'g', 'k', 'h', 'j', 'q', 'x', 'zh', 'ch', 'sh', 'r', 'z', 'c', 's', 'y', 'w'];
const _bFin = [
  'a', 'o', 'e', 'i', 'u', 'ü', 'ai', 'ei', 'ao', 'ou', 'an', 'en', 'ang', 'eng', 'ong', 'er', //
  'ia', 'ie', 'iao', 'iu', 'ian', 'in', 'iang', 'ing', 'iong', 'ua', 'uo', 'uai', 'ui', 'un', 'uan', 'uang', 'üe', 'üan', 'ün',
];

/// Ghép theo quy tắc viết: j/q/x/y + ü → u (ju, xue, yuan).
String _joinPy(String ini, String fin) {
  var f = fin;
  if (['j', 'q', 'x', 'y'].contains(ini) && f.startsWith('ü')) f = 'u${f.substring(1)}';
  return '$ini$f';
}

/// Đặt dấu thanh: a/e trước, "ou" → o, còn lại nguyên âm cuối.
String _markPy(String syl, int tone) {
  if (tone < 1 || tone > 4) return syl;
  const m = {'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù', 'ü': 'ǖǘǚǜ'};
  int idx = -1;
  if (syl.contains('a')) {
    idx = syl.indexOf('a');
  } else if (syl.contains('e')) {
    idx = syl.indexOf('e');
  } else if (syl.contains('ou')) {
    idx = syl.indexOf('o');
  } else {
    idx = syl.lastIndexOf(RegExp('[iouü]'));
  }
  if (idx < 0) return syl;
  return syl.substring(0, idx) + m[syl[idx]]![tone - 1] + syl.substring(idx + 1);
}

/// Âm tiết (không dấu, ü = v) + thanh → chữ ví dụ, lấy từ bộ từ HSK (chữ đơn, cấp thấp trước).
Map<String, HskWord> _sylMap() {
  final out = <String, HskWord>{};
  for (final w in Store.i.hsk) {
    if (w.s.length != 1) continue;
    final t = toneSeq(w.p);
    final key = '${plainPinyin(w.p)}${t.isEmpty ? 5 : t.first}';
    final old = out[key];
    if (old == null || w.level < old.level) out[key] = w;
  }
  return out;
}

class _Blend extends StatefulWidget {
  const _Blend();
  @override
  State<_Blend> createState() => _BlendState();
}

class _BlendState extends State<_Blend> {
  Map<String, HskWord> _map = {};
  bool _quiz = false;
  String _ini = 'm', _fin = 'a';
  int _tone = 1;
  // chế độ nghe & ghép
  final _rnd = Random();
  String? _qKey; // vd. "ma3"
  String? _pIni, _pFin;
  int? _pTone;
  bool? _ok;
  int _right = 0, _total = 0;

  @override
  void initState() {
    super.initState();
    Store.i.ensureHsk().then((_) {
      if (mounted) setState(() => _map = _sylMap());
    });
  }

  String get _plain => plainPinyin(_joinPy(_ini, _fin));
  HskWord? _char(int tone) => _map['$_plain$tone'];
  bool get _valid => [1, 2, 3, 4, 5].any((t) => _map.containsKey('$_plain$t'));

  void _say(HskWord? w) {
    if (w != null) Speaker.say(w.term(Store.i.traditional), lang: 'zh', rate: 0.35);
  }

  // ----- quiz -----
  void _nextQ() {
    final keys = _map.entries.where((e) => e.value.level <= 3 && !e.key.endsWith('5')).map((e) => e.key).toList();
    if (keys.isEmpty) return;
    setState(() {
      _qKey = keys[_rnd.nextInt(keys.length)];
      _pIni = _pFin = null;
      _pTone = null;
      _ok = null;
    });
    Future.delayed(const Duration(milliseconds: 250), () => _say(_map[_qKey]));
  }

  /// Tách đáp án "xue2" → thanh mẫu "x", vần "üe" (theo bảng chọn).
  (String, String, int) _split(String key) {
    final tone = int.parse(key.substring(key.length - 1));
    final plain = key.substring(0, key.length - 1);
    for (final ini in _bIni.where((e) => e.isNotEmpty).toList()..sort((a, b) => b.length.compareTo(a.length))) {
      if (plain.startsWith(ini)) {
        for (final fin in _bFin) {
          if (plainPinyin(_joinPy(ini, fin)) == plain) return (ini, fin, tone);
        }
      }
    }
    for (final fin in _bFin) {
      if (plainPinyin(fin) == plain) return ('', fin, tone);
    }
    return ('', plain, tone);
  }

  Future<void> _check() async {
    final k = _qKey;
    if (k == null || _pFin == null || _pTone == null) return;
    final ans = '${plainPinyin(_joinPy(_pIni ?? '', _pFin!))}$_pTone';
    final ok = ans == k;
    setState(() {
      _ok = ok;
      _total++;
      if (ok) _right++;
    });
    final w = _map[k]!;
    await Store.i.addPinyinResult(ok, 'Ghép vần ${w.s} = ${w.p} (ghép: ${_markPy(_joinPy(_pIni ?? '', _pFin!), _pTone!)})');
  }

  Widget _chips(List<String> items, String? cur, ValueChanged<String> pick, {Color color = C.blue, String empty = '∅'}) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final x in items)
            ChoiceChip(
              label: Text(x.isEmpty ? empty : x, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cur == x ? Colors.white : color)),
              selected: cur == x,
              selectedColor: color,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => pick(x),
            ),
        ],
      );

  Widget _toneRow(int? cur, ValueChanged<int> pick) => Row(children: [
        for (var t = 1; t <= 5; t++) ...[
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(40, 46),
                padding: EdgeInsets.zero,
                backgroundColor: cur == t ? toneColor(t).withValues(alpha: .15) : null,
                side: BorderSide(color: cur == t ? toneColor(t) : C.line, width: cur == t ? 2 : 1),
              ),
              onPressed: () => pick(t),
              child: Text(t == 5 ? 'nhẹ' : ['ˉ', 'ˊ', 'ˇ', 'ˋ'][t - 1], style: TextStyle(fontSize: t == 5 ? 13 : 22, color: toneColor(t))),
            ),
          ),
          if (t < 5) const SizedBox(width: 6),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    if (_map.isEmpty) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      SegmentedButton<bool>(
        segments: const [ButtonSegment(value: false, label: Text('Tự ghép & nghe')), ButtonSegment(value: true, label: Text('Nghe rồi ghép'))],
        selected: {_quiz},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          setState(() => _quiz = v.first);
          if (_quiz && _qKey == null) _nextQ();
        },
      ),
      const SizedBox(height: 12),
      if (!_quiz) ..._builder() else ..._quizView(),
    ]);
  }

  List<Widget> _builder() {
    final syl = _joinPy(_ini, _fin);
    final w = _char(_tone);
    return [
      Panel(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(_ini.isEmpty ? '∅' : _ini, style: const TextStyle(fontSize: 22, color: C.blue, fontWeight: FontWeight.w700)),
            const Text('  +  ', style: TextStyle(fontSize: 18, color: C.muted)),
            Text(_fin, style: const TextStyle(fontSize: 22, color: C.red, fontWeight: FontWeight.w700)),
            const Text('  +  ', style: TextStyle(fontSize: 18, color: C.muted)),
            Text(_tone == 5 ? 'nhẹ' : 'thanh $_tone', style: TextStyle(fontSize: 16, color: toneColor(_tone), fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 6),
          Text(_markPy(syl, _tone), style: TextStyle(fontSize: 46, fontWeight: FontWeight.w700, color: toneColor(_tone))),
          if (!_valid)
            const Text('Âm này không có trong tiếng phổ thông (hoặc rất hiếm).', textAlign: TextAlign.center, style: TextStyle(color: C.red, fontSize: 13))
          else if (w == null)
            const Text('Có âm này nhưng chưa có chữ ví dụ ở thanh này — thử thanh khác.', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 13))
          else
            InkWell(
              onTap: () => _say(w),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(w.term(Store.i.traditional), style: const TextStyle(fontSize: 34)),
                    const SizedBox(width: 8),
                    const SIcon(Ico.speaker, color: C.red),
                  ]),
                  Text(w.en, maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
            ),
          if (_valid) ...[
            const SizedBox(height: 8),
            // đủ 4 thanh của âm này
            Row(children: [
              for (var t = 1; t <= 4; t++)
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() => _tone = t);
                      _say(_char(t));
                    },
                    child: Column(children: [
                      Text(_markPy(syl, t), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: toneColor(t))),
                      Text(_char(t)?.term(Store.i.traditional) ?? '—', style: const TextStyle(fontSize: 16)),
                    ]),
                  ),
                ),
            ]),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      const Text('THANH MẪU (âm đầu) — ∅ = không có', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _chips(_bIni, _ini, (x) {
        setState(() => _ini = x);
        _say(_char(_tone));
      }),
      const SizedBox(height: 12),
      const Text('VẬN MẪU (vần)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _chips(_bFin, _fin, (x) {
        setState(() => _fin = x);
        _say(_char(_tone));
      }, color: C.red),
      const SizedBox(height: 12),
      const Text('THANH ĐIỆU', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _toneRow(_tone, (t) {
        setState(() => _tone = t);
        _say(_char(t));
      }),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(14)),
        child: const Text(
          'Quy tắc ghép: j, q, x, y đi với ü thì bỏ 2 chấm (ju, xue, yuan). iu = iou, ui = uei, un = uen. '
          'Dấu thanh đặt trên a/e trước, "ou" đặt trên o, còn lại đặt trên nguyên âm cuối (guǐ, liù).',
          style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5A3A00)),
        ),
      ),
    ];
  }

  List<Widget> _quizView() {
    final k = _qKey;
    if (k == null) return [const Center(child: CircularProgressIndicator())];
    final w = _map[k]!;
    final ans = _split(k);
    final done = _ok != null;
    return [
      Panel(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(_total == 0 ? 'Nghe âm rồi ghép: âm đầu + vần + thanh' : 'Đúng $_right / $_total', style: const TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 10),
          if (!done)
            IconButton.filled(
              iconSize: 36,
              style: IconButton.styleFrom(backgroundColor: C.redBg, minimumSize: const Size(76, 76)),
              onPressed: () => _say(w),
              icon: const SIcon(Ico.speaker, color: C.red, size: 36),
            )
          else ...[
            Text(w.term(Store.i.traditional), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700)),
            PinyinText(w.p, size: 24, weight: FontWeight.w700),
            Text('= ${ans.$1.isEmpty ? '∅' : ans.$1} + ${ans.$2} + thanh ${ans.$3}', style: const TextStyle(fontSize: 13, color: C.muted)),
          ],
          const SizedBox(height: 8),
          Text(
            _markPy(_joinPy(_pIni ?? '', _pFin ?? '?'), _pTone ?? 0),
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: _pTone == null ? C.muted : toneColor(_pTone!)),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      const Text('Âm đầu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _chips(_bIni, _pIni, (x) {
        if (!done) setState(() => _pIni = x);
      }),
      const SizedBox(height: 10),
      const Text('Vần', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _chips(_bFin, _pFin, (x) {
        if (!done) setState(() => _pFin = x);
      }, color: C.red),
      const SizedBox(height: 10),
      const Text('Thanh', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
      const SizedBox(height: 6),
      _toneRow(_pTone, (t) {
        if (!done) setState(() => _pTone = t);
      }),
      const SizedBox(height: 12),
      if (!done)
        FilledButton(onPressed: _pFin == null || _pTone == null ? null : _check, child: const Text('Kiểm tra'))
      else ...[
        Text(_ok! ? 'Đúng rồi!' : 'Chưa đúng — đáp án: ${w.p}', textAlign: TextAlign.center, style: TextStyle(color: _ok! ? C.green : C.red, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _nextQ, child: const Text('Câu tiếp')),
      ],
    ];
  }
}


// ---------- Luyện đọc & nhớ pinyin: âm đơn (thanh mẫu, vận mẫu) và âm ghép ----------
/// Mục luyện: loại i = thanh mẫu, f = vận mẫu, s = âm tiết ghép (có thanh).
class _Item {
  final String kind, py, plain; // plain: không dấu, ü = v; với âm ghép kèm số thanh
  final String zh, en; // chữ ví dụ
  const _Item(this.kind, this.py, this.plain, this.zh, this.en);
  String get key => '$kind:$plain';
}

class _Memo extends StatefulWidget {
  const _Memo();
  @override
  State<_Memo> createState() => _MemoState();
}

class _MemoState extends State<_Memo> {
  final _rnd = Random();
  String _mode = 's'; // i, f, s
  List<_Item> _pool = [];
  _Item? _cur;
  bool _show = false, _mic = false;
  String _heard = '';
  bool? _ok;
  int _right = 0, _total = 0;

  @override
  void initState() {
    super.initState();
    Store.i.ensureHsk().then((_) => _build());
  }

  void _build() {
    final out = <_Item>[];
    if (_mode == 'i') {
      for (final x in _initials) {
        out.add(_Item('i', x[0], x[0], x[1], x[2]));
      }
    } else if (_mode == 'f') {
      for (final x in _finals) {
        out.add(_Item('f', x[0], plainPinyin(x[0]), x[1], x[2]));
      }
    } else {
      final m = _sylMap();
      for (final e in m.entries) {
        if (e.value.level > 3 || e.key.endsWith('5')) continue;
        out.add(_Item('s', e.value.p, e.key, e.value.term(Store.i.traditional), e.value.en));
      }
    }
    setState(() => _pool = out);
    _next();
  }

  /// Ưu tiên mục hay sai (ghi nhớ trên máy), thỉnh thoảng xen mục mới.
  void _next() {
    if (_pool.isEmpty) return;
    final weak = Store.i.pinyinWeak;
    final hard = _pool.where((x) => (weak[x.key] ?? 0) > 0).toList();
    final pick = hard.isNotEmpty && _rnd.nextDouble() < 0.6 ? hard[_rnd.nextInt(hard.length)] : _pool[_rnd.nextInt(_pool.length)];
    setState(() {
      _cur = pick;
      _show = false;
      _heard = '';
      _ok = null;
    });
  }

  void _play() {
    final c = _cur;
    if (c != null) Speaker.say(c.zh, lang: 'zh', rate: 0.32);
  }

  /// So pinyin chữ máy nghe được với mục đang luyện.
  bool _match(String heard) {
    final c = _cur!;
    final han = heard.characters.where((ch) => RegExp(r'[㐀-鿿]').hasMatch(ch)).toList();
    if (han.isEmpty) return false;
    for (final ch in han.take(3)) {
      final py = Store.i.hskWord(ch)?.p ?? Store.i.autoPinyin(ch);
      if (py.isEmpty) continue;
      final plain = plainPinyin(py);
      final t = toneSeq(py);
      switch (c.kind) {
        case 'i':
          final ini = ['zh', 'ch', 'sh'].firstWhere(plain.startsWith, orElse: () => plain.isEmpty ? '' : plain[0]);
          if (ini == c.plain) return true;
        case 'f':
          if (plain.endsWith(c.plain) || plainPinyin(_joinPy('', c.py)) == plain) return true;
        default:
          final want = c.plain;
          final got = '$plain${t.isEmpty ? 5 : t.first}';
          if (Store.i.pinyinStrict ? got == want : plain == want.substring(0, want.length - 1)) return true;
      }
    }
    return false;
  }

  Future<void> _grade(bool ok) async {
    final c = _cur!;
    setState(() {
      _ok = ok;
      _show = true;
      _total++;
      if (ok) _right++;
    });
    await Store.i.markPinyinItem(c.key, ok);
    if (!ok) await Store.i.addPinyinResult(false, 'Đọc ${c.py} (${c.zh})${_heard.isNotEmpty ? ' — máy nghe: $_heard' : ''}');
  }

  Future<void> _read() async {
    if (_mic) {
      await Stt.stop();
      setState(() => _mic = false);
      return;
    }
    setState(() {
      _heard = '';
      _mic = true;
    });
    final ok = await Stt.start('zh', (t, fin) {
      if (!mounted) return;
      setState(() => _heard = t);
      if (fin) {
        setState(() => _mic = false);
        if (t.trim().isEmpty) {
          toast(context, 'Chưa nghe rõ, đọc lại to hơn nhé');
        } else {
          _grade(_match(t));
        }
      }
    });
    if (!ok && mounted) {
      setState(() => _mic = false);
      toast(context, 'Máy chưa cho phép micro / nhận dạng giọng nói');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cur;
    final weakN = Store.i.pinyinWeak.entries.where((e) => e.key.startsWith('$_mode:') && e.value > 0).length;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'i', label: Text('Âm đầu')),
          ButtonSegment(value: 'f', label: Text('Vần')),
          ButtonSegment(value: 's', label: Text('Âm ghép')),
        ],
        selected: {_mode},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          _mode = v.first;
          _build();
        },
      ),
      const SizedBox(height: 10),
      if (c == null)
        const Center(child: CircularProgressIndicator())
      else ...[
        Panel(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Text(
                '${_total == 0 ? 'Nhìn pinyin, đọc to rồi bấm 🎤 (hoặc tự chấm)' : 'Lượt này đúng $_right / $_total'}'
                '${weakN > 0 ? ' · $weakN mục hay sai đang được ôn lại' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(height: 10),
            c.kind == 's'
                ? PinyinText(c.py, size: 52, weight: FontWeight.w700, align: TextAlign.center)
                : Text(c.py, style: TextStyle(fontSize: 52, fontWeight: FontWeight.w700, color: c.kind == 'i' ? C.blue : C.red)),
            Text(c.kind == 'i' ? 'thanh mẫu (âm đầu)' : c.kind == 'f' ? 'vận mẫu (vần)' : 'âm tiết', style: const TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(height: 8),
            if (_show) ...[
              Text('Ví dụ: ${c.zh}  ${c.en}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
              if (c.kind == 's' && Store.i.hskWord(c.zh) != null)
                Text(Store.i.hskWord(c.zh)!.en, maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.muted)),
            ],
            if (_heard.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Máy nghe: $_heard  ${Store.i.autoPinyin(_heard)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.blue)),
              ),
            if (_ok != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_ok! ? 'Đọc đúng!' : 'Chưa đúng — nghe mẫu rồi đọc lại',
                    style: TextStyle(fontWeight: FontWeight.w700, color: _ok! ? C.green : C.red)),
              ),
          ]),
        ),
        const SttIndicator(),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 52)),
              onPressed: () {
                setState(() => _show = true);
                _play();
              },
              icon: const SIcon(Ico.speaker, size: 18, color: C.red),
              label: const Text('Nghe mẫu'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(44, 52), backgroundColor: _mic ? C.red : C.green),
              onPressed: _ok != null ? null : _read,
              icon: SIcon(Ico.mic, size: 18, color: Colors.white),
              label: Text(_mic ? 'Dừng' : 'Đọc'),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (_ok == null)
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46), foregroundColor: C.red),
                onPressed: () => _grade(false),
                child: const Text('Chưa nhớ'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46), foregroundColor: C.green),
                onPressed: () => _grade(true),
                child: const Text('Đã nhớ'),
              ),
            ),
          ])
        else
          FilledButton(onPressed: _next, child: const Text('Tiếp')),
        const SizedBox(height: 10),
        const Text('Âm đầu / vần đọc kèm 1 chữ ví dụ (máy chỉ nhận chữ). Mục sai được ghi nhớ và hỏi lại nhiều hơn cho tới khi thuộc.',
            style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
      ],
    ]);
  }
}
