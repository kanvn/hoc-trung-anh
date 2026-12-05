import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';

/// Kho 500 câu giao tiếp cho 1 chủ đề: AI soạn dần từng đợt, đánh dấu đã thuộc, nghe liên tục, thêm vào thẻ.
class SentenceBankScreen extends StatefulWidget {
  final Topic topic;
  const SentenceBankScreen({super.key, required this.topic});
  @override
  State<SentenceBankScreen> createState() => _SentenceBankScreenState();
}

class _SentenceBankScreenState extends State<SentenceBankScreen> {
  final s = Store.i;
  bool _busy = false, _auto = false, _playing = false;
  int _filter = 0; // 0 tất cả, 1 chưa thuộc, 2 đã thuộc
  String? _err;

  Topic get t => widget.topic;

  Future<void> _gen({bool untilFull = false}) async {
    setState(() {
      _busy = true;
      _auto = untilFull;
      _err = null;
    });
    var fails = 0;
    try {
      do {
        try {
          final n = await s.generateSentences(t);
          if (n == 0) fails++;
        } catch (e) {
          fails++;
          _err = '$e';
          if (!untilFull || fails >= 3) break;
        }
        if (!mounted) return;
        setState(() {});
      } while (_auto && mounted && s.sentencesOf(t.id).length < sentenceTarget && fails < 3);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _auto = false;
        });
        if (_err != null) toast(context, _err!);
      }
    }
  }

  List<Sentence> get _list {
    final all = s.sentencesOf(t.id);
    if (_filter == 1) return all.where((e) => !e.known).toList();
    if (_filter == 2) return all.where((e) => e.known).toList();
    return all;
  }

  Future<void> _playAll() async {
    if (_playing) {
      setState(() => _playing = false);
      await Speaker.stop();
      return;
    }
    setState(() => _playing = true);
    for (final x in _list.where((e) => !e.known).toList()) {
      if (!_playing || !mounted) break;
      await Speaker.say(x.text, lang: x.lang, wait: true);
      await s.markSentence(x, played: true);
      await Future.delayed(const Duration(milliseconds: 900));
    }
    if (mounted) setState(() => _playing = false);
  }

  @override
  void dispose() {
    _playing = false;
    _auto = false;
    Speaker.stop();
    super.dispose();
  }

  void _menu(Sentence x) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(x.text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            if (x.reading.isNotEmpty) Text(x.reading, style: const TextStyle(color: C.red)),
            const SizedBox(height: 4),
            Text(x.vi),
            if (x.other.isNotEmpty) Text(x.other, style: const TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Speaker.say(x.text, lang: x.lang),
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Nghe'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Speaker.say(x.text, lang: x.lang, rate: 0.28),
                  icon: const Icon(Icons.slow_motion_video),
                  label: const Text('Nghe chậm'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                final ok = await s.sentenceToCard(x);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) toast(context, ok ? 'Đã thêm vào thẻ ôn tập' : 'Câu này đã có trong thẻ');
              },
              icon: const SIcon(Ico.cards, color: Colors.white, size: 18),
              label: const Text('Thêm vào thẻ nhớ'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: () {
                s.speakQueue = [
                  {'text': x.text, 'reading': x.reading, 'vi': x.vi, 'topic': x.topic}
                ];
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((r) => r.isFirst);
                s.go(4);
              },
              icon: const SIcon(Ico.mic, size: 18),
              label: const Text('Luyện nói câu này'),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final all = s.sentencesOf(t.id);
            final known = all.where((e) => e.known).length;
            final list = _list;
            final full = all.length >= sentenceTarget;
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(children: [
                  BackHeader('500 câu · ${t.name}',
                      sub: '${all.length}/$sentenceTarget câu · đã thuộc $known', showBack: true,
                      trailing: IconButton.filled(
                        tooltip: _playing ? 'Dừng' : 'Nghe liên tục câu chưa thuộc',
                        style: IconButton.styleFrom(backgroundColor: _playing ? C.red : C.redBg),
                        onPressed: all.isEmpty ? null : _playAll,
                        icon: Icon(_playing ? Icons.stop : Icons.playlist_play, color: _playing ? Colors.white : C.red),
                      )),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: all.length / sentenceTarget,
                      minHeight: 6,
                      color: t.color,
                      backgroundColor: C.line,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!full)
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _gen(),
                          icon: _busy && !_auto
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const SIcon(Ico.spark, color: Colors.white, size: 18),
                          label: const Text('AI soạn 25 câu'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                          onPressed: _busy && !_auto ? null : () => _auto ? setState(() => _auto = false) : _gen(untilFull: true),
                          icon: _auto
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.all_inclusive, size: 18),
                          label: Text(_auto ? 'Dừng' : 'Soạn đủ 500'),
                        ),
                      ),
                    ]),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text('Tất cả ${all.length}')),
                      ButtonSegment(value: 1, label: Text('Chưa thuộc ${all.length - known}')),
                      ButtonSegment(value: 2, label: Text('Đã thuộc $known')),
                    ],
                    selected: {_filter},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _filter = v.first),
                  ),
                ]),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            all.isEmpty
                                ? 'Chưa có câu nào. Bấm “AI soạn 25 câu” — mỗi lần AI soạn thêm 25 câu theo một tình huống khác nhau cho tới đủ 500 câu.'
                                : 'Không có câu trong mục này.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: C.muted),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _row(list[i], all.indexOf(list[i]) + 1),
                      ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _row(Sentence x, int no) => Panel(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        onTap: () {
          Speaker.say(x.text, lang: x.lang);
          s.markSentence(x, played: true);
        },
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 30, child: Text('$no', style: const TextStyle(fontSize: 12, color: C.muted))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.text, style: TextStyle(fontSize: 17, height: 1.35, color: x.known ? C.muted : C.ink)),
              if (s.showPinyin && x.reading.isNotEmpty) Text(x.reading, style: const TextStyle(fontSize: 12, color: C.red)),
              Text(x.vi, style: const TextStyle(fontSize: 13, color: C.muted)),
            ]),
          ),
          Column(children: [
            IconButton(
              tooltip: x.known ? 'Bỏ đánh dấu thuộc' : 'Đánh dấu đã thuộc',
              onPressed: () => s.markSentence(x, known: !x.known),
              icon: Icon(x.known ? Icons.check_circle : Icons.radio_button_unchecked, color: x.known ? C.green : C.muted),
            ),
            IconButton(tooltip: 'Thêm', onPressed: () => _menu(x), icon: const Icon(Icons.more_horiz, color: C.muted)),
          ]),
        ]),
      );
}
