import 'dart:math';
import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';
import 'youtube.dart';

/// Trang "Luyện nghe": chọn dạng bài.
class ListeningScreen extends StatelessWidget {
  const ListeningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
        return ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Luyện nghe', sub: 'Nghe ${s.langName} theo từ, câu, hội thoại và video'),
          const SizedBox(height: 16),
          const _Group('Theo từ vựng'),
          _Mode('Nghe → gõ lại', 'Nghe từ, gõ chữ ${s.lang == 'zh' ? 'Hán hoặc pinyin' : 'tiếng Anh'}', Icons.keyboard_alt_outlined, C.red,
              () => open(const WordDrill(mode: DrillMode.dictation))),
          _Mode('Nghe → chọn nghĩa', '4 đáp án, chọn nghĩa đúng', Icons.check_circle_outline, C.blue,
              () => open(const WordDrill(mode: DrillMode.choice))),
          _Mode('Nghe → sắp xếp', 'Nghe câu ví dụ, xếp lại chữ đúng thứ tự', Icons.reorder, C.amber,
              () => open(const WordDrill(mode: DrillMode.order))),
          const SizedBox(height: 8),
          const _Group('Theo câu & hội thoại'),
          _Mode('Chép chính tả cả câu', 'Chữ đúng tô xanh, chữ thiếu tô đỏ', Icons.edit_note, C.green,
              () => open(const WordDrill(mode: DrillMode.sentence))),
          _Mode('Hội thoại nghe hiểu (AI)', 'AI tạo hội thoại công việc + câu hỏi', Icons.forum_outlined, const Color(0xFF5B4A9E),
              () => open(const DialogueQuiz())),
          _Mode('Luyện nghe video YouTube', 'Dán link, AI chép lời từng câu + pinyin', Icons.smart_display_outlined, const Color(0xFFA12A21),
              () => open(const YoutubeScreen())),
        ]);
      },
    );
  }
}

class _Group extends StatelessWidget {
  final String t;
  const _Group(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: .6)),
      );
}

class _Mode extends StatelessWidget {
  final String title, sub;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Mode(this.title, this.sub, this.icon, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Panel(
          padding: const EdgeInsets.all(14),
          onTap: onTap,
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                Text(sub, style: const TextStyle(fontSize: 12, color: C.muted)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: C.muted),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------

enum DrillMode { dictation, choice, order, sentence }

class WordDrill extends StatefulWidget {
  final DrillMode mode;
  const WordDrill({super.key, required this.mode});
  @override
  State<WordDrill> createState() => _WordDrillState();
}

class _WordDrillState extends State<WordDrill> {
  final _rnd = Random();
  final _input = TextEditingController();
  late List<VCard> _pool;
  int _i = 0, _right = 0;
  bool? _correct;
  List<String> _options = [];
  List<String> _shuffled = [];
  final List<int> _picked = [];

  String get _lang => Store.i.lang;
  bool get _zh => _lang == 'zh';
  VCard get _c => _pool[_i % _pool.length];
  String get _audio => (widget.mode == DrillMode.order || widget.mode == DrillMode.sentence) ? _c.ex : _c.term;

  @override
  void initState() {
    super.initState();
    _pool = Store.i.cards.where((c) => c.lang == _lang).toList();
    if (widget.mode == DrillMode.order || widget.mode == DrillMode.sentence) {
      _pool = _pool.where((c) => c.ex.trim().isNotEmpty).toList();
    }
    // ưu tiên từ đã học / đến hạn
    _pool.sort((a, b) => a.due.compareTo(b.due));
    _pool = _pool.take(40).toList()..shuffle(_rnd);
    _prepare();
  }

  void _prepare() {
    if (_pool.isEmpty) return;
    _input.clear();
    _correct = null;
    _picked.clear();
    if (widget.mode == DrillMode.choice) {
      final others = Store.i.cards.where((x) => x.lang == _lang && x.vi != _c.vi).map((x) => x.vi).toSet().toList()..shuffle(_rnd);
      _options = [_c.vi, ...others.take(3)]..shuffle(_rnd);
    }
    if (widget.mode == DrillMode.order) {
      _shuffled = _units(_c.ex)..shuffle(_rnd);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  List<String> _units(String s) =>
      _zh ? stripPunct(s).split('') : s.replaceAll(RegExp(r'[.,!?;:]'), '').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  void _play({double rate = 0.45}) => Speaker.say(_audio, lang: _lang, rate: rate);

  Future<void> _finish(bool ok) async {
    setState(() {
      _correct = ok;
      if (ok) _right++;
    });
    await Store.i.markStudied();
    if (!ok && widget.mode != DrillMode.sentence) {
      await Store.i.addMistake('Nghe sai: ${_c.term} (${_c.reading}) = ${_c.vi}');
    }
  }

  void _next() {
    setState(() => _i++);
    _prepare();
  }

  String get _title => switch (widget.mode) {
        DrillMode.dictation => 'Nghe → gõ lại',
        DrillMode.choice => 'Nghe → chọn nghĩa',
        DrillMode.order => 'Nghe → sắp xếp',
        DrillMode.sentence => 'Chép chính tả câu',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _pool.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  BackHeader(_title, showBack: true),
                  const Expanded(child: Center(child: Text('Chưa có từ để luyện. Vào Chủ đề để AI tạo từ mới.', style: TextStyle(color: C.muted)))),
                ]),
              )
            : ListView(padding: const EdgeInsets.all(20), children: [
                BackHeader(_title, sub: 'Câu ${_i + 1} · đúng $_right', showBack: true),
                const SizedBox(height: 20),
                Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    FilledButton.icon(
                      onPressed: _play,
                      style: FilledButton.styleFrom(minimumSize: const Size(140, 56)),
                      icon: const SIcon(Ico.speaker, color: Colors.white),
                      label: const Text('Nghe'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () => _play(rate: 0.25),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(80, 56)),
                      child: const Text('Chậm'),
                    ),
                  ]),
                ),
                const SizedBox(height: 24),
                ..._body(),
                if (_correct != null) ...[
                  const SizedBox(height: 16),
                  _answer(),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _next, child: const Text('Câu tiếp →')),
                ],
              ]),
      ),
    );
  }

  List<Widget> _body() {
    switch (widget.mode) {
      case DrillMode.dictation:
      case DrillMode.sentence:
        return [
          TextField(
            controller: _input,
            enabled: _correct == null,
            autofocus: true,
            maxLines: widget.mode == DrillMode.sentence ? 3 : 1,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(
              hintText: _zh ? (widget.mode == DrillMode.sentence ? 'Gõ chữ Hán nghe được…' : 'Gõ chữ Hán hoặc pinyin…') : 'Type what you hear…',
            ),
            onSubmitted: (_) => _check(),
          ),
          const SizedBox(height: 12),
          if (_correct == null) FilledButton(onPressed: _check, child: const Text('Kiểm tra')),
        ];
      case DrillMode.choice:
        return [
          for (final o in _options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 52),
                  backgroundColor: _correct == null ? null : (o == _c.vi ? C.greenBg : null),
                ),
                onPressed: _correct != null ? null : () => _finish(o == _c.vi),
                child: Text(o, textAlign: TextAlign.center),
              ),
            ),
        ];
      case DrillMode.order:
        final target = _units(_c.ex);
        return [
          Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final k in _picked)
                ActionChip(
                  label: Text(_shuffled[k], style: const TextStyle(fontSize: 18)),
                  onPressed: _correct != null ? null : () => setState(() => _picked.remove(k)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var k = 0; k < _shuffled.length; k++)
              if (!_picked.contains(k))
                ActionChip(
                  label: Text(_shuffled[k], style: const TextStyle(fontSize: 18)),
                  onPressed: _correct != null
                      ? null
                      : () {
                          setState(() => _picked.add(k));
                          if (_picked.length == _shuffled.length) {
                            final got = _picked.map((x) => _shuffled[x]).join(_zh ? '' : ' ');
                            _finish(got == target.join(_zh ? '' : ' '));
                          }
                        },
                ),
          ]),
        ];
    }
  }

  void _check() {
    if (_correct != null) return;
    final target = widget.mode == DrillMode.sentence ? _c.ex : _c.term;
    _finish(dictationOk(_input.text, target, reading: widget.mode == DrillMode.dictation ? _c.reading : ''));
  }

  Widget _answer() {
    final ok = _correct == true;
    final target = (widget.mode == DrillMode.order || widget.mode == DrillMode.sentence) ? _c.ex : _c.term;
    final showDiff = (widget.mode == DrillMode.sentence || widget.mode == DrillMode.dictation) && _input.text.trim().isNotEmpty && !ok;
    return Panel(
      color: ok ? C.greenBg : C.redBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ok ? 'Chính xác!' : 'Chưa đúng', style: TextStyle(fontWeight: FontWeight.w700, color: ok ? C.green : const Color(0xFFA12A21))),
        const SizedBox(height: 8),
        if (showDiff)
          Wrap(spacing: _zh ? 0 : 6, children: [
            for (final u in diffUnits(_input.text, target, zh: _zh))
              Text(u.key,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: u.value ? C.green : const Color(0xFFA12A21),
                    decoration: u.value ? null : TextDecoration.underline,
                  )),
          ])
        else
          Text(target, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        if (widget.mode == DrillMode.order || widget.mode == DrillMode.sentence)
          Text(_c.exVi, style: const TextStyle(fontSize: 13))
        else
          Text('${_c.reading} — ${_c.vi}', style: const TextStyle(fontSize: 14)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------

/// Hội thoại nghe hiểu do AI tạo: nghe trước, trả lời câu hỏi, rồi mới xem lời.
class DialogueQuiz extends StatefulWidget {
  const DialogueQuiz({super.key});
  @override
  State<DialogueQuiz> createState() => _DialogueQuizState();
}

class _DialogueQuizState extends State<DialogueQuiz> {
  Map<String, dynamic>? _d;
  bool _loading = false;
  bool _playing = false;
  bool _showScript = false;
  final Map<int, int> _ans = {};
  String _topic = 'sales';

  Future<void> _make() async {
    setState(() {
      _loading = true;
      _ans.clear();
      _showScript = false;
    });
    final s = Store.i;
    final zh = s.lang == 'zh';
    final t = topicById(_topic);
    try {
      final j = await s.ai.askJson('''
Tạo bài nghe hiểu ${zh ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} trình độ ${s.level}, tình huống công việc chủ đề "${t.name}" (${t.hint}) ở nhà máy giày – vải Việt Nam.
JSON: {"title":"tên tiếng Việt","lines":[{"who":"A|B","text":"","reading":"${zh ? 'pinyin' : ''}","vi":""}] (6-10 câu),
"questions":[{"q":"câu hỏi tiếng Việt","options":["","","",""],"answer":0-3,"why":"giải thích ngắn"}] (3 câu)}''');
      _d = Map<String, dynamic>.from(j);
      await s.saveGenerated('listening', {..._d!, 'topic': _topic, 'lang': s.lang});
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _playAll() async {
    final lines = (_d?['lines'] as List?) ?? [];
    setState(() => _playing = true);
    for (final l in lines) {
      if (!mounted || !_playing) break;
      await Speaker.say('${l['text']}', lang: Store.i.lang);
      await Future.delayed(Duration(milliseconds: 600 + '${l['text']}'.length * (Store.i.lang == 'zh' ? 260 : 75)));
    }
    if (mounted) setState(() => _playing = false);
  }

  @override
  Widget build(BuildContext context) {
    final qs = (_d?['questions'] as List?) ?? [];
    final lines = (_d?['lines'] as List?) ?? [];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader(_d == null ? 'Hội thoại nghe hiểu' : '${_d!['title']}', sub: topicById(_topic).name, showBack: true,
              trailing: Store.i.savedOf('listening').isEmpty
                  ? null
                  : PopupMenuButton<int>(
                      tooltip: 'Bài đã lưu trên máy',
                      icon: const Icon(Icons.bookmarks_outlined),
                      onSelected: (i) => setState(() => _d = Map<String, dynamic>.from(Store.i.savedOf('listening')[i])),
                      itemBuilder: (_) => [
                        for (final (i, x) in Store.i.savedOf('listening').indexed)
                          PopupMenuItem(value: i, child: Text('${x['title']}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in topics)
              ChoiceChip(
                label: Text(t.name, style: const TextStyle(fontSize: 12)),
                selected: _topic == t.id,
                onSelected: (_) => setState(() => _topic = t.id),
              ),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _make,
            icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
            label: Text(_loading ? 'AI đang tạo bài…' : (_d == null ? 'Tạo bài nghe' : 'Tạo bài khác')),
          ),
          if (_d != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 52)),
              onPressed: _playing ? () => setState(() => _playing = false) : _playAll,
              icon: SIcon(Ico.speaker, color: _playing ? C.red : C.ink),
              label: Text(_playing ? 'Dừng' : 'Nghe hội thoại'),
            ),
            const SizedBox(height: 16),
            for (var qi = 0; qi < qs.length; qi++) ...[
              Text('${qi + 1}. ${qs[qi]['q']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 6),
              for (var oi = 0; oi < (qs[qi]['options'] as List).length; oi++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 46),
                      alignment: Alignment.centerLeft,
                      backgroundColor: !_ans.containsKey(qi)
                          ? null
                          : (oi == qs[qi]['answer'] ? C.greenBg : (_ans[qi] == oi ? C.redBg : null)),
                    ),
                    onPressed: _ans.containsKey(qi)
                        ? null
                        : () {
                            setState(() => _ans[qi] = oi);
                            Store.i.markStudied();
                          },
                    child: Text('${qs[qi]['options'][oi]}'),
                  ),
                ),
              if (_ans.containsKey(qi))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('${qs[qi]['why'] ?? ''}', style: const TextStyle(fontSize: 12, color: C.muted)),
                ),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: () => setState(() => _showScript = !_showScript),
              child: Text(_showScript ? 'Ẩn lời thoại' : 'Xem lời thoại'),
            ),
            if (_showScript)
              for (final l in lines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${l['who']}: ${l['text']}'),
                  subtitle: Text([if (Store.i.showPinyin) '${l['reading'] ?? ''}', '${l['vi']}'].where((x) => x.isNotEmpty).join('\n')),
                  trailing: SpeakButton('${l['text']}', lang: Store.i.lang, size: 36),
                ),
          ],
        ]),
      ),
    );
  }
}
