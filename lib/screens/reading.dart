import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data.dart';
import '../widgets.dart';
import 'hanzi.dart';

/// Bottom sheet tra 1 từ + thêm vào thẻ ôn.
Future<void> showWordSheet(BuildContext context, Map<String, dynamic> w, {String ex = '', String exVi = ''}) {
  final s = Store.i;
  final term = '${w['w'] ?? w['term'] ?? ''}';
  final reading = '${w['p'] ?? w['reading'] ?? ''}';
  final vi = '${w['vi'] ?? ''}';
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(term, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700))),
            SpeakButton(term, lang: s.lang, size: 48),
          ]),
          PinyinText(reading, size: 18, weight: FontWeight.w600, color: s.lang == 'zh' ? C.red : C.blue),
          const SizedBox(height: 6),
          Text(vi, style: const TextStyle(fontSize: 16)),
          if ('${w['en'] ?? ''}'.isNotEmpty) Text('EN: ${w['en']}', style: const TextStyle(fontSize: 13, color: C.muted)),
          if (s.lang == 'zh' && s.hskLevelOf(term) != null)
            Text('HSK ${s.hskLevelOf(term)}', style: const TextStyle(fontSize: 12, color: C.green, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              final n = await s.addCards([
                VCard.fromAi({'term': term, 'reading': reading, 'vi': vi.isEmpty ? '${w['en'] ?? ''}' : vi, 'other': '${w['en'] ?? ''}', 'ex': ex, 'exVi': exVi}, s.lang, 'office')
              ]);
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) toast(context, n > 0 ? 'Đã thêm “$term” vào thẻ ôn' : '“$term” đã có trong thẻ');
            },
            icon: const Icon(Icons.bookmark_add_outlined),
            label: const Text('Thêm vào thẻ ôn tập'),
          ),
          if (s.lang == 'zh') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => HanziScreen(initial: term)));
              },
              icon: const Icon(Icons.draw_outlined),
              label: const Text('Phân tích chữ & thứ tự nét'),
            ),
          ],
        ]),
      ),
    ),
  );
}

/// Một câu tách thành từ, chạm từ để tra.
class TokenLine extends StatelessWidget {
  final Map<String, dynamic> line;
  const TokenLine(this.line, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final zh = s.lang == 'zh';
    final tokens = (line['tokens'] as List?) ?? [];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: zh ? 2 : 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.end, children: [
          if (tokens.isEmpty) Text('${line['text']}', style: const TextStyle(fontSize: 20)),
          for (final t in tokens)
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: '${t['vi'] ?? ''}'.isEmpty && '${t['p'] ?? ''}'.isEmpty
                  ? null
                  : () => showWordSheet(context, Map<String, dynamic>.from(t), ex: '${line['text']}', exVi: '${line['vi']}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (zh && s.showPinyin) PinyinText('${t['p'] ?? ''}', size: 10),
                  Text('${t['w']}',
                      style: TextStyle(
                        fontSize: 20,
                        height: 1.3,
                        decoration: t['new'] == true ? TextDecoration.underline : null,
                        decorationColor: C.red,
                      )),
                ]),
              ),
            ),
          SpeakButton('${line['text']}', lang: s.lang, size: 30),
        ]),
        const SizedBox(height: 2),
        Text('${line['vi'] ?? ''}', style: const TextStyle(fontSize: 13, color: C.muted)),
      ]),
    );
  }
}

String _tokenSpec(bool zh) =>
    '"tokens":[{"w":"từ","p":"${zh ? 'pinyin có dấu' : 'IPA'}","vi":"nghĩa tiếng Việt (để trống nếu là dấu câu)","new":true nếu từ khó/mới}]';

// ---------------------------------------------------------------------------

/// Truyện ngắn AI dùng từ đã học (comprehensible input).
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key});
  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  Map<String, dynamic>? _story;
  bool _loading = false;
  String _topic = 'production';

  Future<void> _make() async {
    setState(() => _loading = true);
    final s = Store.i;
    final zh = s.lang == 'zh';
    final known = (s.cards.where((c) => c.lang == s.lang && c.reps > 0).toList()..shuffle()).take(25).map((c) => c.term).join('、');
    final fresh = s.dueCards().take(6).map((c) => c.term).join('、');
    final t = topicById(_topic);
    try {
      final j = await s.ai.askJson('''
Viết 1 truyện ngắn ${zh ? 'tiếng Trung chữ ${Store.i.zhScript}' : 'tiếng Anh'} (8–12 câu) cho người học trình độ ${s.level}, bối cảnh "${t.name}" (${t.hint}) ở nhà máy giày – vải Việt Nam, có nhân vật Kan.
Dùng chủ yếu từ dễ và các từ đã biết: $known. Lồng thêm các từ đang ôn: $fresh. Khoảng 90% từ phải dễ hiểu.
JSON: {"title":"","titleVi":"","lines":[{"text":"câu","vi":"dịch",${_tokenSpec(zh)}}],"questions":[{"q":"câu hỏi tiếng Việt","a":"đáp án"}] (2 câu)}''');
      _story = Map<String, dynamic>.from(j);
      await s.saveGenerated('story', _story!);
      await s.markStudied(2);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final lines = (_story?['lines'] as List?) ?? [];
    final qs = (_story?['questions'] as List?) ?? [];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader(_story == null ? 'Truyện ngắn AI' : '${_story!['title']}',
              sub: _story == null ? 'Đọc truyện dùng từ anh đã học · chạm từ để tra' : '${_story!['titleVi']}', showBack: true,
              trailing: Store.i.savedOf('story').isEmpty
                  ? null
                  : PopupMenuButton<int>(
                      tooltip: 'Bài đã lưu trên máy',
                      icon: const Icon(Icons.bookmarks_outlined),
                      onSelected: (i) => setState(() => _story = Map<String, dynamic>.from(Store.i.savedOf('story')[i])),
                      itemBuilder: (_) => [
                        for (final (i, x) in Store.i.savedOf('story').indexed)
                          PopupMenuItem(value: i, child: Text('${x['title']} · ${x['titleVi'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in topics)
              ChoiceChip(label: Text(t.name, style: const TextStyle(fontSize: 12)), selected: _topic == t.id, onSelected: (_) => setState(() => _topic = t.id)),
          ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _make,
            icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
            label: Text(_loading ? 'AI đang viết truyện…' : (_story == null ? 'Viết truyện' : 'Truyện khác')),
          ),
          const SizedBox(height: 16),
          if (_story != null) ...[
            Row(children: [
              const Expanded(child: Text('Chạm vào từ để xem nghĩa · từ gạch đỏ là từ mới', style: TextStyle(fontSize: 12, color: C.muted))),
              TextButton(
                onPressed: () async {
                  for (final l in lines) {
                    await Speaker.say('${l['text']}', lang: Store.i.lang);
                    await Future.delayed(Duration(milliseconds: 600 + '${l['text']}'.length * (Store.i.lang == 'zh' ? 260 : 75)));
                  }
                },
                child: const Text('Nghe cả truyện'),
              ),
            ]),
            Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) TokenLine(Map<String, dynamic>.from(l))])),
            const SizedBox(height: 12),
            for (final q in qs) _QA('${q['q']}', '${q['a']}'),
          ],
        ]),
      ),
    );
  }
}

class _QA extends StatefulWidget {
  final String q, a;
  const _QA(this.q, this.a);
  @override
  State<_QA> createState() => _QAState();
}

class _QAState extends State<_QA> {
  bool _show = false;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(widget.q, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(_show ? widget.a : 'Chạm để xem đáp án'),
        onTap: () => setState(() => _show = !_show),
      );
}

// ---------------------------------------------------------------------------

/// Chụp ảnh chữ Trung/Anh (nhãn, MSDS, báo cáo test, thực đơn…) → AI đọc, dịch, tách từ.
class PhotoTranslateScreen extends StatefulWidget {
  const PhotoTranslateScreen({super.key});
  @override
  State<PhotoTranslateScreen> createState() => _PhotoTranslateScreenState();
}

class _PhotoTranslateScreenState extends State<PhotoTranslateScreen> {
  Map<String, dynamic>? _r;
  bool _loading = false;
  XFile? _img;

  Future<void> _pick(ImageSource src) async {
    final f = await ImagePicker().pickImage(source: src, maxWidth: 1800, imageQuality: 85);
    if (f == null) return;
    setState(() {
      _img = f;
      _loading = true;
      _r = null;
    });
    final s = Store.i;
    final zh = s.lang == 'zh';
    try {
      final b64 = base64Encode(await f.readAsBytes());
      final j = await s.ai.askJsonParts([
        {
          'inlineData': {'mimeType': 'image/jpeg', 'data': b64}
        },
        {
          'text': '''
Ảnh này chụp tài liệu/nhãn/biển/thực đơn ở nhà máy hoặc ngoài đời. Đọc phần chữ ${zh ? 'tiếng Trung' : 'tiếng Anh'} (bỏ qua chữ khác).
JSON: {"kind":"loại tài liệu (vd: nhãn hoá chất, MSDS, báo cáo test, thực đơn…) bằng tiếng Việt","summary":"tóm tắt nội dung chính bằng tiếng Việt, nêu cảnh báo an toàn nếu có",
"lines":[{"text":"dòng chữ gốc","vi":"dịch tiếng Việt",${_tokenSpec(zh)}}]}'''
        },
      ], cache: true);
      _r = Map<String, dynamic>.from(j);
      final md = StringBuffer('### Ảnh dịch: ${_r!['kind']}\n${_r!['summary']}\n');
      for (final l in (_r!['lines'] as List? ?? [])) {
        md.writeln('- ${l['text']} — ${l['vi']}');
      }
      await s.appendNotebook(md.toString());
      await s.markStudied(2);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final lines = (_r?['lines'] as List?) ?? [];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Chụp ảnh dịch', sub: 'Nhãn hoá chất, MSDS, báo cáo test, thực đơn…', showBack: true),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _loading ? null : () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Chụp ảnh'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                onPressed: _loading ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Chọn ảnh'),
              ),
            ),
          ]),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_img != null && _r == null && !_loading) const Padding(padding: EdgeInsets.all(12), child: Text('Không đọc được ảnh, thử chụp rõ hơn.')),
          if (_r != null) ...[
            const SizedBox(height: 16),
            Panel(
              color: const Color(0xFFFFF8EC),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_r!['kind']}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.amber)),
                const SizedBox(height: 4),
                Text('${_r!['summary']}', style: const TextStyle(height: 1.5)),
              ]),
            ),
            const SizedBox(height: 12),
            Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) TokenLine(Map<String, dynamic>.from(l))])),
            const SizedBox(height: 8),
            const Text('Đã lưu bản dịch vào sổ tay .md', style: TextStyle(fontSize: 12, color: C.green)),
          ],
        ]),
      ),
    );
  }
}
