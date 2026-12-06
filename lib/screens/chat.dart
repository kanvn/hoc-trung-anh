import 'dart:convert';
import 'package:flutter/material.dart';
import '../data.dart';
import '../gemini.dart';
import '../stt.dart';
import '../widgets.dart';
import 'characters.dart';
import '../text_util.dart';

class Msg {
  final bool me;
  final String text;
  final String reading;
  final String vi;
  final Map<String, dynamic>? fix;
  final String question, qReading, qVi; // (3) câu hỏi mở để duy trì hội thoại
  Msg(this.me, this.text, {this.reading = '', this.vi = '', this.fix, this.question = '', this.qReading = '', this.qVi = ''});
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<Msg> _msgs = [];
  String _topic = Store.i.chatTopic;
  String _lang = Store.i.lang;
  bool _busy = false;
  bool _mic = false;

  bool get _free => _topic == 'free';

  String get _role {
    switch (_topic) {
      case 'free':
        return 'giáo viên ${_lang == 'zh' ? 'tiếng Trung' : 'tiếng Anh'} bản xứ, trò chuyện tự do về cuộc sống, sở thích, công việc';
      case 'sales':
        return 'khách mua hàng (buyer) đến từ Đài Loan đang hỏi về đơn hàng giày';
      case 'production':
        return 'quản đốc xưởng sản xuất người Trung Quốc';
      case 'shoes':
        return 'kỹ thuật viên phát triển mẫu giày của brand';
      case 'textile':
        return 'nhà cung cấp vải đến từ Quảng Châu';
      case 'food':
        return 'khách hàng đang được mời ăn tối tại nhà hàng ở TP.HCM';
      case 'solvent':
        return 'nhà cung cấp hoá chất/dung môi và keo';
      case 'qa':
        return 'chuyên gia đánh giá (auditor) của brand đến kiểm tra lab và hệ thống ISO';
      case 'iso':
        return 'chuyên gia đánh giá chứng nhận ISO (9001/14001/45001/17025) đang đánh giá hệ thống của công ty';
      case 'audit':
        return 'auditor của brand đi kiểm xưởng (an toàn, lao động, PCCC, hồ sơ)';
      case 'sell_fabric':
        return 'khách hàng Trung Quốc muốn mua vải, hỏi giá, mẫu, MOQ';
      case 'sell_food':
        return 'nhà nhập khẩu thực phẩm Đài Loan muốn mua hàng của anh';
      case 'plastic':
        return 'nhà cung cấp hạt nhựa / bao bì nhựa đến từ Thâm Quyến';
      case 'bags':
        return 'khách đặt hàng túi xách, ba lô, hỏi về mẫu, chất liệu, giá';
      case 'sell_shoes':
        return 'khách buôn giày muốn đặt đơn hàng, hỏi size, giá FOB, MOQ';
      case 'accessory':
        return 'nhà cung cấp phụ liệu (khoá kéo, nút, nhãn) đến từ Chiết Giang';
      default:
        return 'đồng nghiệp văn phòng trong công ty';
    }
  }

  String get _system {
    final zh = _lang == 'zh';
    return '''
Bạn tên là ${Store.i.tutorName}, gia sư ${zh ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} kiêm bạn luyện hội thoại cho ${Store.i.name} (người Việt, quản lý QA/lab ở nhà máy giày – vải). Trình độ: ${zh ? Store.i.hskLevel : Store.i.enLevel}. ${Store.i.regionHint}
Bạn là giáo viên ${zh ? 'tiếng Trung' : 'tiếng Anh'} bản xứ. ${_free ? 'Trò chuyện tự do với ${Store.i.name}' : 'Hãy nhập vai: $_role'}, nói bằng ${zh ? 'tiếng Trung' : 'tiếng Anh'} đúng trình độ ${zh ? Store.i.hskLevel : Store.i.enLevel} (từ vựng, ngữ pháp vừa sức).
Mỗi lượt trả lời luôn gồm đúng 3 phần:
(1) "fix": sửa lỗi ngữ pháp hoặc cách dùng từ chưa tự nhiên trong câu ${Store.i.name} vừa nói (nếu có; câu đã tốt thì để null). Nếu ${Store.i.name} viết tiếng Việt, đưa cách nói câu đó bằng ${zh ? 'tiếng Trung' : 'tiếng Anh'}.
(2) "reply": câu trả lời tự nhiên của bạn (1–2 câu ngắn, như người bản xứ nói ngoài đời) kèm ${zh ? 'pinyin' : 'phiên âm nếu cần'}.
(3) "question": một câu hỏi mở ngắn gọn để duy trì cuộc hội thoại.
Luôn trả về JSON:
{"fix": null hoặc {"score": 1-10, "better":"câu của ${Store.i.name} viết lại đúng/tự nhiên hơn","explain":"chỉ rõ lỗi gì và vì sao, ngắn gọn bằng tiếng Việt"},
"reply":"câu trả lời","reading":"${zh ? 'pinyin có dấu thanh' : ''}","vi":"dịch tiếng Việt",
"question":"câu hỏi mở","qReading":"${zh ? 'pinyin có dấu thanh' : ''}","qVi":"dịch tiếng Việt"}''';
  }

  List<Map<String, dynamic>> _history() => [
        for (final m in _msgs)
          {
            'role': m.me ? 'user' : 'model',
            'parts': [
              {'text': m.me ? m.text : jsonEncode({'reply': m.text, 'question': m.question})}
            ]
          }
      ];

  // ----- Hội thoại offline theo kịch bản (không cần AI) -----
  List<Map<String, String>> _script = [];
  int _si = 0; // vị trí dòng kế tiếp trong kịch bản

  /// Máy nói dòng _si, dòng _si+1 là câu gợi ý cho anh nói.
  void _botScriptTurn({Map<String, dynamic>? fix}) {
    if (_si >= _script.length) {
      _msgs.add(Msg(false, _lang == 'zh' ? '今天就练到这里，辛苦了！' : 'Great job today!',
          vi: 'Hết kịch bản — bấm ⟳ để luyện bài khác.', fix: fix));
      return;
    }
    final line = _script[_si];
    final next = _si + 1 < _script.length ? _script[_si + 1] : null;
    _msgs.add(Msg(false, line['text']!,
        reading: line['reading'] ?? '', vi: line['vi'] ?? '', fix: fix,
        question: next == null ? '' : 'Gợi ý: ${next['text']}', qReading: next?['reading'] ?? '', qVi: next?['vi'] ?? ''));
    _si += 1;
  }

  Future<void> _offlineSend(String text, bool preset) async {
    setState(() {
      if (preset) {
        _script = Store.i.offlineDialogue(_topic);
        _si = 0;
        _msgs.clear();
      } else {
        _msgs.add(Msg(true, text));
      }
    });
    if (_script.length < 2) {
      setState(() => _msgs.add(Msg(false, 'Chưa có hội thoại mẫu offline.',
          vi: 'Hãy tạo bài học hằng ngày hoặc Kho 500 câu (Chủ đề) để có kịch bản luyện không cần AI.')));
      return;
    }
    Map<String, dynamic>? fix;
    if (!preset && _si < _script.length) {
      // anh nói dòng _si → chấm so với câu mẫu, rồi máy nói dòng tiếp
      final expect = _script[_si];
      final r = offlineSpeakScore(expect['text']!, text, _lang);
      final sc = (r['score'] as num).round();
      if (sc < 85) {
        fix = {'score': (sc / 10).round(), 'better': expect['text'], 'explain': 'Câu mẫu theo kịch bản. ${r['tips']}'};
        if (sc < 60) await Store.i.addMistake('$text → ${expect['text']}');
      }
      _si += 1;
    }
    setState(() => _botScriptTurn(fix: fix));
    await Store.i.markStudied();
    _toEnd();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    if (!Store.i.aiOn) {
      _input.clear();
      if (preset != null) {
        toast(context, 'Tính năng này cần AI (đang dùng chế độ không AI).');
        return;
      }
      await _offlineSend(text, false);
      return;
    }
    _input.clear();
    setState(() {
      _msgs.add(Msg(true, text));
      _busy = true;
    });
    _toEnd();
    try {
      final raw = await Store.i.ai.generate(system: _system, contents: _history(), json: true);
      final j = Map<String, dynamic>.from(await _parse(raw));
      final fix = j['fix'] is Map ? Map<String, dynamic>.from(j['fix']) : null;
      _msgs.add(Msg(false, '${j['reply'] ?? ''}',
          reading: '${j['reading'] ?? ''}', vi: '${j['vi'] ?? ''}', fix: fix,
          question: '${j['question'] ?? ''}', qReading: '${j['qReading'] ?? ''}', qVi: '${j['qVi'] ?? ''}'));

      if (fix != null) {
        await Store.i.appendNotebook('- ✍️ Câu: "$text" → **${fix['better']}** (${fix['score']}/10) — ${fix['explain']}');
        if ((fix['score'] ?? 10) is num && (fix['score'] as num) < 7) {
          await Store.i.addMistake('$text → ${fix['better']}');
        }
      }
      await Store.i.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _toEnd();
  }

  Future<dynamic> _parse(String raw) async {
    try {
      final j = Gemini.parseJson(raw);
      if (j is Map) return j;
    } catch (_) {}
    return {'reply': raw, 'vi': '', 'fix': null};
  }

  Future<void> _suggest() async {
    if (_busy) return;
    if (!Store.i.aiOn) {
      if (_si < _script.length) _input.text = _script[_si]['text'] ?? '';
      return;
    }
    setState(() => _busy = true);
    try {
      final last = _msgs.lastWhere((m) => !m.me, orElse: () => Msg(false, '')).text;
      final j = await Store.i.ai.askJson(
          'Gợi ý 1 câu trả lời ngắn, tự nhiên bằng ${_lang == 'zh' ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} cho câu: "$last" '
          '(vai của ${Store.i.name}: nhân viên QA nhà máy giày Việt Nam). Trả JSON {"text":""}', cache: true);
      _input.text = '${j['text'] ?? ''}';
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _toggleMic() async {
    if (_mic) {
      await Stt.stop();
      setState(() => _mic = false);
      return;
    }
    final ok = await Stt.start(_lang, (t, fin) {
      _input.text = t;
      if (fin && mounted) setState(() => _mic = false);
    });
    if (!ok && mounted) toast(context, 'Máy chưa cho phép micro / nhận dạng giọng nói');
    if (mounted) setState(() => _mic = ok);
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  void _restart() {
    if (!Store.i.aiOn) {
      _offlineSend('', true);
      return;
    }
    setState(() => _msgs.clear());
    _send(_lang == 'zh' ? '你好！（Bắt đầu hội thoại, bạn nói trước nhé）' : 'Hello! (Bắt đầu hội thoại, bạn nói trước nhé)');
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    if (s.chatTopic != _topic && _msgs.isEmpty) _topic = s.chatTopic;
    if (s.lang != _lang && _msgs.isEmpty) _lang = s.lang;
    final t = topicById(_topic);
    return Column(children: [
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(children: [
          GestureDetector(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const CharactersScreen()));
              if (mounted) setState(() {});
            },
            child: s.avatars['tutor'] != null
                ? AiAvatar('tutor', label: s.tutorName, size: 40)
                : Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: SIcon(t.icon, color: t.color, size: 22),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${Store.i.tutorName} · ${_free ? 'Trò chuyện tự do' : t.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
              Text('Vai: $_role', style: const TextStyle(fontSize: 12, color: C.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: 'Đổi chủ đề',
            icon: const Icon(Icons.swap_horiz),
            onSelected: (v) {
              s.chatTopic = v;
              setState(() {
                _topic = v;
                _lang = s.lang;
              });
              _restart();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'free', child: Text('Giáo viên bản xứ · nói chuyện tự do')),
              for (final x in topics) PopupMenuItem(value: x.id, child: Text(x.name)),
            ],
          ),
          IconButton(tooltip: 'Hội thoại mới', onPressed: _restart, icon: const Icon(Icons.refresh)),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: _msgs.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SIcon(Ico.chat, color: _lang == 'zh' ? C.red : C.blue, size: 44),
                    const SizedBox(height: 10),
                    Text('Luyện hội thoại ${_lang == 'zh' ? 'tiếng Trung' : 'tiếng Anh'} — AI nhập vai $_role. Mỗi lượt: (1) sửa câu của anh, (2) trả lời kèm pinyin, (3) hỏi lại để anh nói tiếp.',
                        textAlign: TextAlign.center, style: const TextStyle(color: C.muted, height: 1.5)),
                    const SizedBox(height: 14),
                    FilledButton(onPressed: _restart, child: const Text('Bắt đầu')),
                  ]),
                ),
              )
            : ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [for (final m in _msgs) ..._bubble(m), if (_busy) const _Typing()],
              ),
      ),
      if (_msgs.isNotEmpty)
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            ActionChip(label: const Text('Gợi ý trả lời'), onPressed: _suggest),
            const SizedBox(width: 8),
            ActionChip(label: const Text('Giải thích câu vừa rồi'), onPressed: () => _send('Giải thích ngữ pháp và từ vựng câu bạn vừa nói bằng tiếng Việt (vẫn trả JSON, để giải thích ở "vi").')),
          ]),
        ),
      const SttIndicator(),
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(hintText: 'Gõ tiếng Trung, Anh hoặc Việt…', isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: _mic ? 'Dừng nghe' : 'Nói',
            style: IconButton.styleFrom(backgroundColor: _mic ? C.red : C.greenBg, minimumSize: const Size(46, 46)),
            onPressed: _toggleMic,
            icon: SIcon(Ico.mic, color: _mic ? Colors.white : C.green),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: 'Gửi',
            style: IconButton.styleFrom(backgroundColor: C.red, minimumSize: const Size(46, 46)),
            onPressed: _busy ? null : () => _send(),
            icon: const SIcon(Ico.send, color: Colors.white),
          ),
        ]),
      ),
    ]);
  }

  List<Widget> _bubble(Msg m) {
    final zh = _lang == 'zh';
    final f = m.fix;
    final w = <Widget>[
      if (f != null) _fixCard(f),
      Align(
        alignment: m.me ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          constraints: const BoxConstraints(maxWidth: 300),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: m.me ? (zh ? C.red : C.blue) : Colors.white,
            border: m.me ? null : Border.all(color: C.line),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(m.me ? 18 : 4),
              bottomRight: Radius.circular(m.me ? 4 : 18),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.text, style: TextStyle(fontSize: 16, height: 1.45, color: m.me ? Colors.white : C.ink)),
            if (!m.me && Store.i.showPinyin && _lang == 'zh' && (m.reading.isNotEmpty || Store.i.autoPinyin(m.text).isNotEmpty))
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: PinyinText(m.reading.isNotEmpty ? m.reading : Store.i.autoPinyin(m.text), size: 12)),
            if (!m.me && m.vi.isNotEmpty) Text(m.vi, style: const TextStyle(fontSize: 12, color: C.muted)),
            if (!m.me)
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: () => Speaker.say(m.text, lang: _lang, voice: Store.i.tutorVoice, localSid: Store.i.charSid['tutor']),
                  child: Padding(padding: const EdgeInsets.all(4), child: SIcon(Ico.speaker, size: 18, color: zh ? C.red : C.blue)),
                ),
              ),
          ]),
        ),
      ),
      if (!m.me && m.question.isNotEmpty) _questionCard(m),
    ];
    return w;
  }

  Widget _questionCard(Msg m) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          constraints: const BoxConstraints(maxWidth: 300),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.blueBg, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Câu hỏi cho anh', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.blue)),
            const SizedBox(height: 2),
            Text(m.question, style: const TextStyle(fontSize: 16, height: 1.45)),
            if (Store.i.showPinyin && _lang == 'zh')
              Builder(builder: (_) {
                final q = m.question.replaceFirst('Gợi ý: ', '');
                final py = m.qReading.isNotEmpty ? m.qReading : Store.i.autoPinyin(q);
                return py.isEmpty ? const SizedBox() : PinyinText(py, size: 12);
              }),
            if (m.qVi.isNotEmpty) Text(m.qVi, style: const TextStyle(fontSize: 12, color: C.muted)),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => Speaker.say(m.question, lang: _lang, voice: Store.i.tutorVoice, localSid: Store.i.charSid['tutor']),
                child: const Padding(padding: EdgeInsets.all(4), child: SIcon(Ico.speaker, size: 18, color: C.blue)),
              ),
            ),
          ]),
        ),
      );

  Widget _fixCard(Map<String, dynamic> f) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF8EC), border: Border.all(color: const Color(0xFFF1D9A8)), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SIcon(Ico.pen, color: C.amber, size: 16),
            const SizedBox(width: 6),
            Text('(1) Sửa câu · ${f['score'] ?? '-'}/10', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.amber)),
          ]),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => Speaker.say('${f['better']}', lang: _lang),
            child: Text('${f['better']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.4)),
          ),
          const SizedBox(height: 4),
          Text('${f['explain']}', style: const TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
          const SizedBox(height: 4),
          const Text('Đã ghi vào sổ tay .md', style: TextStyle(fontSize: 12, color: C.green)),
        ]),
      );
}

class _Typing extends StatelessWidget {
  const _Typing();
  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.all(8),
          child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
}
