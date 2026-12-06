import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';

/// Dán link YouTube → Gemini xem video, chép lời từng câu (kèm pinyin, dịch, mốc giây)
/// → luyện từng câu: mở video đúng giây, nghe lại bằng giọng máy, chép chính tả.
class YoutubeScreen extends StatefulWidget {
  const YoutubeScreen({super.key});
  @override
  State<YoutubeScreen> createState() => _YoutubeScreenState();
}

class _YoutubeScreenState extends State<YoutubeScreen> {
  final _url = TextEditingController();
  bool _loading = false;
  List<Map<String, dynamic>> _lines = [];
  String _title = '';
  int _open = -1;
  bool _hideText = false;
  final Map<int, TextEditingController> _typed = {};

  Future<void> _transcribe() async {
    final u = _url.text.trim();
    if (!u.contains('youtu')) {
      toast(context, 'Dán link YouTube (youtube.com hoặc youtu.be)');
      return;
    }
    setState(() => _loading = true);
    final s = Store.i;
    final zh = s.lang == 'zh';
    final cacheKey = '${s.lang}|${s.zhScript}|$u';
    final cached = await s.cacheGet('youtube', cacheKey);
    if (cached is Map) {
      _title = '${cached['title'] ?? ''}';
      _lines = [for (final l in (cached['lines'] as List? ?? [])) Map<String, dynamic>.from(l)];
      if (mounted) {
        setState(() => _loading = false);
        toast(context, 'Mở lại bản đã lưu trên máy (không tốn lượt AI)');
      }
      return;
    }
    try {
      final j = await s.ai.askJsonParts([
        {
          'fileData': {'fileUri': u}
        },
        {
          'text': '''
Chép lại lời nói ${zh ? 'tiếng Trung (chữ ${Store.i.zhScript})' : 'tiếng Anh'} trong video này thành từng câu ngắn, tối đa 40 câu đầu.
JSON: {"title":"tên video tiếng Việt ngắn","lines":[{"start":giây bắt đầu (số),"text":"câu gốc","reading":"${zh ? 'pinyin có dấu' : ''}","vi":"dịch tiếng Việt","words":[{"term":"","reading":"","vi":""}] (0-2 từ đáng học, trình độ ${s.level})}]}'''
        },
      ]);
      _title = '${j['title'] ?? ''}';
      _lines = [for (final l in (j['lines'] as List? ?? [])) Map<String, dynamic>.from(l)];
      if (_lines.isNotEmpty) await s.cachePut('youtube', cacheKey, {'title': _title, 'lines': _lines});
      await s.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openAt(num sec) async {
    var u = _url.text.trim();
    u += (u.contains('?') ? '&' : '?') + 't=${sec.floor()}s';
    await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
  }

  Future<void> _saveWords() async {
    final s = Store.i;
    final list = <VCard>[];
    for (final l in _lines) {
      for (final w in (l['words'] as List? ?? [])) {
        final m = Map<String, dynamic>.from(w);
        m['ex'] = l['text'];
        m['exVi'] = l['vi'];
        list.add(VCard.fromAi(m, s.lang, 'office'));
      }
    }
    final n = await s.addCards(list);
    final md = StringBuffer('### Video: $_title\n${_url.text.trim()}\n');
    for (final c in list) {
      md.writeln('- **${c.term}** ${c.reading} — ${c.vi}');
    }
    await s.appendNotebook(md.toString());
    if (mounted) toast(context, 'Đã thêm $n từ vào thẻ ôn tập và sổ tay');
  }

  @override
  Widget build(BuildContext context) {
    final zh = Store.i.lang == 'zh';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader(_title.isEmpty ? 'Luyện nghe YouTube' : _title, sub: 'AI chép lời từng câu để luyện', showBack: true),
          const SizedBox(height: 16),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://www.youtube.com/watch?v=…', prefixIcon: Icon(Icons.link)),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _loading ? null : _transcribe,
            icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
            label: Text(_loading ? 'Gemini đang xem video… (có thể mất 1–2 phút)' : 'Chép lời video'),
          ),
          const SizedBox(height: 6),
          const Text('Nên chọn video ngắn (< 10 phút), công khai. Video dài tốn nhiều lượt Gemini.',
              style: TextStyle(fontSize: 12, color: C.muted)),
          if (_lines.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${_lines.length} câu', style: const TextStyle(fontWeight: FontWeight.w700))),
              FilterChip(label: const Text('Ẩn chữ (chép chính tả)'), selected: _hideText, onSelected: (v) => setState(() => _hideText = v)),
            ]),
            const SizedBox(height: 4),
            OutlinedButton.icon(onPressed: _saveWords, icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Lưu từ mới vào thẻ ôn tập')),
            const SizedBox(height: 8),
            for (var i = 0; i < _lines.length; i++) _line(i, zh),
          ],
        ]),
      ),
    );
  }

  Widget _line(int i, bool zh) {
    final l = _lines[i];
    final text = '${l['text']}';
    final ctrl = _typed.putIfAbsent(i, () => TextEditingController());
    final hidden = _hideText && ctrl.text.isEmpty;
    final start = (l['start'] is num) ? l['start'] as num : num.tryParse('${l['start']}') ?? 0;
    final mm = '${start ~/ 60}:${(start.floor() % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.all(12),
        onTap: () => setState(() => _open = _open == i ? -1 : i),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(mm, style: const TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(hidden ? '• • • (bấm nghe rồi gõ lại)' : text,
                  style: TextStyle(fontSize: hidden ? 14 : 18, color: hidden ? C.muted : C.ink, height: 1.4)),
            ),
            IconButton(tooltip: 'Mở video ở câu này', onPressed: () => _openAt(start), icon: const Icon(Icons.play_circle_outline)),
            SpeakButton(text, lang: Store.i.lang, size: 36),
          ]),
          if (!hidden && Store.i.showPinyin && '${l['reading'] ?? ''}'.isNotEmpty)
            PinyinText('${l['reading']}', size: 12),
          if (!hidden) Text('${l['vi']}', style: const TextStyle(fontSize: 13)),
          if (_open == i || _hideText) ...[
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'Gõ lại câu nghe được…', isDense: true),
              onSubmitted: (_) {
                setState(() {});
                Store.i.markStudied();
              },
            ),
            if (ctrl.text.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: zh ? 0 : 6, children: [
                for (final u in diffUnits(ctrl.text, text, zh: zh))
                  Text(u.key, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: u.value ? C.green : const Color(0xFFA12A21))),
              ]),
            ],
          ],
        ]),
      ),
    );
  }
}
