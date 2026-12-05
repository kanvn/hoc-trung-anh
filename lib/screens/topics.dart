import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';
import 'sentence_bank.dart';

class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key});
  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  String? _loading;

  Future<void> _gen(Topic t) async {
    setState(() => _loading = t.id);
    try {
      final n = await Store.i.generateTopicWords(t);
      if (mounted) toast(context, 'Đã thêm $n từ mới “${t.name}” vào thẻ ôn tập');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _loading = null);
  }

  void _open(Topic t) {
    final s = Store.i;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _tile(t, 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('${t.zh} · ${t.en}', style: const TextStyle(color: C.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 6),
            Text(t.hint, style: const TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: C.ink),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => SentenceBankScreen(topic: t)));
              },
              icon: const Icon(Icons.format_list_numbered, size: 18),
              label: Text('Kho 500 câu giao tiếp (${s.sentencesOf(t.id).length}/$sentenceTarget)'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _gen(t);
              },
              icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
              label: const Text('AI tạo 10 từ mới'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                s.chatTopic = t.id;
                Navigator.of(context).popUntil((r) => r.isFirst);
                s.go(3);
              },
              icon: const SIcon(Ico.chat, size: 18),
              label: const Text('Hội thoại nhập vai chủ đề này'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((r) => r.isFirst);
                s.go(1);
              },
              icon: const SIcon(Ico.cards, size: 18),
              label: const Text('Ôn thẻ từ'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tile(Topic t, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(size * 0.3)),
        alignment: Alignment.center,
        child: SIcon(t.icon, color: t.color, size: size * 0.6),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: SafeArea(child: ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        return ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Chủ đề theo ngữ cảnh', sub: 'Từ vựng ${s.langName} cho công việc', showBack: true),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.15,
            children: [
              for (final t in topics)
                Panel(
                  padding: const EdgeInsets.all(12),
                  onTap: () => _open(t),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      _tile(t, 40),
                      const Spacer(),
                      if (_loading == t.id) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ]),
                    const Spacer(),
                    Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${t.zh} · ${t.en}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    const SizedBox(height: 4),
                    Builder(builder: (_) {
                      final n = s.countTopic(t.id);
                      final l = s.learnedTopic(t.id);
                      return Text('$n từ · ${n == 0 ? 0 : (l * 100 / n).round()}% thuộc · ${s.sentencesOf(t.id).length}/$sentenceTarget câu',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: C.muted));
                    }),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 52)),
            onPressed: () => toast(context, 'Chạm vào 1 chủ đề rồi chọn “AI tạo 10 từ mới”'),
            icon: const SIcon(Ico.spark, size: 18, color: C.red),
            label: const Text('Nhờ AI tạo từ mới theo chủ đề'),
          ),
        ]);
      },
    )));
  }
}
