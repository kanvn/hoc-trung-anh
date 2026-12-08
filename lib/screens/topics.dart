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
  bool _stop = false;

  /// Tạo từ cho chủ đề: 1 đợt 25 từ, hoặc liên tục tới đủ 500 (bấm lại để dừng).
  Future<void> _gen(Topic t, {bool full = false}) async {
    if (_loading != null) {
      if (full && _loading == t.id) setState(() => _stop = true);
      return;
    }
    setState(() {
      _loading = t.id;
      _stop = false;
    });
    final s = Store.i;
    var total = 0, empty = 0;
    try {
      do {
        final n = await s.generateTopicWords(t);
        total += n;
        empty = n == 0 ? empty + 1 : 0;
        if (mounted) setState(() {});
      } while (full && !_stop && mounted && s.countTopic(t.id) < wordTarget && empty < 2);
      if (mounted) {
        toast(context, 'Đã thêm $total từ “${t.name}” · ${s.countTopic(t.id)}/$wordTarget từ · mỗi ngày mở $newWordsPerDay từ mới');
      }
    } catch (e) {
      if (mounted) toast(context, total > 0 ? 'Đã thêm $total từ, dừng vì: $e' : '$e');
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
            Builder(builder: (_) {
              final n = s.countTopic(t.id);
              final l = s.learnedTopic(t.id);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text('Flashcard: $n/$wordTarget từ · đã học $l', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text('${(n * 100 / wordTarget).round()}%', style: TextStyle(color: t.color, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(children: [
                    LinearProgressIndicator(value: n / wordTarget, minHeight: 8, color: t.color.withValues(alpha: .35), backgroundColor: C.line),
                    LinearProgressIndicator(value: l / wordTarget, minHeight: 8, color: t.color, backgroundColor: Colors.transparent),
                  ]),
                ),
                const SizedBox(height: 10),
                if (s.presetMissing(t.id) > 0) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: C.green, minimumSize: const Size(44, 50)),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final k = await s.loadPresetWords(t);
                      if (mounted) toast(context, 'Đã nạp $k từ soạn sẵn “${t.name}” · mỗi ngày mở $newWordsPerDay từ mới trong Flashcard');
                    },
                    icon: const Icon(Icons.download_done),
                    label: Text('Nạp ${s.presetMissing(t.id)} từ soạn sẵn (không cần AI)'),
                  ),
                  const SizedBox(height: 8),
                ],
                if (n < wordTarget)
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _gen(t);
                        },
                        icon: const SIcon(Ico.spark, size: 16, color: C.red),
                        label: const Text('AI thêm 25'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _gen(t, full: true);
                        },
                        icon: const SIcon(Ico.spark, color: Colors.white, size: 16),
                        label: Text(_loading == t.id ? 'Dừng tạo' : 'AI tạo đủ $wordTarget'),
                      ),
                    ),
                  ])
                else
                  const Text('Đã đủ 500 từ cho chủ đề này.', style: TextStyle(color: C.green, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                const Text('Mỗi đợt 25 từ, độ khó tăng dần. Từ mới mở ra $newWordsPerDay từ / ngày trong Flashcard.',
                    style: TextStyle(fontSize: 11, color: C.muted)),
              ]);
            }),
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
                      if (_loading == t.id)
                        Tooltip(
                          message: 'Đang tạo từ · chạm thẻ rồi bấm lại để dừng',
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, value: s.countTopic(t.id) / wordTarget, color: t.color, backgroundColor: C.line),
                          ),
                        ),
                    ]),
                    const Spacer(),
                    Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${t.zh} · ${t.en}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    const SizedBox(height: 4),
                    Builder(builder: (_) {
                      final n = s.countTopic(t.id);
                      final l = s.learnedTopic(t.id);
                      return Text('$n/$wordTarget từ · học $l · ${s.sentencesOf(t.id).length}/$sentenceTarget câu',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: C.muted));
                    }),
                  ]),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (topics.any((t) => s.presetMissing(t.id) > 0)) ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: C.green, minimumSize: const Size(44, 52)),
              onPressed: () async {
                var k = 0;
                for (final t in topics) {
                  k += await s.loadPresetWords(t);
                }
                if (mounted) toast(context, 'Đã nạp $k từ soạn sẵn cho mọi chủ đề · mỗi chủ đề mở $newWordsPerDay từ mới / ngày');
              },
              icon: const Icon(Icons.download_done),
              label: Text('Nạp từ soạn sẵn cho mọi chủ đề (${topics.fold<int>(0, (a, t) => a + s.presetMissing(t.id))} từ)'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 52)),
            onPressed: () => toast(context, 'Chạm vào 1 chủ đề để nạp từ soạn sẵn hoặc nhờ AI tạo thêm'),
            icon: const SIcon(Ico.spark, size: 18, color: C.red),
            label: const Text('Mỗi chủ đề: $wordTarget từ flashcard + $sentenceTarget câu'),
          ),
        ]);
      },
    )));
  }
}
