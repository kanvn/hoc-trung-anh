import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';
import 'hanzi.dart';

/// Từ điển: tra bằng tiếng Việt / Trung / Anh / pinyin (AI) + sổ từ của tài khoản.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});
  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _q = TextEditingController();
  final _filter = TextEditingController();
  List<Map<String, dynamic>> _entries = [];
  bool _loading = false;
  String? _topic; // lọc sổ từ
  String _sort = 'new'; // new | due | az

  Store get s => Store.i;
  bool get zh => s.lang == 'zh';

  List<VCard> _local(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return [];
    final py = plainPinyin(t);
    return s.cards
        .where((c) =>
            c.lang == s.lang &&
            (c.term.toLowerCase().contains(t) ||
                c.vi.toLowerCase().contains(t) ||
                c.other.toLowerCase().contains(t) ||
                (py.length >= 2 && plainPinyin(c.reading).contains(py))))
        .take(8)
        .toList();
  }

  Future<void> _lookup() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() => _loading = true);
    try {
      final j = await s.ai.askJson('''
Tra từ điển cho người Việt học ${zh ? 'tiếng Trung (chữ ${s.zhScript})' : 'tiếng Anh'} (trình độ ${s.level}). Từ cần tra (có thể là tiếng Việt, ${zh ? 'chữ Hán, pinyin' : 'tiếng Anh'} hoặc tiếng Anh): "$q".
Nếu là tiếng Việt thì đưa các từ ${zh ? 'tiếng Trung' : 'tiếng Anh'} tương ứng (tối đa 4 từ, từ thông dụng nhất trước).
JSON: {"entries":[{"term":"${zh ? 'chữ Hán' : 'từ tiếng Anh'}","reading":"${zh ? 'pinyin có dấu' : 'IPA'}",${zh ? '"hanViet":"âm Hán Việt",' : ''}"pos":"loại từ","vi":"nghĩa tiếng Việt (nhiều nghĩa thì cách bằng ;)","other":"${zh ? 'nghĩa tiếng Anh' : 'nghĩa tiếng Trung'}","level":"${zh ? 'HSK mấy (nếu có)' : 'CEFR'}","note":"cách dùng / phân biệt với từ gần nghĩa, ngắn gọn",
"examples":[{"text":"câu ví dụ (ưu tiên ngữ cảnh nhà máy, văn phòng)","reading":"${zh ? 'pinyin' : ''}","vi":"dịch"}] (2 câu),"related":["từ liên quan"] (tối đa 4)}]}''', temperature: 0.3);
      final list = (j is Map ? j['entries'] : j) as List? ?? [];
      _entries = [for (final e in list) Map<String, dynamic>.from(e as Map)];
      await s.markStudied();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add(Map<String, dynamic> e) async {
    final topic = await _pickTopic();
    if (topic == null) return;
    final ex = ((e['examples'] as List?) ?? []).cast<dynamic>();
    final n = await s.addCards([
      VCard.fromAi({
        'term': e['term'],
        'reading': e['reading'],
        'vi': e['vi'],
        'other': e['other'],
        'ex': ex.isEmpty ? '' : ex.first['text'],
        'exVi': ex.isEmpty ? '' : ex.first['vi'],
      }, s.lang, topic)
    ]);
    if (mounted) toast(context, n > 0 ? 'Đã thêm “${e['term']}” vào flashcard' : '“${e['term']}” đã có trong flashcard');
    await s.appendNotebook('- 📖 Tra từ: **${e['term']}** ${e['reading']} — ${e['vi']}');
  }

  Future<String?> _pickTopic() => showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Thêm vào bộ thẻ chủ đề:', style: TextStyle(fontWeight: FontWeight.w700))),
            for (final t in topics)
              ListTile(leading: SIcon(t.icon, color: t.color), title: Text(t.name), onTap: () => Navigator.pop(ctx, t.id)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: BackHeader('Từ điển ${zh ? 'Trung – Việt' : 'Anh – Việt'}', sub: 'Tra bằng tiếng Việt, ${zh ? 'chữ Hán, pinyin' : 'tiếng Anh'}', showBack: true),
            ),
            const TabBar(tabs: [Tab(text: 'Tra từ'), Tab(text: 'Sổ từ của tôi')]),
            Expanded(child: TabBarView(children: [_lookupTab(), _myWords()])),
          ]),
        ),
      ),
    );
  }

  Widget _lookupTab() {
    final local = _local(_q.text);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(hintText: zh ? 'vd: dung môi, 鞋底, xiedi…' : 'vd: báo giá, lead time…', prefixIcon: const Icon(Icons.search)),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _lookup(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(onPressed: _loading ? null : _lookup, child: Text(_loading ? '…' : 'Tra AI')),
      ]),
      if (local.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Có trong flashcard của anh', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
        for (final c in local) _cardTile(c),
      ],
      if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      for (final e in _entries) _entry(e),
    ]);
  }

  Widget _entry(Map<String, dynamic> e) {
    final ex = (e['examples'] as List?) ?? [];
    final rel = (e['related'] as List?) ?? [];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['term']}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                Text([e['reading'], if ('${e['hanViet'] ?? ''}'.isNotEmpty) 'Hán Việt: ${e['hanViet']}', e['pos'], e['level']].where((x) => '${x ?? ''}'.isNotEmpty).join(' · '),
                    style: TextStyle(color: zh ? C.red : C.blue, fontWeight: FontWeight.w600)),
              ]),
            ),
            SpeakButton('${e['term']}', lang: s.lang, size: 44),
          ]),
          const SizedBox(height: 6),
          Text('${e['vi']}', style: const TextStyle(fontSize: 16)),
          if ('${e['other'] ?? ''}'.isNotEmpty) Text('${e['other']}', style: const TextStyle(fontSize: 13, color: C.muted)),
          if ('${e['note'] ?? ''}'.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              width: double.infinity,
              decoration: BoxDecoration(color: const Color(0xFFFFF8EC), borderRadius: BorderRadius.circular(10)),
              child: Text('${e['note']}', style: const TextStyle(fontSize: 13, height: 1.4)),
            ),
          for (final x in ex)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InkWell(
                onTap: () => Speaker.say('${x['text']}', lang: s.lang),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x['text']}', style: const TextStyle(fontSize: 15)),
                  if (s.showPinyin && '${x['reading'] ?? ''}'.isNotEmpty) Text('${x['reading']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                  Text('${x['vi']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
            ),
          if (rel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final r in rel)
                ActionChip(
                  label: Text('$r'),
                  onPressed: () {
                    _q.text = '$r';
                    _lookup();
                  },
                ),
            ]),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            FilledButton.icon(onPressed: () => _add(e), icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Thêm vào flashcard')),
            if (zh)
              OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HanziScreen(initial: '${e['term']}'))),
                icon: const Icon(Icons.draw_outlined),
                label: const Text('Nét chữ'),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _cardTile(VCard c) {
    final learned = c.reps > 0;
    final due = DateTime.fromMillisecondsSinceEpoch(c.due);
    final days = due.difference(DateTime.now()).inDays;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SIcon(topicById(c.topic).icon, color: topicById(c.topic).color),
      title: Text('${c.term}  ${s.showPinyin ? c.reading : ''}'),
      subtitle: Text('${c.vi}\n${learned ? 'Đã học · ôn lại ${days <= 0 ? 'hôm nay' : 'sau $days ngày'}' : 'Chưa học'}', style: const TextStyle(fontSize: 12)),
      isThreeLine: true,
      trailing: SpeakButton(c.term, lang: c.lang, size: 36),
      onTap: () => _cardSheet(c),
    );
  }

  void _cardSheet(VCard c) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(c.term, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
            Text(c.reading, style: TextStyle(color: zh ? C.red : C.blue, fontWeight: FontWeight.w600)),
            Text('${c.vi} · ${c.other}'),
            if (c.ex.isNotEmpty) ...[const SizedBox(height: 8), Text(c.ex), Text(c.exVi, style: const TextStyle(color: C.muted, fontSize: 12))],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final t = await _pickTopic();
                if (t != null) await s.moveCard(c, t);
              },
              icon: const Icon(Icons.drive_file_move_outline),
              label: Text('Chuyển bộ thẻ (đang: ${topicById(c.topic).name})'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                await s.deleteCard(c);
                if (mounted) toast(context, 'Đã xoá “${c.term}” khỏi flashcard');
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Xoá khỏi flashcard'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _myWords() {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final q = _filter.text.trim().toLowerCase();
        var list = s.cards.where((c) => c.lang == s.lang && (_topic == null || c.topic == _topic)).toList();
        if (q.isNotEmpty) {
          list = list.where((c) => c.term.toLowerCase().contains(q) || c.vi.toLowerCase().contains(q) || plainPinyin(c.reading).contains(plainPinyin(q))).toList();
        }
        switch (_sort) {
          case 'due':
            list.sort((a, b) => a.due.compareTo(b.due));
            break;
          case 'az':
            list.sort((a, b) => a.reading.toLowerCase().compareTo(b.reading.toLowerCase()));
            break;
          default:
            list = list.reversed.toList();
        }
        final learned = list.where((c) => c.reps > 0).length;
        return ListView(padding: const EdgeInsets.all(20), children: [
          TextField(
            controller: _filter,
            decoration: const InputDecoration(hintText: 'Lọc trong sổ từ…', prefixIcon: Icon(Icons.filter_list), isDense: true),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              ChoiceChip(label: const Text('Tất cả'), selected: _topic == null, onSelected: (_) => setState(() => _topic = null)),
              for (final t in topics)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    avatar: SIcon(t.icon, color: t.color, size: 16),
                    label: Text(t.name.split(' · ').first),
                    selected: _topic == t.id,
                    onSelected: (_) => setState(() => _topic = t.id),
                  ),
                ),
            ]),
          ),
          Row(children: [
            Expanded(child: Text('${list.length} từ · đã học $learned', style: const TextStyle(fontSize: 12, color: C.muted))),
            DropdownButton<String>(
              value: _sort,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 'new', child: Text('Mới thêm')),
                DropdownMenuItem(value: 'due', child: Text('Sắp đến hạn')),
                DropdownMenuItem(value: 'az', child: Text('A → Z (pinyin)')),
              ],
              onChanged: (v) => setState(() => _sort = v!),
            ),
          ]),
          for (final c in list) _cardTile(c),
        ]);
      },
    );
  }
}
