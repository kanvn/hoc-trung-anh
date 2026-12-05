import 'package:flutter/material.dart';
import '../data.dart';
import '../text_util.dart';
import '../widgets.dart';
import 'reading.dart';

/// Bộ từ HSK 3.0 (cấp 1–6 và 7–9) có sẵn trong app, học được cả khi chưa có API key.
class HskScreen extends StatefulWidget {
  const HskScreen({super.key});
  @override
  State<HskScreen> createState() => _HskScreenState();
}

class _HskScreenState extends State<HskScreen> {
  final s = Store.i;
  final _q = TextEditingController();
  int _level = 1;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    final m = RegExp(r'\d').firstMatch(s.hskLevel);
    if (m != null) _level = int.parse(m.group(0)!).clamp(1, 7);
    s.ensureHsk();
  }

  Future<void> _add() async {
    setState(() => _adding = true);
    try {
      final n = await s.addHskWords(_level);
      if (mounted) {
        toast(context, n == 0 ? 'Đã thêm hết từ ${hskLevelName(_level)}' : 'Đã thêm $n từ ${hskLevelName(_level)} vào thẻ ôn tập${s.apiKey.isEmpty ? ' (nghĩa tiếng Anh — nhập API key để có nghĩa Việt)' : ''}');
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            if (s.hsk.isEmpty) return const Center(child: CircularProgressIndicator());
            final added = {for (final c in s.cards) if (c.lang == 'zh') c.term};
            final all = s.hskOf(_level);
            final q = _q.text.trim().toLowerCase();
            final py = plainPinyin(q);
            final list = q.isEmpty
                ? all
                : s.hsk
                    .where((w) =>
                        w.s.contains(q) || w.t.contains(q) || w.en.toLowerCase().contains(q) || (py.length >= 2 && plainPinyin(w.p).startsWith(py)))
                    .take(200)
                    .toList();
            final have = all.where((w) => added.contains(w.s) || added.contains(w.t)).length;
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(children: [
                  BackHeader('Từ vựng HSK 3.0', sub: '${s.hsk.length} từ có sẵn · không cần mạng', showBack: true),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 40,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (var l = 1; l <= 7; l++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(hskLevelName(l)),
                            selected: _level == l && q.isEmpty,
                            onSelected: (_) => setState(() {
                              _level = l;
                              _q.clear();
                            }),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _q,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Tìm chữ Hán, pinyin hoặc tiếng Anh',
                      suffixIcon: q.isEmpty ? null : IconButton(onPressed: () => setState(_q.clear), icon: const Icon(Icons.close)),
                    ),
                  ),
                  if (q.isEmpty) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: Text('${hskLevelName(_level)}: ${all.length} từ · đã vào thẻ $have',
                            style: const TextStyle(fontSize: 13, color: C.muted)),
                      ),
                      FilledButton.icon(
                        onPressed: _adding || have >= all.length ? null : _add,
                        icon: _adding
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.add, size: 18),
                        label: const Text('Học 20 từ'),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(value: all.isEmpty ? 0 : have / all.length, minHeight: 5, color: C.red, backgroundColor: C.line),
                    ),
                  ],
                ]),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final w = list[i];
                    final term = w.term(s.traditional);
                    final inCards = added.contains(w.s) || added.contains(w.t);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Panel(
                        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                        onTap: () {
                          Speaker.say(term, lang: 'zh');
                          showWordSheet(context, {'w': term, 'p': w.p, 'vi': '', 'en': w.en});
                        },
                        child: Row(children: [
                          SizedBox(
                            width: 96,
                            child: Text(term, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                          ),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              PinyinText(w.p, size: 15, weight: FontWeight.w600),
                              Text(w.en, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)),
                            ]),
                          ),
                          if (q.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Text(hskLevelName(w.level), style: const TextStyle(fontSize: 11, color: C.muted)),
                            ),
                          Icon(inCards ? Icons.check_circle : Icons.circle_outlined, size: 20, color: inCards ? C.green : C.line),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
