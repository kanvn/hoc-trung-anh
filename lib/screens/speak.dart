import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../gemini.dart';
import '../stt.dart';
import '../widgets.dart';

class SpeakScreen extends StatefulWidget {
  const SpeakScreen({super.key});
  @override
  State<SpeakScreen> createState() => _SpeakScreenState();
}

class _SpeakScreenState extends State<SpeakScreen> {
  int _i = 0;
  bool _listening = false;
  bool _busy = false;
  String _heard = '';
  Map<String, dynamic>? _result;
  String _topic = 'production';

  List<Map<String, String>> get _queue => Store.i.speakQueue;

  @override
  void initState() {
    super.initState();
    if (Store.i.speakQueue.isEmpty) {
      final l = Store.i.offlineSentences(_topic, 10);
      if (l.isNotEmpty) Store.i.speakQueue = l;
    }
  }

  Map<String, String> get _fallback {
    // câu mẫu khi chưa có bài AI
    final zh = Store.i.lang == 'zh';
    final c = Store.i.cards.where((x) => x.lang == Store.i.lang && x.ex.isNotEmpty).toList();
    if (c.isEmpty) {
      return zh
          ? {'text': '这条生产线每天可以做三千双鞋。', 'reading': 'Zhè tiáo shēngchǎnxiàn měitiān kěyǐ zuò sānqiān shuāng xié.', 'vi': 'Chuyền này mỗi ngày làm được 3.000 đôi giày.', 'topic': 'production'}
          : {'text': 'The lead time is 45 days after PO.', 'reading': '', 'vi': 'Thời gian giao là 45 ngày sau PO.', 'topic': 'production'};
    }
    final x = c[DateTime.now().day % c.length];
    return {'text': x.ex, 'reading': '', 'vi': x.exVi, 'topic': x.topic};
  }

  Map<String, String> get _cur => _queue.isEmpty ? _fallback : _queue[_i % _queue.length];

  Future<void> _newSentence() async {
    final st = Store.i;
    if (st.apiKey.isEmpty || st.offlineMode) {
      final l = st.offlineSentences(_topic, 10);
      if (l.isEmpty) {
        toast(context, 'Chưa có câu mẫu offline cho chủ đề này. Vào Chủ đề → Kho 500 câu (cần AI 1 lần) hoặc học thêm thẻ có câu ví dụ.');
        return;
      }
      setState(() {
        st.speakQueue = l;
        _i = 0;
        _reset();
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final s = Store.i;
      final t = topicById(_topic);
      final zh = s.lang == 'zh';
      final j = await s.ai.askJson(
          'Tạo 10 câu ${zh ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} để luyện nói, chủ đề "${t.name}" (${t.hint}), trình độ ${s.level}, '
          'là câu ${Store.i.name} (QA nhà máy giày Việt Nam) hay phải nói thật, từ dễ đến khó dần, không trùng ý. Trả JSON [{"text":"","reading":"${zh ? 'pinyin có dấu' : 'IPA'}","vi":"dịch"}]');
      s.speakQueue = [
        for (final e in Gemini.asList(j))
          {'text': '${e['text']}', 'reading': '${e['reading'] ?? ''}', 'vi': '${e['vi']}', 'topic': t.id}
      ];
      _i = 0;
      _reset();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _reset() {
    _heard = '';
    _result = null;
  }

  bool _scoring = false;

  Future<void> _start() async {
    if (_listening || _busy) return;
    await Speaker.stop(); // tắt giọng mẫu để micro không nghe nhầm tiếng loa
    _reset();
    final ok = await Stt.start(Store.i.lang, (t, fin) {
      if (!mounted) return;
      if (t.isNotEmpty) setState(() => _heard = t);
      if (fin) _done();
    });
    if (!ok && mounted) {
      toast(context, 'Máy chưa cho phép micro / chưa có nhận dạng giọng nói. ${Stt.hint()}');
    }
    if (mounted) setState(() => _listening = ok);
  }

  /// Người dùng bấm dừng / thả tay: dừng nghe, kết quả về qua _done().
  Future<void> _stop() async {
    if (!_listening) return;
    await Stt.stop();
  }

  /// Lượt nghe kết thúc (tự dừng khi im lặng, khi lỗi, hoặc khi bấm dừng).
  Future<void> _done() async {
    if (!mounted || _scoring) return;
    setState(() => _listening = false);
    if (_heard.trim().isEmpty) {
      toast(context, Stt.hint());
      return;
    }
    _scoring = true;
    await _score();
    _scoring = false;
  }

  Future<void> _score() async {
    setState(() => _busy = true);
    final s = Store.i;
    final zh = s.lang == 'zh';
    Future<void> offline() async {
      _result = offlineSpeakScore('${_cur['text']}', _heard, s.lang);
      final sc = (_result!['score'] as num).round();
      await s.addSpeakScore(sc);
      if (sc < 70) await s.addMistake('Phát âm: ${_cur['text']} (nghe thành: $_heard)');
    }

    if (s.apiKey.isEmpty || s.offlineMode) {
      await offline();
      if (mounted) setState(() => _busy = false);
      return;
    }
    try {
      final j = await s.ai.askJson('''
Chấm phát âm ${zh ? 'tiếng Trung' : 'tiếng Anh'} cho người Việt.
Câu mẫu: "${_cur['text']}"
Bộ nhận dạng giọng nói nghe được: "$_heard"
Dựa vào chỗ khác nhau giữa 2 câu để đoán từ phát âm sai (${zh ? 'chú ý thanh điệu, âm zh/ch/sh, j/q/x, ü' : 'chú ý âm cuối, trọng âm, th, r/l'}).
Trả JSON: {"score":0-100,"label":"nhận xét 2-3 chữ","words":[{"w":"từ/cụm trong câu mẫu theo thứ tự","ok":"good|warn|bad"}],"tips":"2-3 gợi ý ngắn bằng tiếng Việt, chỉ rõ từ nào và sửa thế nào"}''', temperature: 0.3, cache: true);
      _result = Map<String, dynamic>.from(j);
      final sc = (_result!['score'] as num?)?.round() ?? 0;
      await s.addSpeakScore(sc);
      if (sc < 70) await s.addMistake('Phát âm: ${_cur['text']} (nghe thành: $_heard)');
    } catch (e) {
      await offline(); // AI lỗi / hết lượt → chấm offline
      if (mounted) toast(context, 'AI chưa chấm được, đã chấm offline.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final zh = s.lang == 'zh';
        final cur = _cur;
        final t = topicById(cur['topic'] ?? _topic);
        return ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Luyện nói · ${t.name}',
              sub: _queue.isEmpty ? 'Đọc to câu dưới đây' : 'Câu ${_i % _queue.length + 1} / ${_queue.length} · đọc to câu dưới đây',
              trailing: PopupMenuButton<String>(
                tooltip: 'Câu mới theo chủ đề',
                icon: const SIcon(Ico.spark, color: C.red),
                onSelected: (v) {
                  _topic = v;
                  _newSentence();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(enabled: false, child: Text('AI tạo câu mới theo chủ đề:')),
                  for (final x in topics) PopupMenuItem(value: x.id, child: Text(x.name)),
                ],
              )),
          const SizedBox(height: 16),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SIcon(t.icon, color: t.color, size: 16),
                const SizedBox(width: 6),
                Text(t.name, style: const TextStyle(fontSize: 12, color: C.muted)),
              ]),
              const SizedBox(height: 10),
              Text(cur['text'] ?? '', style: TextStyle(fontSize: zh ? 24 : 21, fontWeight: FontWeight.w700, height: 1.5)),
              if ((cur['reading'] ?? '').isNotEmpty)
                PinyinText(cur['reading']!, size: 14),
              const SizedBox(height: 4),
              Text(cur['vi'] ?? '', style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: () => Speaker.say(cur['text'] ?? '', lang: s.lang, rate: 0.45),
                  icon: const SIcon(Ico.speaker, size: 16),
                  label: const Text('Nghe mẫu'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Speaker.say(cur['text'] ?? '', lang: s.lang, rate: 0.28),
                  icon: const SIcon(Ico.speaker, size: 16),
                  label: const Text('Chậm'),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          if (_heard.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text('Máy nghe được: $_heard', style: const TextStyle(color: C.muted, fontSize: 13)),
            ),
          if (_result != null) _resultCard(_result!),
          const SizedBox(height: 20),
          Center(
            child: GestureDetector(
              onTap: () => _listening ? _stop() : _start(),
              onLongPressStart: (_) => _start(),
              onLongPressEnd: (_) => _stop(),
              child: Semantics(
                button: true,
                label: 'Giữ để nói',
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: _listening ? const Color(0xFF8E1F17) : C.red,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: C.redBg, spreadRadius: _listening ? 18 : 10)],
                  ),
                  alignment: Alignment.center,
                  child: _busy
                      ? const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                      : const SIcon(Ico.mic, color: Colors.white, size: 36),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const SttIndicator(),
          const SizedBox(height: 8),
          Center(
            child: Text(_listening ? 'Đang nghe… thả tay để chấm điểm' : 'Chạm (hoặc giữ) nút để nói · nói xong AI chấm điểm',
                style: const TextStyle(fontSize: 13, color: C.muted)),
          ),
          const SizedBox(height: 16),
          if (_queue.length > 1 && (_i % _queue.length) < _queue.length - 1)
            Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _i++;
                  _reset();
                }),
                child: const Text('Câu tiếp theo →'),
              ),
            )
          else
            Center(
              child: FilledButton.icon(
                onPressed: _busy ? null : _newSentence,
                icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
                label: Text(_queue.isEmpty ? 'Lấy 10 câu để luyện' : 'Xong lượt · 10 câu mới'),
              ),
            ),
        ]);
      },
    );
  }

  Widget _resultCard(Map<String, dynamic> r) {
    final sc = (r['score'] as num?)?.round() ?? 0;
    final col = sc >= 80 ? C.green : (sc >= 60 ? C.amber : const Color(0xFFA12A21));
    final words = (r['words'] as List?) ?? [];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: col, width: 6)),
            alignment: Alignment.center,
            child: Text('$sc', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: col)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['label'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const Text('AI chấm theo từng từ', style: TextStyle(fontSize: 13, color: C.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final w in words)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: w['ok'] == 'good' ? C.greenBg : (w['ok'] == 'warn' ? C.amberBg : C.redBg),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${w['w']}',
                  style: TextStyle(fontSize: 16, color: w['ok'] == 'good' ? C.green : (w['ok'] == 'warn' ? C.amber : const Color(0xFFA12A21)))),
            ),
        ]),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
          child: Text('${r['tips'] ?? ''}', style: const TextStyle(fontSize: 13, height: 1.5)),
        ),
      ]),
    );
  }
}
