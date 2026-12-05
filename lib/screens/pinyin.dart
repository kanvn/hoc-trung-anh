import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';
import 'hanzi.dart';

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
              const SizedBox(height: 10),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Bảng âm')),
                  ButtonSegment(value: 1, label: Text('Đọc chữ')),
                  ButtonSegment(value: 2, label: Text('Nghe')),
                ],
                selected: {_tab},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
            ]),
          ),
          Expanded(
            child: IndexedStack(index: _tab, children: const [_Chart(), _Quiz(listen: false), _Quiz(listen: true)]),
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
            Text(c['py']!, style: const TextStyle(fontSize: 22, color: C.red, fontWeight: FontWeight.w600)),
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
