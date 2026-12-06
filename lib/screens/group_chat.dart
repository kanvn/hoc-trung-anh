import 'package:flutter/material.dart';
import '../data.dart';
import '../gemini.dart';
import '../stt.dart';
import '../widgets.dart';

class Persona {
  final String name, role, style;
  final Color color;
  final String defaultVoice; // vùng-giới tính-tuổi, vd. cn-m-young
  const Persona(this.name, this.role, this.style, this.color, this.defaultVoice);
  VoiceProfile get voice => VoiceProfile.parse(Store.i.personaVoices[name] ?? defaultVoice);
}

const _zhFriends = [
  Persona('小王', 'Tiểu Vương · đồng nghiệp QC người Trung Quốc đại lục', 'nói nhanh, thân thiện, hay dùng khẩu ngữ đại lục, hay hỏi chuyện xưởng', Color(0xFF1D4AA8), 'cn-m-young'),
  Persona('林小姐', 'Cô Lâm · khách mua người Đài Loan', 'lịch sự nhưng khó tính về chất lượng, hỏi về mẫu, test, giao hàng', Color(0xFF7A2E8E), 'tw-f-adult'),
];
const _enFriends = [
  Persona('Mike', 'Mike · brand QA auditor (Mỹ)', 'direct, asks about lab tests, CAPs and compliance', Color(0xFF1D4AA8), 'cn-m-adult'),
  Persona('Priya', 'Priya · merchandiser (Ấn Độ)', 'friendly, chases samples, prices and delivery dates', Color(0xFF7A2E8E), 'cn-f-young'),
];

class GMsg {
  final String who; // 'me' | tên nhân vật | 'tutor'
  final String text, reading, vi;
  GMsg(this.who, this.text, {this.reading = '', this.vi = ''});
}

/// Nhóm chat 4 người: người học + 2 bạn AI + gia sư AI (chỉ xuất hiện khi cần sửa lỗi).
class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({super.key});
  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<GMsg> _msgs = [];
  bool _busy = false, _mic = false, _autoVoice = true;
  String _topic = 'food';
  late final String _lang = Store.i.lang;

  List<Persona> get _friends => _lang == 'zh' ? _zhFriends : _enFriends;
  Persona? _p(String who) => _friends.where((p) => p.name == who).firstOrNull;

  String get _system {
    final zh = _lang == 'zh';
    final t = topicById(_topic);
    final f = _friends;
    return '''
Đây là nhóm chat luyện ${zh ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} có 4 người: ${Store.i.name} (người học, người Việt, quản lý QA/lab nhà máy giày – vải), ${f[0].name} (${f[0].role}; ${f[0].style}), ${f[1].name} (${f[1].role}; ${f[1].style}) và ${Store.i.tutorName} (gia sư người Việt).
Bối cảnh: ${t.name} (${t.hint}). Trình độ ${Store.i.name}: ${zh ? Store.i.hskLevel : Store.i.enLevel}.
Bạn đóng vai ${f[0].name}, ${f[1].name} và ${Store.i.tutorName}.${zh ? ' Luôn viết chữ ${Store.i.zhScript}. Người Đài Loan dùng từ ngữ, cách nói kiểu Đài Loan (vd. 很棒耶、超…的、好喔); người đại lục nói kiểu đại lục.' : ''} Mỗi lượt cho 1–2 bạn nói (mỗi người 1–2 câu ngắn, tự nhiên, có thể nói với nhau hoặc hỏi ${Store.i.name}), luôn kết thúc bằng một câu hỏi để ${Store.i.name} trả lời.
Nếu câu của ${Store.i.name} sai hoặc chưa tự nhiên, thêm 1 lượt "${Store.i.tutorName}" (gia sư, nói tiếng Việt) chỉ ra câu đúng và giải thích ngắn. Nếu ${Store.i.name} viết tiếng Việt, ${Store.i.tutorName} chỉ cách nói.
Trả về JSON: {"turns":[{"who":"${f[0].name}|${f[1].name}|${Store.i.tutorName}","text":"","reading":"${zh ? 'pinyin' : ''}","vi":"dịch tiếng Việt"}]}''';
  }

  List<Map<String, dynamic>> _history() => [
        for (final m in _msgs)
          {
            'role': m.who == 'me' ? 'user' : 'model',
            'parts': [
              {'text': m.who == 'me' ? m.text : '${m.who}: ${m.text}'}
            ]
          }
      ];

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    _input.clear();
    setState(() {
      if (preset == null) _msgs.add(GMsg('me', text));
      _busy = true;
    });
    _toEnd();
    try {
      final contents = _history();
      if (preset != null) {
        contents.add({
          'role': 'user',
          'parts': [
            {'text': preset}
          ]
        });
      }
      // Gemini yêu cầu lượt cuối là user và các lượt xen kẽ; gộp các lượt model liền nhau.
      final merged = <Map<String, dynamic>>[];
      for (final c in contents) {
        if (merged.isNotEmpty && merged.last['role'] == c['role']) {
          final prev = (merged.last['parts'] as List).first['text'];
          merged.last['parts'] = [
            {'text': '$prev\n${(c['parts'] as List).first['text']}'}
          ];
        } else {
          merged.add(Map<String, dynamic>.from(c));
        }
      }
      final raw = await Store.i.ai.generate(system: _system, contents: merged, json: true);
      final j = Gemini.parseJson(raw);
      final turns = (j is Map ? j['turns'] as List? : null) ?? [];
      for (final t in turns) {
        final m = GMsg('${t['who']}', '${t['text']}', reading: '${t['reading'] ?? ''}', vi: '${t['vi'] ?? ''}');
        setState(() => _msgs.add(m));
        _toEnd();
        if (m.who == Store.i.tutorName) {
          await Store.i.appendNotebook('- 👥 Nhóm chat — ${Store.i.tutorName}: ${m.text}');
        } else if (_autoVoice) {
          await Speaker.say(m.text, lang: _lang, voice: m.who == Store.i.tutorName ? Store.i.tutorVoice : _p(m.who)?.voice, localSid: Store.i.charSid[m.who == Store.i.tutorName ? 'tutor' : m.who], wait: true);
        }
      }
      await Store.i.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
    _toEnd();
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

  void _start() {
    setState(() => _msgs.clear());
    _send('(Bắt đầu: hai bạn chào ${Store.i.name} và mở đầu câu chuyện theo bối cảnh.)');
  }

  @override
  Widget build(BuildContext context) {
    final f = _friends;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(children: [
              IconButton(tooltip: 'Quay lại', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.chevron_left)),
              _avatar(f[0]),
              const SizedBox(width: 4),
              _avatar(f[1]),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Nhóm: ${f[0].name}, ${f[1].name} & ${Store.i.tutorName}', style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                  Text(topicById(_topic).name, style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
              IconButton(
                tooltip: 'Giọng từng người',
                onPressed: _voiceDialog,
                icon: const Icon(Icons.record_voice_over_outlined),
              ),
              IconButton(
                tooltip: _autoVoice ? 'Tắt tự đọc' : 'Bật tự đọc',
                onPressed: () => setState(() => _autoVoice = !_autoVoice),
                icon: Icon(_autoVoice ? Icons.volume_up : Icons.volume_off),
              ),
              PopupMenuButton<String>(
                tooltip: 'Đổi bối cảnh',
                icon: const Icon(Icons.swap_horiz),
                onSelected: (v) {
                  setState(() => _topic = v);
                  _start();
                },
                itemBuilder: (_) => [for (final x in topics) PopupMenuItem(value: x.id, child: Text(x.name))],
              ),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: _msgs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final p in f) Text('${p.name} — ${p.role}', textAlign: TextAlign.center, style: TextStyle(color: p.color, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text('${Store.i.tutorName} (gia sư) sẽ nhảy vào sửa khi anh nói sai.', style: const TextStyle(color: C.muted)),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: _start, child: const Text('Vào nhóm')),
                      ]),
                    ),
                  )
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final m in _msgs) _bubble(m),
                      if (_busy) const Padding(padding: EdgeInsets.all(8), child: Text('…đang gõ', style: TextStyle(color: C.muted))),
                    ],
                  ),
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
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Nói với cả nhóm…', isDense: true),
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
        ]),
      ),
    );
  }

  Future<void> _voiceDialog() async {
    final s = Store.i;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) {
        Widget row(Persona p) {
          final v = p.voice;
          void set(VoiceProfile nv) {
            s.personaVoices[p.name] = nv.code;
            s.saveSettings(notify: false);
            setSt(() {});
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _avatar(p),
                const SizedBox(width: 8),
                Expanded(child: Text(p.role, style: TextStyle(fontWeight: FontWeight.w700, color: p.color))),
                IconButton(
                  tooltip: 'Nghe thử',
                  onPressed: () => Speaker.say(_lang == 'zh' ? '你好，我是${p.name}。今天的样品已经检查好了。' : 'Hi, I am ${p.name}. The samples are ready.', localSid: Store.i.charSid[p.name],
                      lang: _lang, voice: v),
                  icon: const Icon(Icons.play_circle_outline),
                ),
              ]),
              VoiceChips(value: v, showRegion: _lang == 'zh', onChanged: set),
            ]),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Giọng từng người trong nhóm', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final p in _friends) row(p),
            ]),
          ),
        );
      }),
    );
    if (mounted) setState(() {});
  }

  Widget _avatar(Persona p) => AiAvatar(p.name, label: p.name, color: p.color, size: 32);

  Widget _bubble(GMsg m) {
    final me = m.who == 'me';
    final tutor = m.who == Store.i.tutorName;
    final p = _p(m.who);
    final zh = _lang == 'zh';
    if (tutor) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF8EC), border: Border.all(color: const Color(0xFFF1D9A8)), borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SIcon(Ico.pen, color: C.amber, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(m.text, style: const TextStyle(fontSize: 14, height: 1.45))),
        ]),
      );
    }
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: me ? (zh ? C.red : C.blue) : Colors.white,
          border: me ? null : Border.all(color: (p?.color ?? C.line).withValues(alpha: .4)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!me) Text(p?.role ?? m.who, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p?.color ?? C.muted)),
          Text(m.text, style: TextStyle(fontSize: 16, height: 1.45, color: me ? Colors.white : C.ink)),
          if (!me && Store.i.showPinyin && m.reading.isNotEmpty) PinyinText(m.reading, size: 12),
          if (!me && m.vi.isNotEmpty) Text(m.vi, style: const TextStyle(fontSize: 12, color: C.muted)),
          if (!me)
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => Speaker.say(m.text, lang: _lang, voice: p?.voice ?? Store.i.tutorVoice, localSid: Store.i.charSid[p?.name ?? 'tutor']),
                child: Padding(padding: const EdgeInsets.all(4), child: SIcon(Ico.speaker, size: 18, color: p?.color ?? C.blue)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Tất cả nhân vật trong nhóm chat (cho màn "Nhân vật AI").
List<Persona> get allPersonas => [..._zhFriends, ..._enFriends];
