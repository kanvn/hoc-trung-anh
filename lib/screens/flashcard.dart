import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';
import 'topics.dart';
import 'flash_history.dart';
import 'dictionary.dart';

class FlashcardScreen extends StatefulWidget {
  const FlashcardScreen({super.key});
  @override
  State<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends State<FlashcardScreen> {
  bool _show = false;
  int _done = 0;
  String? _deck; // null = mọi chủ đề
  bool _ahead = false; // học trước khi đến hạn

  List<VCard> _queue(Store s) {
    var l = _ahead ? (s.cards.where((c) => c.lang == s.lang).toList()..sort((a, b) => a.due.compareTo(b.due))) : s.dueCards();
    if (_deck != null) l = l.where((c) => c.topic == _deck).toList();
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final due = _queue(s);
        final total = due.length + _done;
        final card = due.isEmpty ? null : due.first;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            BackHeader('Flashcard · ${s.lang == 'zh' ? s.hskLevel : 'English'}',
                sub: card == null ? 'Không còn thẻ đến hạn' : '${topicById(card.topic).name} · ${_ahead ? 'học trước' : '${_done + 1} / $total'}',
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton.outlined(
                    tooltip: 'Từ điển & sổ từ',
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DictionaryScreen())),
                    icon: const Icon(Icons.menu_book_outlined),
                  ),
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    tooltip: 'Lịch sử học thẻ',
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FlashHistoryScreen())),
                    icon: const Icon(Icons.history),
                  ),
                ])),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                ChoiceChip(
                  label: Text('Tất cả (${s.cards.where((c) => c.lang == s.lang).length})', style: const TextStyle(fontSize: 12)),
                  selected: _deck == null,
                  onSelected: (_) => setState(() {
                    _deck = null;
                    _show = false;
                  }),
                ),
                for (final t in topics)
                  if (s.countTopic(t.id) > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        avatar: SIcon(t.icon, color: t.color, size: 16),
                        label: Text('${t.name.split(' · ').first} (${s.countTopic(t.id)})', style: const TextStyle(fontSize: 12)),
                        selected: _deck == t.id,
                        onSelected: (_) => setState(() {
                          _deck = t.id;
                          _show = false;
                        }),
                      ),
                    ),
              ]),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: total == 0 ? 1 : _done / total,
                minHeight: 6,
                color: s.lang == 'zh' ? C.red : C.blue,
                backgroundColor: C.line,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(child: card == null ? _empty() : _card(card)),
            if (card != null) ...[
              const SizedBox(height: 12),
              if (!_show)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => setState(() => _show = true), child: const Text('Hiện nghĩa')),
                )
              else
                Row(children: [
                  _grade(card, 0, 'Quên', C.redBg, const Color(0xFFA12A21)),
                  const SizedBox(width: 8),
                  _grade(card, 1, 'Khó', C.amberBg, C.amber),
                  const SizedBox(width: 8),
                  _grade(card, 2, 'Nhớ', C.greenBg, C.green),
                  const SizedBox(width: 8),
                  _grade(card, 3, 'Dễ', C.blueBg, const Color(0xFF1D4AA8)),
                ]),
              const SizedBox(height: 8),
              const Text('Lặp lại ngắt quãng (SM-2) · từ quên tự ghi vào sổ tay .md',
                  style: TextStyle(fontSize: 12, color: C.muted)),
            ],
          ]),
        );
      },
    );
  }

  Widget _empty() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SIcon(Ico.cards, color: C.green, size: 48),
          const SizedBox(height: 12),
          const Text('Hết thẻ cần ôn hôm nay!', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Vào Chủ đề để AI tạo thêm từ mới.', style: TextStyle(color: C.muted)),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: () => setState(() => _ahead = true), child: const Text('Học trước thẻ sắp đến hạn')),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopicsScreen())), child: const Text('Mở Chủ đề')),
        ]),
      );

  Widget _card(VCard c) {
    final t = topicById(c.topic);
    final zh = c.lang == 'zh';
    return Panel(
      padding: const EdgeInsets.all(24),
      onTap: () => setState(() => _show = true),
      child: SingleChildScrollView(
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              SIcon(t.icon, color: t.color, size: 16),
              const SizedBox(width: 6),
              Text(t.name, style: TextStyle(fontSize: 12, color: t.color, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 20),
          if (c.term.length > (zh ? 6 : 24))
            Text(c.term, textAlign: TextAlign.center, style: TextStyle(fontSize: zh ? 30 : 24, fontWeight: FontWeight.w700, height: 1.35))
          else
            FittedBox(
              child: Text(c.term, style: TextStyle(fontSize: zh ? 72 : 44, fontWeight: FontWeight.w700, height: 1.1)),
            ),
          const SizedBox(height: 8),
          if (_show || !zh)
            zh ? PinyinText(c.reading, size: 20, weight: FontWeight.w600, color: C.red) : Text(c.reading, style: const TextStyle(fontSize: 20, color: C.blue, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          SpeakButton(c.term, lang: c.lang, size: 52),
          if (_show) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text(c.vi, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Builder(builder: (_) {
              final h = Store.i.historyOf(c.id);
              if (h.isEmpty) return const Text('Thẻ mới — chưa ôn lần nào', style: TextStyle(fontSize: 12, color: C.muted));
              final lapses = h.where((e) => e[1] == 0).length;
              return Text('Đã ôn ${h.length} lần · quên $lapses lần · lần cuối ${fmtAgo(h.first[2] as int)}',
                  style: const TextStyle(fontSize: 12, color: C.muted));
            }),
            const SizedBox(height: 4),
            Text('${zh ? 'EN' : '中文'}: ${c.other}',
                style: TextStyle(fontSize: 15, color: zh ? C.blue : C.red, fontWeight: FontWeight.w600)),
            if (c.ex.isNotEmpty) ...[
              const SizedBox(height: 14),
              InkWell(
                onTap: () => Speaker.say(c.ex, lang: c.lang),
                child: Text(c.ex, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4)),
              ),
              const SizedBox(height: 4),
              Text(c.exVi, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: C.muted)),
            ],
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: Text('Nhớ nghĩa trong đầu rồi chạm để lật thẻ', style: TextStyle(color: C.muted, fontSize: 13)),
            ),
        ]),
      ),
    );
  }

  Widget _grade(VCard c, int g, String label, Color bg, Color fg) => Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: bg, foregroundColor: fg, minimumSize: const Size(44, 58), padding: EdgeInsets.zero),
          onPressed: () async {
            await Store.i.review(c, g);
            if (!mounted) return;
            setState(() {
              _show = false;
              _done++;
            });
            if (g == 0 && mounted) toast(context, 'Đã ghi “${c.term}” vào sổ tay lỗi sai');          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(Store.i.nextLabel(c, g), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
          ]),
        ),
      );
}
