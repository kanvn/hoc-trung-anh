import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../data.dart';
import '../gemini.dart';
import '../stt.dart';
import '../widgets.dart';
import 'package:url_launcher/url_launcher.dart';

final _han = RegExp(r'[㐀-鿿]');

/// Danh sách bài hát karaoke (người dùng tự dán lời hoặc AI sáng tác bài mới để luyện).
class KaraokeListScreen extends StatelessWidget {
  const KaraokeListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final songs = s.songs;
            return ListView(padding: const EdgeInsets.all(20), children: [
              const BackHeader('Karaoke tiếng Trung', sub: 'Hát theo lời có pinyin · chấm điểm phát âm', showBack: true),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SongEditScreen())),
                    icon: const Icon(Icons.edit_note, size: 18),
                    label: const Text('Dán lời bài hát'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: C.ink),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SongEditScreen(compose: true))),
                    icon: const SIcon(Ico.spark, color: Colors.white, size: 18),
                    label: const Text('AI sáng tác bài'),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              const Text('Lời bài hát có bản quyền nên app không có sẵn — anh tự dán lời bài mình thích (kèm link YouTube để hát theo nhạc), '
                  'hoặc nhờ AI viết bài mới dùng từ vựng đang học.',
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
              const SizedBox(height: 16),
              if (songs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Chưa có bài nào.', textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
                ),
              for (final song in songs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KaraokeScreen(song: song))),
                    child: Row(children: [
                      const Icon(Icons.mic_external_on, color: C.red),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${song['title']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          Text(
                              '${(song['lines'] as List?)?.length ?? 0} dòng'
                              '${'${song['youtube'] ?? ''}'.isNotEmpty ? ' · có nhạc YouTube' : ''}'
                              '${song['best'] != null ? ' · điểm cao nhất ${song['best']}' : ''}',
                              style: const TextStyle(fontSize: 12, color: C.muted)),
                        ]),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => SongEditScreen(song: song)));
                          } else {
                            confirmDelete(context,
                                    title: 'Xoá bài "${song['title']}"?',
                                    keepLabel: 'Giữ lời đã tải (lần sau thêm lại không tốn lượt)')
                                .then((r) async {
                              if (r == null) return;
                              await s.deleteSong('${song['id']}');
                              if (r == false && '${song['youtube'] ?? ''}'.isNotEmpty) {
                                await s.cacheDelete('karaoke', '${s.zhScript}|${song['youtube']}');
                              }
                            });
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Sửa')),
                          PopupMenuItem(value: 'del', child: Text('Xoá')),
                        ],
                      ),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// Thêm / sửa bài: dán lời hoặc AI sáng tác; gắn pinyin (offline) hoặc AI dịch từng dòng.
class SongEditScreen extends StatefulWidget {
  final Map<String, dynamic>? song;
  final bool compose;
  const SongEditScreen({super.key, this.song, this.compose = false});
  @override
  State<SongEditScreen> createState() => _SongEditScreenState();
}

class _SongEditScreenState extends State<SongEditScreen> {
  final s = Store.i;
  late final _title = TextEditingController(text: '${widget.song?['title'] ?? ''}');
  late final _yt = TextEditingController(text: '${widget.song?['youtube'] ?? ''}');
  late final _lyrics = TextEditingController(
      text: ((widget.song?['lines'] as List?) ?? []).map((l) => '${(l as Map)['text']}').join('\n'));
  final _idea = TextEditingController();
  String _style = 'Pop nhẹ nhàng';
  bool _busy = false;

  /// Lấy lời + thời gian từng dòng từ video YouTube (Gemini nghe video). Lưu lại trên máy, lần sau mở ngay.
  Future<void> _fromYoutube() async {
    final u = _yt.text.trim();
    if (!u.contains('youtu')) {
      toast(context, 'Dán link YouTube trước (youtube.com hoặc youtu.be)');
      return;
    }
    setState(() => _busy = true);
    try {
      final key = '${s.zhScript}|$u';
      var j = await s.cacheGet('karaoke', key);
      final fromCache = j != null;
      if (j == null) {
        if (!s.aiOn || !s.aiProvider.isGemini) {
          throw Exception('Lấy lời từ YouTube cần AI Google Gemini (Cài đặt → Mô hình AI → Google Gemini + key).');
        }
        j = await s.ai.askJsonParts([
          {
            'fileData': {'fileUri': u}
          },
          {
            'text': '''
Nghe video này và chép lại lời hát / lời nói tiếng Trung theo từng dòng (chữ ${s.zhScript}), đúng thứ tự, kèm thời điểm bắt đầu mỗi dòng (giây).
Người dùng tự cung cấp video để luyện hát cho riêng mình. Nếu không phải tiếng Trung thì trả lines rỗng.
JSON: {"title":"tên bài","lines":[{"start":giây (số),"text":"dòng lời","p":"pinyin có dấu thanh","vi":"dịch tiếng Việt ngắn"}]}'''
          },
        ]);
      }
      final lines = [for (final l in ((j is Map ? j['lines'] : null) as List? ?? [])) Map<String, dynamic>.from(l as Map)];
      if (lines.isEmpty) throw Exception('Không lấy được lời từ video này.');
      if (!fromCache) await s.cachePut('karaoke', key, j);
      final times = [for (final l in lines) (l['start'] is num ? l['start'] as num : num.tryParse('${l['start']}') ?? 0).toDouble()];
      final song = {
        ...?widget.song,
        'id': widget.song?['id'] ?? '${DateTime.now().millisecondsSinceEpoch}',
        'title': _title.text.trim().isNotEmpty ? _title.text.trim() : '${(j as Map)['title'] ?? 'Bài hát YouTube'}',
        'youtube': u,
        'lines': [
          for (final l in lines) {'text': '${l['text']}', 'p': '${l['p'] ?? s.autoPinyin('${l['text']}')}', 'vi': '${l['vi'] ?? ''}'}
        ],
        'times': times,
      };
      await s.saveSong(song);
      if (mounted) {
        if (fromCache) toast(context, 'Dùng lời đã lưu trên máy (không tốn lượt AI)');
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => KaraokeScreen(song: song)));
      }
    } catch (e) {
      if (mounted) toast(context, '$e'.replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _compose() async {
    setState(() => _busy = true);
    try {
      final words = s.cards.where((c) => c.lang == 'zh').toList().reversed.take(15).map((c) => c.term).join('、');
      final j = await s.ai.askJson('''
Sáng tác MỘT bài hát tiếng Trung hoàn toàn mới (không chép bài có sẵn), phong cách: $_style, chủ đề: ${_idea.text.trim().isEmpty ? 'công việc và cuộc sống ở nhà máy, bạn bè, gia đình' : _idea.text.trim()}.
Dành cho người Việt học tiếng Trung trình độ ${s.hskLevel}, chữ ${s.zhScript}. Câu ngắn (5–12 chữ), vần dễ hát, có điệp khúc lặp lại. Dùng một số từ đang học: $words
Trả JSON: {"title":"tên bài tiếng Trung + tên tiếng Việt","lines":[{"text":"dòng lời","p":"pinyin có dấu thanh","vi":"dịch tiếng Việt"}]} (16–24 dòng).''',
          temperature: 0.95);
      final lines = j is Map ? (j['lines'] as List? ?? []) : Gemini.asList(j);
      final song = {
        'id': '${DateTime.now().millisecondsSinceEpoch}',
        'title': '${j is Map ? j['title'] ?? 'Bài hát AI' : 'Bài hát AI'}',
        'youtube': '',
        'lines': [
          for (final l in lines)
            if (l is Map) {'text': '${l['text']}', 'p': '${l['p'] ?? ''}', 'vi': '${l['vi'] ?? ''}'}
        ],
      };
      await s.saveSong(song);
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => KaraokeScreen(song: song)));
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Gắn pinyin offline; nếu có key thì AI dịch nghĩa từng dòng (chỉ xử lý lời anh dán vào).
  Future<void> _save({bool ai = false}) async {
    final raw = _lyrics.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
    if (raw.isEmpty) {
      toast(context, 'Dán lời bài hát trước đã');
      return;
    }
    setState(() => _busy = true);
    await s.ensureHsk();
    final old = {for (final l in (widget.song?['lines'] as List?) ?? []) '${(l as Map)['text']}': l};
    var lines = <Map<String, dynamic>>[
      for (final t in raw)
        {
          'text': t,
          'p': old[t]?['p'] ?? s.segmentOffline(t).map((x) => x['p'] == '' ? x['w'] : x['p']).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
          'vi': old[t]?['vi'] ?? '',
        }
    ];
    if (ai) {
      try {
        final j = await s.ai.askJson('''
Với từng dòng tiếng Trung sau (lời bài hát người học tự dán), cho pinyin có dấu thanh và dịch tiếng Việt ngắn gọn. Giữ đúng thứ tự, đúng số dòng.
${raw.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')}
Trả JSON: {"lines":[{"p":"pinyin","vi":"dịch"}]}''', temperature: 0.2, cache: true);
        final out = j is Map ? (j['lines'] as List? ?? []) : Gemini.asList(j);
        for (var i = 0; i < lines.length && i < out.length; i++) {
          final o = out[i];
          if (o is Map) {
            lines[i]['p'] = '${o['p'] ?? lines[i]['p']}';
            lines[i]['vi'] = '${o['vi'] ?? ''}';
          }
        }
      } catch (e) {
        if (mounted) toast(context, '$e — đã lưu với pinyin tự động.');
      }
    }
    final song = {
      ...?widget.song,
      'id': widget.song?['id'] ?? '${DateTime.now().millisecondsSinceEpoch}',
      'title': _title.text.trim().isEmpty ? raw.first : _title.text.trim(),
      'youtube': _yt.text.trim(),
      'lines': lines,
    };
    // lời thay đổi thì mốc thời gian cũ không còn đúng
    if (widget.song != null && (widget.song!['lines'] as List).length != lines.length) song.remove('times');
    await s.saveSong(song);
    if (mounted) {
      setState(() => _busy = false);
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => KaraokeScreen(song: song)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final compose = widget.compose;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader(compose ? 'AI sáng tác bài hát' : (widget.song == null ? 'Thêm bài hát' : 'Sửa bài hát'), showBack: true),
          const SizedBox(height: 14),
          if (compose) ...[
            TextField(controller: _idea, decoration: const InputDecoration(labelText: 'Chủ đề / ý tưởng (vd: đi giao hàng, nhớ nhà, Tết)')),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final st in ['Pop nhẹ nhàng', 'Vui nhộn thiếu nhi', 'Ballad buồn', 'Rap đơn giản', 'Dân ca', 'Rock sôi động'])
                ChoiceChip(label: Text(st), selected: _style == st, onSelected: (_) => setState(() => _style = st)),
            ]),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy ? null : _compose,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const SIcon(Ico.spark, color: Colors.white, size: 18),
              label: const Text('Sáng tác'),
            ),
          ] else ...[
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Tên bài')),
            const SizedBox(height: 10),
            TextField(controller: _yt, decoration: const InputDecoration(labelText: 'Link YouTube (để hát theo nhạc)')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _fromYoutube,
                  icon: const Icon(Icons.smart_display, size: 18),
                  label: const Text('Lấy lời + nhịp từ YouTube'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Tìm bài karaoke trên YouTube',
                onPressed: () => launchUrl(
                    Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeComponent('${_title.text.trim()} 拼音 歌词 karaoke')}'),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.search),
              ),
            ]),
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 4),
              child: Text('AI Gemini nghe video, chép lời theo dòng kèm thời gian → lời tự chạy theo nhạc. Lưu trên máy, lần sau mở không tốn lượt. Hoặc tự dán lời bên dưới.',
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _lyrics,
              minLines: 8,
              maxLines: 20,
              decoration: const InputDecoration(hintText: 'Dán lời bài hát tiếng Trung, mỗi dòng một câu'),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                  onPressed: _busy ? null : () => _save(),
                  child: const Text('Lưu (pinyin tự động)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _busy ? null : () => _save(ai: true),
                  child: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Lưu + AI dịch'),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// Màn hát karaoke: lời chạy theo nhạc, pinyin, đọc mẫu, hát vào micro để chấm điểm.
class KaraokeScreen extends StatefulWidget {
  final Map<String, dynamic> song;
  const KaraokeScreen({super.key, required this.song});
  @override
  State<KaraokeScreen> createState() => _KaraokeScreenState();
}

class _KaraokeScreenState extends State<KaraokeScreen> {
  final s = Store.i;
  late Map<String, dynamic> _song = Map<String, dynamic>.from(widget.song);
  final _scroll = ScrollController();
  WebViewController? _web;
  int _cur = 0;
  bool _playing = false, _sync = false, _mic = false, _showVi = true;
  double _videoT = 0; // giây (từ YouTube)
  double _secPerLine = 4.0; // khi không có nhạc
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  final Map<int, int> _scores = {};
  String _heard = '';
  List<double> _syncTimes = [];

  List<Map<String, dynamic>> get _lines => [for (final l in (_song['lines'] as List? ?? [])) Map<String, dynamic>.from(l as Map)];
  List<double>? get _times => (_song['times'] as List?)?.map((e) => (e as num).toDouble()).toList();
  String? get _ytId {
    final u = '${_song['youtube'] ?? ''}';
    final m = RegExp(r'(?:v=|youtu\.be/|shorts/|embed/)([\w-]{11})').firstMatch(u);
    return m?.group(1);
  }

  @override
  void initState() {
    super.initState();
    final id = _ytId;
    if (id != null) {
      _web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel('T', onMessageReceived: (m) {
          final t = double.tryParse(m.message);
          if (t != null) _onVideoTime(t);
        })
        ..loadHtmlString('''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>body{margin:0;background:#000}#p{width:100vw;height:56.25vw}</style></head><body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player;function onYouTubeIframeAPIReady(){player=new YT.Player('p',{videoId:'$id',playerVars:{playsinline:1,rel:0}});
setInterval(function(){try{if(player&&player.getCurrentTime)T.postMessage(String(player.getCurrentTime()))}catch(e){}},250);}
function play(){player.playVideo()} function pause(){player.pauseVideo()} function seek(t){player.seekTo(t,true)}
</script></body></html>''', baseUrl: 'https://www.youtube.com');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    Stt.stop();
    Speaker.stop();
    super.dispose();
  }

  void _onVideoTime(double t) {
    _videoT = t;
    final times = _times;
    if (_sync || times == null || times.isEmpty) return;
    var i = 0;
    for (var k = 0; k < times.length; k++) {
      if (t >= times[k]) i = k;
    }
    if (i != _cur && mounted) _go(i, speak: false);
  }

  void _go(int i, {bool speak = false}) {
    final n = _lines.length;
    if (n == 0) return;
    setState(() {
      _cur = i.clamp(0, n - 1);
      _heard = '';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo((_cur * 92.0 - 120).clamp(0, _scroll.position.maxScrollExtent),
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
    if (speak) Speaker.say('${_lines[_cur]['text']}', lang: 'zh');
  }

  /// Chạy lời: có nhạc YouTube thì theo thời gian video, không có thì theo nhịp (giây/dòng).
  void _togglePlay() {
    if (_playing) {
      _web?.runJavaScript('pause()');
      _timer?.cancel();
      _clock.stop();
      setState(() => _playing = false);
      return;
    }
    setState(() => _playing = true);
    if (_web != null) {
      _web!.runJavaScript('play()');
      if (_times == null) toast(context, 'Bài này chưa có mốc thời gian — bấm "Canh lời theo nhạc" để lời chạy đúng nhịp.');
    } else {
      _clock.start();
      _timer = Timer.periodic(Duration(milliseconds: (_secPerLine * 1000).round()), (_) {
        if (_cur >= _lines.length - 1) {
          _togglePlay();
        } else {
          _go(_cur + 1, speak: true);
        }
      });
      Speaker.say('${_lines[_cur]['text']}', lang: 'zh');
    }
  }

  /// Canh lời: phát nhạc, bấm "Dòng tiếp" đúng lúc mỗi dòng bắt đầu → lưu mốc thời gian.
  void _startSync() {
    setState(() {
      _sync = true;
      _syncTimes = [];
      _cur = 0;
    });
    _web?.runJavaScript('seek(0);play()');
    toast(context, 'Nghe nhạc, bấm "Dòng tiếp" ngay khi mỗi dòng bắt đầu hát.');
  }

  Future<void> _syncTap() async {
    _syncTimes.add(_videoT);
    if (_syncTimes.length >= _lines.length) {
      _song = {..._song, 'times': _syncTimes};
      await s.saveSong(_song);
      setState(() => _sync = false);
      if (mounted) toast(context, 'Đã canh xong! Lời sẽ tự chạy theo nhạc.');
    } else {
      _go(_syncTimes.length);
    }
  }

  // ----- Hát vào micro, chấm điểm -----
  Future<void> _toggleMic() async {
    if (_mic) {
      await Stt.stop();
      setState(() => _mic = false);
      _grade();
      return;
    }
    setState(() => _heard = '');
    final ok = await Stt.start('zh', (t, fin) {
      if (!mounted) return;
      setState(() => _heard = t);
      if (fin) {
        setState(() => _mic = false);
        _grade();
      }
    });
    if (!ok && mounted) toast(context, 'Máy chưa cho phép micro / nhận dạng giọng nói');
    if (mounted) setState(() => _mic = ok);
  }

  /// Điểm = % chữ của dòng nghe được đúng thứ tự (LCS).
  void _grade() {
    final target = '${_lines[_cur]['text']}'.characters.where(_han.hasMatch).toList();
    final got = _heard.characters.where(_han.hasMatch).toList();
    if (target.isEmpty || got.isEmpty) return;
    final dp = List.generate(target.length + 1, (_) => List.filled(got.length + 1, 0));
    for (var i = 1; i <= target.length; i++) {
      for (var j = 1; j <= got.length; j++) {
        dp[i][j] = target[i - 1] == got[j - 1] ? dp[i - 1][j - 1] + 1 : (dp[i - 1][j] > dp[i][j - 1] ? dp[i - 1][j] : dp[i][j - 1]);
      }
    }
    final score = (dp[target.length][got.length] * 100 / target.length).round();
    setState(() => _scores[_cur] = score);
    s.markStudied();
    if (score < 60) s.addMistake('Karaoke: ${_lines[_cur]['text']} (máy nghe: $_heard)');
    final avg = _avg;
    if (_scores.length >= (_lines.length / 2).ceil() && avg > ((_song['best'] as num?) ?? 0)) {
      _song = {..._song, 'best': avg};
      s.saveSong(_song);
    }
  }

  int get _avg => _scores.isEmpty ? 0 : (_scores.values.reduce((a, b) => a + b) / _scores.length).round();

  Color _scoreColor(int v) => v >= 85 ? C.green : v >= 60 ? C.amber : C.red;

  @override
  Widget build(BuildContext context) {
    final lines = _lines;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_song['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(_scores.isEmpty ? 'Bấm 🎤 để hát từng dòng và chấm điểm' : 'Điểm trung bình $_avg · đã hát ${_scores.length}/${lines.length} dòng',
                      style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
              IconButton(
                tooltip: _showVi ? 'Ẩn nghĩa' : 'Hiện nghĩa',
                onPressed: () => setState(() => _showVi = !_showVi),
                icon: Icon(_showVi ? Icons.translate : Icons.translate_outlined, color: _showVi ? C.red : C.muted),
              ),
              if (_web != null)
                IconButton(tooltip: 'Canh lời theo nhạc', onPressed: _startSync, icon: const Icon(Icons.timer_outlined)),
            ]),
          ),
          if (_web != null) AspectRatio(aspectRatio: 16 / 9, child: WebViewWidget(controller: _web!)),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
              itemCount: lines.length,
              itemBuilder: (_, i) {
                final l = lines[i];
                final on = i == _cur;
                final sc = _scores[i];
                return GestureDetector(
                  onTap: () {
                    _go(i, speak: !_playing);
                    final t = _times;
                    if (t != null && i < t.length) _web?.runJavaScript('seek(${t[i]})');
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: on ? C.redBg : Colors.white,
                      border: Border.all(color: on ? C.red : C.line),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (s.showPinyin && '${l['p']}'.isNotEmpty) PinyinText('${l['p']}', size: on ? 14 : 12),
                          Text('${l['text']}',
                              style: TextStyle(fontSize: on ? 24 : 18, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.ink : C.muted)),
                          if (_showVi && '${l['vi']}'.isNotEmpty) Text('${l['vi']}', style: const TextStyle(fontSize: 12, color: C.muted)),
                          if (on && _heard.isNotEmpty) Text('Máy nghe: $_heard', style: const TextStyle(fontSize: 12, color: C.blue)),
                        ]),
                      ),
                      if (sc != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: _scoreColor(sc).withValues(alpha: .12), borderRadius: BorderRadius.circular(99)),
                          child: Text('$sc', style: TextStyle(fontWeight: FontWeight.w700, color: _scoreColor(sc))),
                        ),
                    ]),
                  ),
                );
              },
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: _sync
                ? Row(children: [
                    Expanded(child: Text('Canh lời: dòng ${_syncTimes.length + 1}/${lines.length}', style: const TextStyle(fontWeight: FontWeight.w600))),
                    FilledButton(onPressed: _syncTap, child: const Text('Dòng tiếp ▶')),
                  ])
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    if (_web == null)
                      Row(children: [
                        Text('Nhịp: ${_secPerLine.toStringAsFixed(1)} giây/dòng', style: const TextStyle(fontSize: 12, color: C.muted)),
                        Expanded(
                          child: Slider(
                            value: _secPerLine,
                            min: 2,
                            max: 8,
                            divisions: 12,
                            onChanged: (v) => setState(() => _secPerLine = v),
                          ),
                        ),
                      ]),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      IconButton(tooltip: 'Dòng trước', onPressed: () => _go(_cur - 1, speak: true), icon: const Icon(Icons.skip_previous)),
                      IconButton(
                        tooltip: 'Đọc mẫu dòng này',
                        onPressed: () => Speaker.say('${lines[_cur]['text']}', lang: 'zh'),
                        icon: const SIcon(Ico.speaker, color: C.blue),
                      ),
                      IconButton.filled(
                        tooltip: _playing ? 'Dừng' : 'Chạy lời',
                        style: IconButton.styleFrom(backgroundColor: C.red, minimumSize: const Size(56, 56)),
                        onPressed: _togglePlay,
                        icon: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 30),
                      ),
                      IconButton.filled(
                        tooltip: _mic ? 'Dừng hát' : 'Hát dòng này',
                        style: IconButton.styleFrom(backgroundColor: _mic ? C.red : C.greenBg, minimumSize: const Size(48, 48)),
                        onPressed: _toggleMic,
                        icon: SIcon(Ico.mic, color: _mic ? Colors.white : C.green),
                      ),
                      IconButton(tooltip: 'Dòng sau', onPressed: () => _go(_cur + 1, speak: true), icon: const Icon(Icons.skip_next)),
                    ]),
                  ]),
          ),
        ]),
      ),
    );
  }
}
