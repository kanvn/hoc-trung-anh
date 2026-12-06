import 'package:flutter/material.dart';
import '../data.dart';
import '../gemini.dart';
import '../widgets.dart';
import 'reading.dart';

/// Dán đoạn văn tiếng Trung → tách từ, hiện pinyin trên đầu chữ, chạm từ để tra.
/// Offline: tách theo bộ từ HSK + thẻ của mình. Có API key: AI tách chuẩn + dịch từng câu.
class ReaderScreen extends StatefulWidget {
  final String initial;
  const ReaderScreen({super.key, this.initial = ''});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final s = Store.i;
  late final _in = TextEditingController(text: widget.initial);
  List<Map<String, dynamic>> _lines = [];
  bool _busy = false, _ai = false;

  static List<String> _sentences(String text) {
    final out = <String>[];
    final b = StringBuffer();
    for (final ch in text.characters) {
      if (ch == '\n') {
        if (b.toString().trim().isNotEmpty) out.add(b.toString().trim());
        b.clear();
        continue;
      }
      b.write(ch);
      if ('。！？；!?'.contains(ch)) {
        out.add(b.toString().trim());
        b.clear();
      }
    }
    if (b.toString().trim().isNotEmpty) out.add(b.toString().trim());
    return out;
  }

  Future<void> _offline() async {
    FocusScope.of(context).unfocus();
    await s.ensureHsk();
    setState(() {
      _ai = false;
      _lines = [
        for (final line in _sentences(_in.text)) {'text': line, 'vi': '', 'tokens': s.segmentOffline(line)}
      ];
    });
  }

  Future<void> _withAi() async {
    final text = _in.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final j = await s.ai.askJson('''
Tách đoạn văn tiếng Trung sau thành từng câu, mỗi câu tách thành từ (giữ nguyên chữ gốc, không đổi giản/phồn thể), cho người Việt trình độ ${s.hskLevel}.
Đoạn văn:
$text
Trả JSON: {"lines":[{"text":"câu gốc","vi":"dịch tiếng Việt tự nhiên","tokens":[{"w":"từ","p":"pinyin có dấu thanh (để trống nếu là dấu câu)","vi":"nghĩa tiếng Việt theo ngữ cảnh (để trống nếu là dấu câu)","new":true nếu từ khó so với trình độ}]}]}''', temperature: 0.2, cache: true);
      final lines = j is Map ? (j['lines'] as List? ?? []) : Gemini.asList(j);
      setState(() {
        _ai = true;
        _lines = [for (final l in lines) Map<String, dynamic>.from(l as Map)];
      });
      await s.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Đọc văn bản', sub: 'Pinyin trên đầu chữ · chạm từ để tra', showBack: true),
          const SizedBox(height: 14),
          TextField(
            controller: _in,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(hintText: 'Dán đoạn tiếng Trung vào đây (email, tin WeChat, báo cáo, bài báo…)'),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.ink),
                onPressed: _offline,
                icon: const Icon(Icons.text_fields, size: 18),
                label: const Text('Gắn pinyin'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : _withAi,
                icon: _busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const SIcon(Ico.spark, color: Colors.white, size: 18),
                label: const Text('AI tách & dịch'),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('“Gắn pinyin” chạy không cần mạng (theo bộ từ HSK). “AI tách & dịch” chính xác hơn và có nghĩa tiếng Việt từng câu.',
              style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
          const SizedBox(height: 16),
          if (_lines.isNotEmpty)
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(_ai ? 'Kết quả AI' : 'Pinyin tự động (offline)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
                  ),
                  TextButton.icon(
                    onPressed: () => Speaker.say(_lines.map((l) => l['text']).join(), lang: 'zh'),
                    icon: const Icon(Icons.volume_up, size: 18),
                    label: const Text('Đọc cả đoạn'),
                  ),
                ]),
                const SizedBox(height: 6),
                for (final l in _lines) TokenLine(l),
              ]),
            ),
        ]),
      ),
    );
  }
}
