import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';

class LessonScreen extends StatelessWidget {
  final Map<String, dynamic> lesson;
  const LessonScreen({super.key, required this.lesson});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final lang = s.lang;
    final words = (lesson['words'] as List?) ?? [];
    final dialogue = (lesson['dialogue'] as List?) ?? [];
    final speaking = (lesson['speaking'] as List?) ?? [];
    final t = topicById('${lesson['topic']}');
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('${lesson['title']}', sub: t.name, showBack: true),
          const SizedBox(height: 16),
          const Text('Từ mới', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final w in words)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.all(12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${w['term']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      Text('${w['reading']}', style: TextStyle(color: lang == 'zh' ? C.red : C.blue, fontWeight: FontWeight.w600)),
                      Text('${w['vi']} · ${w['other']}', style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 4),
                      Text('${w['ex']}', style: const TextStyle(fontSize: 14)),
                      Text('${w['exVi']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  SpeakButton('${w['term']}。${w['ex']}', lang: lang),
                ]),
              ),
            ),
          const SizedBox(height: 12),
          Row(children: [
            const Expanded(child: Text('Hội thoại', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            TextButton.icon(
              onPressed: () async {
                for (final d in dialogue) {
                  await Speaker.say('${d['text']}', lang: lang);
                  await Future.delayed(Duration(milliseconds: 400 + '${d['text']}'.length * 180));
                }
              },
              icon: const SIcon(Ico.speaker, size: 18, color: C.blue),
              label: const Text('Nghe cả bài'),
            ),
          ]),
          for (final d in dialogue)
            Align(
              alignment: d['who'] == 'B' ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: d['who'] == 'B' ? C.redBg : Colors.white,
                  border: Border.all(color: C.line),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: InkWell(
                  onTap: () => Speaker.say('${d['text']}', lang: lang),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d['who']}: ${d['text']}', style: const TextStyle(fontSize: 16, height: 1.4)),
                    if ('${d['reading'] ?? ''}'.isNotEmpty) Text('${d['reading']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    Text('${d['vi']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              s.speakQueue = speaking
                  .map((e) => {'text': '${e['text']}', 'reading': '${e['reading'] ?? ''}', 'vi': '${e['vi']}', 'topic': t.id})
                  .toList();
              Navigator.pop(context);
              s.go(4);
            },
            child: Text('Luyện nói ${speaking.length} câu'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
            onPressed: () {
              Navigator.pop(context);
              s.go(1);
            },
            child: const Text('Ôn thẻ từ của bài'),
          ),
        ]),
      ),
    );
  }
}
