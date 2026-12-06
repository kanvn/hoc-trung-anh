import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';
import 'lesson.dart';
import 'notebook.dart';
import 'settings.dart';
import 'topics.dart';
import 'group_chat.dart';
import 'reading.dart';
import 'hanzi.dart';
import 'pinyin.dart';
import 'hsk.dart';
import 'reader.dart';
import 'karaoke.dart';
import 'team_chat.dart';
import 'youtube.dart';
import 'dictionary.dart';
import 'progress.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoLesson());
  }

  Future<void> _autoLesson() async {
    final s = Store.i;
    if (s.dailyLesson && (s.apiKey.isNotEmpty || s.lang == 'zh') && s.todayLesson() == null) await _make();
  }

  Future<void> _make() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Store.i.generateLesson();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  String _greet() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Chào buổi sáng,';
    if (h < 14) return 'Chào buổi trưa,';
    if (h < 18) return 'Chào buổi chiều,';
    return 'Chào buổi tối,';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        final lesson = s.todayLesson();
        final isZh = s.lang == 'zh';
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_greet(), style: const TextStyle(fontSize: 13, color: C.muted)),
                  Text(s.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.line)),
                child: Row(children: [
                  const SIcon(Ico.flame, color: C.red, size: 18),
                  const SizedBox(width: 6),
                  Text('${s.shownStreak} ngày', style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Cài đặt',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                icon: const SIcon(Ico.gear, size: 20),
              ),
            ]),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'zh', label: Text('中文  Tiếng Trung')),
                ButtonSegment(value: 'en', label: Text('EN  Tiếng Anh')),
              ],
              selected: {s.lang},
              showSelectedIcon: false,
              onSelectionChanged: (v) => s.setLang(v.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: isZh ? C.red : C.blue,
                selectedForegroundColor: Colors.white,
                minimumSize: const Size(44, 48),
              ),
            ),
            const SizedBox(height: 16),
            _lessonCard(lesson),
            const SizedBox(height: 16),
            Row(children: [
              _stat(Ico.cards, C.red, '${s.dueCards().length}', 'thẻ cần ôn', () => s.go(1)),
              const SizedBox(width: 10),
              _stat(Ico.headphones, C.blue, 'Nghe', 'luyện nghe', () => s.go(2)),
              const SizedBox(width: 10),
              _stat(Ico.mic, C.green, s.avgSpeak == 0 ? '–' : '${s.avgSpeak}', 'điểm phát âm', () => s.go(4)),
            ]),
            const SizedBox(height: 16),
            const ProgressCard(),
            const SizedBox(height: 16),
            const Text('CÔNG CỤ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: .6)),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
              children: [
                _tool(Icons.menu_book_outlined, const Color(0xFF1C6E75), 'Từ điển', 'tra & sổ từ', const DictionaryScreen()),
                _tool(Icons.forum_outlined, const Color(0xFF2B5C8A), 'Chat mọi người', 'pinyin, gọi video', const TeamChatScreen()),
                _tool(Icons.groups_outlined, const Color(0xFF7A2E8E), 'Nhóm chat', 'AI + 2 bạn', const GroupChatScreen()),
                _tool(Icons.grid_view_rounded, const Color(0xFF1D4AA8), 'Chủ đề', 'theo công việc', const TopicsScreen()),
                _tool(Icons.auto_stories_outlined, C.green, 'Truyện AI', 'đọc dễ hiểu', const StoryScreen()),
                _tool(Icons.document_scanner_outlined, C.amber, 'Chụp dịch', 'nhãn, MSDS…', const PhotoTranslateScreen()),
                _tool(Icons.draw_outlined, C.red, 'Chữ Hán', 'nét & bộ thủ', const HanziScreen()),
                _tool(Icons.spellcheck, const Color(0xFF5B4A9E), 'Pinyin', 'đọc, nghe, gõ', const PinyinScreen()),
                _tool(Icons.school_outlined, C.red, 'HSK 1–9', 'từ có sẵn', const HskScreen()),
                _tool(Icons.chrome_reader_mode_outlined, const Color(0xFF1C6E75), 'Đọc văn bản', 'pinyin trên chữ', const ReaderScreen()),
                _tool(Icons.mic_external_on, const Color(0xFFA12A21), 'Karaoke', 'hát & chấm điểm', const KaraokeListScreen()),
                _tool(Icons.smart_display_outlined, const Color(0xFFA12A21), 'YouTube', 'nghe video', const YoutubeScreen()),
              ],
            ),
            const SizedBox(height: 16),
            Panel(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotebookScreen())),
              child: const Row(children: [
                SIcon(Ico.note, color: Color(0xFF7A4E12), size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Sổ tay hằng ngày (.md)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    Text('AI tự bồi thêm từ mới, lỗi sai và câu mẫu mỗi ngày', style: TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
                Icon(Icons.chevron_right, color: C.muted),
              ]),
            ),
          ],
        );
      },
    );
  }

  Widget _tool(IconData icon, Color c, String title, String sub, Widget page) => Panel(
        padding: const EdgeInsets.all(10),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: c),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(sub, style: const TextStyle(fontSize: 11, color: C.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );

  Widget _stat(String ico, Color c, String big, String small, VoidCallback onTap) => Expanded(
        child: Panel(
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SIcon(ico, color: c, size: 24),
            const SizedBox(height: 6),
            Text(big, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text(small, style: const TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ),
      );

  Widget _lessonCard(Map<String, dynamic>? lesson) {
    final s = Store.i;
    final d = DateTime.now();
    final words = (lesson?['words'] as List?) ?? [];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const SIcon(Ico.spark, color: Color(0xFFF2C9C5), size: 16),
          const SizedBox(width: 8),
          Text('${lesson?['offline'] == true || !s.aiOn ? 'BÀI HÔM NAY (OFFLINE)' : 'BÀI AI SOẠN HÔM NAY'} · ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFF2C9C5), letterSpacing: .6)),
        ]),
        const SizedBox(height: 10),
        if (_loading) ...[
          Text(s.aiOn ? 'AI đang soạn bài cho anh…' : 'Đang chuẩn bị bài offline…', style: const TextStyle(color: Colors.white, fontSize: 16)),
          const SizedBox(height: 12),
          const LinearProgressIndicator(color: C.red, backgroundColor: Color(0xFF2C2C33)),
        ] else if (lesson == null) ...[
          Text(
            s.apiKey.isEmpty && s.lang == 'zh'
                ? 'Chưa có bài hôm nay. Bấm để tạo bài offline từ bộ từ HSK (không cần AI).'
                : s.apiKey.isEmpty
                ? 'Nhập API key (Gemini, ChatGPT, DeepSeek hoặc Qwen) trong Cài đặt để AI soạn bài mới mỗi ngày theo công việc của anh.'
                : 'Chưa có bài hôm nay cho ${s.langName}.',
            style: const TextStyle(color: Color(0xFFC9C9D1), fontSize: 14, height: 1.5),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Color(0xFFF2C9C5), fontSize: 12)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: s.apiKey.isEmpty && s.lang != 'zh'
                  ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))
                  : _make,
              child: Text(s.apiKey.isEmpty && s.lang != 'zh' ? 'Mở Cài đặt' : (s.aiOn ? 'Nhờ AI soạn bài' : 'Tạo bài offline')),
            ),
          ),
        ] else ...[
          Text('${lesson['title']}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, height: 1.35)),
          const SizedBox(height: 6),
          Text(
            '${words.length} từ mới · 1 hội thoại · ${(lesson['speaking'] as List?)?.length ?? 0} câu luyện nói'
            '${s.mistakes.isNotEmpty ? ' — bám theo lỗi anh làm sai gần đây.' : ''}',
            style: const TextStyle(color: Color(0xFFC9C9D1), fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final w in words.take(3))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFF2C2C33), borderRadius: BorderRadius.circular(8)),
                child: Text('${w['term']} ${s.lang == 'zh' ? w['reading'] : ''}', style: const TextStyle(color: Colors.white, fontSize: 15)),
              ),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LessonScreen(lesson: lesson))),
              child: const Text('Bắt đầu học · 15 phút'),
            ),
          ),
        ],
      ]),
    );
  }
}
