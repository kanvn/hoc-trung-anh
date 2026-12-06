import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../data.dart';
import '../widgets.dart';

/// Tra & phân tích chữ Hán: bộ thủ, thành phần, mẹo nhớ, từ liên quan
/// + xem thứ tự nét và tự viết (Hanzi Writer, MIT).
class HanziScreen extends StatefulWidget {
  final String initial;
  const HanziScreen({super.key, this.initial = ''});
  @override
  State<HanziScreen> createState() => _HanziScreenState();
}

class _HanziScreenState extends State<HanziScreen> {
  late final _q = TextEditingController(text: widget.initial);
  Map<String, dynamic>? _r;
  bool _loading = false;
  WebViewController? _web;
  String _chars = '';

  @override
  void initState() {
    super.initState();
    if (widget.initial.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
  }

  String _html(String chars) => '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<script src="https://cdn.jsdelivr.net/npm/hanzi-writer@3.5.0/dist/hanzi-writer.min.js"></script>
<style>body{margin:0;display:flex;flex-wrap:wrap;gap:8px;justify-content:center;background:#fff;font-family:sans-serif}
.c{border:1px solid #E6E3DA;border-radius:12px;background:
linear-gradient(#eee,#eee) center/1px 100% no-repeat,linear-gradient(#eee,#eee) center/100% 1px no-repeat}</style></head>
<body><div id="w"></div>
<script>
var chars=${jsonEncode(chars.split(''))};var ws=[];
chars.forEach(function(ch,i){var d=document.createElement('div');d.className='c';d.id='c'+i;document.body.appendChild(d);
ws.push(HanziWriter.create('c'+i,ch,{width:140,height:140,padding:8,strokeColor:'#1B1B1F',radicalColor:'#C8372D',
showOutline:true,strokeAnimationSpeed:1,delayBetweenStrokes:250,highlightColor:'#2457C5',drawingWidth:22}));});
function animate(){var i=0;function n(){if(i>=ws.length)return;ws[i].animateCharacter({onComplete:function(){i++;setTimeout(n,300)}})}n();}
function quiz(){ws.forEach(function(w){w.hideCharacter();w.quiz({showHintAfterMisses:2})});}
function show(){ws.forEach(function(w){w.cancelQuiz();w.showCharacter()});}
setTimeout(animate,600);
</script></body></html>''';

  Future<void> _lookup() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    final hanzi = q.replaceAll(RegExp(r'[^㐀-鿿]'), '');
    setState(() {
      _loading = true;
      _chars = hanzi.length > 4 ? hanzi.substring(0, 4) : hanzi;
      if (_chars.isNotEmpty) {
        _web = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(Colors.white)
          ..loadHtmlString(_html(_chars));
      }
    });
    try {
      final j = await Store.i.ai.askJson('''
Phân tích chữ/từ tiếng Trung "$q" cho người Việt học (trình độ ${Store.i.hskLevel}).
JSON: {"word":"","pinyin":"","hanViet":"âm Hán Việt","vi":"nghĩa","en":"","hsk":"cấp HSK nếu có",
"chars":[{"c":"chữ","pinyin":"","hanViet":"","meaning":"","radical":"bộ thủ + tên bộ","strokes":số nét,"components":[{"part":"","meaning":""}],"mnemonic":"mẹo nhớ ngắn bằng tiếng Việt"}],
"words":[{"w":"từ ghép thường gặp","p":"","vi":""}] (5 từ, ưu tiên từ dùng trong nhà máy/văn phòng),
"example":{"text":"","pinyin":"","vi":""}}''', temperature: 0.3, cache: true);
      _r = Map<String, dynamic>.from(j);
      await Store.i.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Chữ Hán', sub: 'Bộ thủ · thành phần · thứ tự nét · tự viết', showBack: true),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _q,
                style: const TextStyle(fontSize: 20),
                decoration: const InputDecoration(hintText: 'Nhập chữ / từ, vd: 鞋, 溶剂'),
                onSubmitted: (_) => _lookup(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _loading ? null : _lookup, child: const Text('Tra')),
          ]),
          if (_web != null) ...[
            const SizedBox(height: 16),
            Panel(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                SizedBox(height: _chars.length > 2 ? 310 : 160, child: WebViewWidget(controller: _web!)),
                Wrap(spacing: 8, children: [
                  TextButton.icon(onPressed: () => _web!.runJavaScript('show();animate()'), icon: const Icon(Icons.play_arrow), label: const Text('Xem nét')),
                  TextButton.icon(onPressed: () => _web!.runJavaScript('quiz()'), icon: const Icon(Icons.draw_outlined), label: const Text('Tự viết')),
                  TextButton.icon(onPressed: () => _web!.runJavaScript('show()'), icon: const Icon(Icons.visibility_outlined), label: const Text('Hiện chữ')),
                ]),
              ]),
            ),
          ],
          if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          if (r != null) ...[
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['word']}  ${r['pinyin']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  Text('Hán Việt: ${r['hanViet']} · ${r['hsk'] ?? ''}', style: const TextStyle(color: C.muted)),
                  Text('${r['vi']} · ${r['en']}', style: const TextStyle(fontSize: 15)),
                ]),
              ),
              SpeakButton('${r['word']}', lang: 'zh', size: 44),
            ]),
            const SizedBox(height: 12),
            for (final c in (r['chars'] as List? ?? []))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${c['c']}  ${c['pinyin']} · ${c['hanViet']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text('${c['meaning']}'),
                    const SizedBox(height: 6),
                    Text('Bộ: ${c['radical']} · ${c['strokes']} nét', style: const TextStyle(color: C.red, fontWeight: FontWeight.w600)),
                    for (final p in (c['components'] as List? ?? [])) Text('• ${p['part']}: ${p['meaning']}', style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(10)),
                      child: Text('Mẹo nhớ: ${c['mnemonic']}', style: const TextStyle(fontSize: 13, height: 1.4)),
                    ),
                  ]),
                ),
              ),
            const Text('Từ ghép thường gặp', style: TextStyle(fontWeight: FontWeight.w700)),
            for (final w in (r['words'] as List? ?? []))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${w['w']}  ${w['p']}'),
                subtitle: Text('${w['vi']}'),
                trailing: IconButton(
                  tooltip: 'Thêm vào thẻ ôn',
                  icon: const Icon(Icons.bookmark_add_outlined),
                  onPressed: () async {
                    final n = await Store.i.addCards([
                      VCard.fromAi({'term': w['w'], 'reading': w['p'], 'vi': w['vi']}, 'zh', 'office')
                    ]);
                    if (context.mounted) toast(context, n > 0 ? 'Đã thêm ${w['w']}' : '${w['w']} đã có');
                  },
                ),
              ),
            if (r['example'] is Map) ...[
              const SizedBox(height: 8),
              Text('${r['example']['text']}', style: const TextStyle(fontSize: 17)),
              Text('${r['example']['pinyin']}', style: const TextStyle(fontSize: 12, color: C.muted)),
              Text('${r['example']['vi']}', style: const TextStyle(fontSize: 13)),
            ],
          ],
        ]),
      ),
    );
  }
}
