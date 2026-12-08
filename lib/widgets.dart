import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'ai_voice.dart';
import 'local_tts.dart';
import 'data.dart';
import 'text_util.dart';

/// Icon nét vẽ từ SVG (khớp bản thiết kế).
class SIcon extends StatelessWidget {
  final String paths;
  final Color color;
  final double size;
  const SIcon(this.paths, {super.key, this.color = C.ink, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$hex" '
      'stroke-width="2" stroke-linecap="round" stroke-linejoin="round">$paths</svg>',
      width: size,
      height: size,
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: color == Colors.white ? const BorderSide(color: C.line) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Đọc to bằng giọng máy (TTS) theo ngôn ngữ + giọng đã chọn (vùng, giới tính, tuổi).
class Speaker {
  Speaker._();
  static final FlutterTts _tts = FlutterTts();
  static List<Map<String, String>>? _voices;

  static Future<List<Map<String, String>>> allVoices() async {
    if (_voices != null) return _voices!;
    try {
      final v = await _tts.getVoices;
      _voices = [
        for (final m in (v as List? ?? []))
          if (m is Map) {for (final e in m.entries) '${e.key}': '${e.value}'}
      ];
    } catch (_) {
      _voices = [];
    }
    return _voices!;
  }

  static bool _matches(Map<String, String> v, String locale) {
    final loc = (v['locale'] ?? '').toLowerCase().replaceAll('_', '-');
    final name = (v['name'] ?? '').toLowerCase();
    switch (locale) {
      case 'zh-TW':
        return loc == 'zh-tw' || loc.startsWith('cmn-tw') || loc.contains('hant-tw') || name.startsWith('cmn-tw');
      case 'zh-HK':
        return loc == 'zh-hk' || loc.startsWith('yue') || loc.contains('hant-hk') || name.startsWith('yue');
      case 'zh-CN':
        return loc == 'zh-cn' || loc.startsWith('cmn-cn') || loc.contains('hans-cn') || name.startsWith('cmn-cn');
      default:
        return loc.startsWith(locale.toLowerCase());
    }
  }

  /// Danh sách giọng của máy cho 1 vùng (zh-CN / zh-TW / en-US).
  static Future<List<Map<String, String>>> voicesFor(String locale) async {
    final seen = <String>{};
    return [
      for (final v in await allVoices())
        if (_matches(v, locale) && seen.add('${v['name']}|${v['locale']}')) v
    ];
  }

  /// Đoán giới tính giọng: dùng trường gender nếu máy có, nếu không thì theo tên giọng quen thuộc.
  static String? guessGender(Map<String, String> v) {
    final g = (v['gender'] ?? '').toLowerCase();
    if (g.contains('female')) return 'f';
    if (g.contains('male')) return 'm';
    final n = (v['name'] ?? '').toLowerCase();
    const male = ['smtm', '-m0', '_m0', 'ccd', 'ctd', 'xiaogang', 'yunye', 'yunze', 'li-mu', 'limu', 'yunxi', 'yunyang', 'yunjian', 'yunhao', 'zhiwei', 'kangkang',
      'iol', 'iom', 'tpd', 'sfg', 'daniel', 'aaron', 'fred', 'alex', 'tom', 'rishi', 'eddy', 'reed', 'rocko', 'grandpa'];
    const female = ['smtf', '-f0', '_f0', 'ccc', 'cce', 'ctc', 'cte', 'ssa', 'tingting', 'ting-ting', 'meijia', 'mei-jia', 'yu-shu', 'yushu', 'sinji',
      'xiaoxiao', 'xiaoyi', 'hanhan', 'yating', 'huihui', 'samantha', 'karen', 'moira', 'tessa', 'sfb', 'tpc', 'tpf', 'grandma'];
    if (n.contains('female') || female.any(n.contains)) return 'f';
    if (n.contains('male') || male.any(n.contains)) return 'm';
    return null;
  }

  static int _quality(Map<String, String> v) {
    final q = (v['quality'] ?? '').toLowerCase();
    final n = int.tryParse(q);
    if (n != null) return n; // Android: 100–500
    if (q.contains('very high') || q.contains('premium')) return 500;
    if (q.contains('high') || q.contains('enhanced')) return 400;
    if (q.contains('low')) return 200;
    return 300;
  }

  /// Vùng giọng thật sự dùng: thiếu giọng Đài Loan / Hồng Kông thì dùng giọng đại lục.
  static Future<({String locale, String key})> effective(VoiceProfile v) async {
    if (v.locale != 'zh-CN' && (await voicesFor(v.locale)).isEmpty && (await voicesFor('zh-CN')).isNotEmpty) {
      return (locale: 'zh-CN', key: 'cn-${v.gender}');
    }
    return (locale: v.locale, key: v.key);
  }

  static String? _lastPicked;

  /// Giọng máy vừa dùng (hiện trong Cài đặt để dễ kiểm tra).
  static String lastDeviceVoice = '';

  /// Chọn giọng; matched = đúng giới tính (khỏi phải bóp cao độ).
  static Future<({Map<String, String> voice, bool matched})?> _pick(String locale, String key, String gender) async {
    final s = Store.i;
    final chosen = s.voiceNames[key];
    if (chosen != null && chosen.contains('|')) {
      final p = chosen.split('|');
      _lastPicked = p[0];
      return (voice: {'name': p[0], 'locale': p[1]}, matched: true);
    }
    final list = await voicesFor(locale);
    if (list.isEmpty) return null;
    final same = list.where((v) => guessGender(v) == gender).toList();
    final pool = same.isEmpty ? list : same;
    // ưu tiên giọng chất lượng cao, rồi giọng cài sẵn trên máy (không cần mạng)
    int local(Map<String, String> v) =>
        ((v['network_required'] ?? '') == '1' || (v['name'] ?? '').contains('network')) ? 1 : 0;
    pool.sort((a, b) {
      final q = _quality(b).compareTo(_quality(a));
      return q != 0 ? q : local(a).compareTo(local(b));
    });
    final v = pool.first;
    _lastPicked = v['name'];
    return (voice: {'name': v['name'] ?? '', 'locale': v['locale'] ?? locale}, matched: same.isNotEmpty);
  }

  static final AudioPlayer _player = AudioPlayer();
  static String _engineSet = '';
  static int _seq = 0; // huỷ lượt đọc cũ khi bấm đọc câu mới

  /// Danh sách engine TTS của máy (Android: Google, Samsung…).
  static Future<List<String>> engines() async {
    try {
      return [for (final e in (await _tts.getEngines as List? ?? [])) '$e'];
    } catch (_) {
      return [];
    }
  }

  /// "这是测试" → "这、是、测、试" để máy ngắt từng chữ khi nghe chậm.
  static String _split(String t) => t.characters.where((c) => RegExp(r'[㐀-鿿]').hasMatch(c)).join('，');

  /// voice: giọng riêng (vd. nhân vật trong nhóm chat); để trống = giọng chung trong Cài đặt.
  static Future<void> say(String text,
      {required String lang, double rate = 0.45, double? pitch, VoiceProfile? voice, int? localSid, bool wait = false}) async {
    final s = Store.i;
    final v = voice ?? s.voice;
    final my = ++_seq;
    final slow = rate < 0.35;
    await stop();
    final times = s.voiceRepeat.clamp(1, 3);
    Future<void> run() async {
      for (var i = 0; i < times && my == _seq; i++) {
        if (i > 0) await Future.delayed(const Duration(milliseconds: 700));
        if (my != _seq) return;
        await _once(text, lang: lang, rate: rate, pitch: pitch, v: v, slow: slow, wait: wait || times > 1, localSid: localSid);
      }
    }

    if (wait || times == 1) {
      await run();
    } else {
      run(); // đọc lặp chạy nền, không chặn màn hình
    }
  }

  static Future<void> _once(String text,
      {required String lang, required double rate, double? pitch, required VoiceProfile v, required bool slow, required bool wait, int? localSid}) async {
    final s = Store.i;
    final speed = (rate / 0.45 * s.voiceSpeed * v.rateFactor).clamp(0.4, 2.0).toDouble();
    // Giọng AI offline (chạy trong máy, không cần mạng / key)
    // Đã tải giọng AI offline thì luôn dùng (cả tiếng Trung lẫn tiếng Anh), không dùng giọng máy.
    if (s.voiceSource == 'local' || (s.voiceSource == 'device' && await LocalTts.isReady())) {
      try {
        if (!await LocalTts.isReady()) throw Exception('Chưa tải giọng AI offline — vào Cài đặt → Giọng đọc để tải (1 lần).');
        // giọng mặc định: giọng đã chọn; nhân vật (nhóm chat): mỗi người 1 giọng theo giới tính
        var sid = localSid ?? (identical(v, s.voice) || v.code == s.voice.code ? s.localVoice : LocalTts.pick(v.gender, v.code));
        // tiếng Anh: giọng nữ dùng giọng Anh bản xứ của mô hình (af_sol); giọng nam giữ giọng nam đã chọn
        if (lang != 'zh' && v.gender != 'm') sid = 1;
        // Chia câu dài thành đoạn ngắn: tạo xong đoạn đầu là đọc ngay, các đoạn sau tạo trong lúc đang đọc.
        final chunks = LocalTts.chunks(slow && s.slowSplit ? _split(text) : text);
        final sp = slow ? 0.7 : speed;
        final jobs = [for (final c in chunks) LocalTts.synth(c, sid: sid, speed: sp)];
        final my = _seq;
        Future<void> playAll() async {
          for (final j in jobs) {
            final raw = await j;
            if (my != _seq) return; // đã bấm đọc câu khác
            final f = await AiVoice.boosted(raw, s.voiceVolume);
            await _player.setVolume(s.voiceVolume.clamp(0.0, 1.0).toDouble());
            await _player.setPlaybackRate(1.0);
            await _player.play(DeviceFileSource(f.path));
            if (jobs.length > 1 || wait) {
              await _player.onPlayerComplete.first.timeout(const Duration(minutes: 2), onTimeout: () {});
            }
          }
        }

        if (wait || jobs.length == 1) {
          await jobs.first; // lỗi (chưa mở được mô hình) sẽ rơi xuống giọng máy
          await playAll();
        } else {
          await jobs.first;
          playAll();
        }
        return;
      } catch (e) {
        if (_shownError != '$e') {
          _shownError = '$e';
          messengerKey.currentState?.showSnackBar(SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('$e\nĐang đọc tạm bằng giọng máy.'),
          ));
        }
      }
    }
    if (s.voiceSource == 'gemini' || s.voiceSource == 'openai') {
      try {
        final raw = await AiVoice.synth(text, lang: lang, v: v, slow: slow);
        final f = await AiVoice.boosted(raw, s.voiceVolume);
        await _player.setVolume(s.voiceVolume.clamp(0.0, 1.0).toDouble());
        await _player.setPlaybackRate(slow ? speed.clamp(0.5, 1.0).toDouble() : speed);
        await _player.play(DeviceFileSource(f.path));
        if (wait) await _player.onPlayerComplete.first.timeout(const Duration(minutes: 2), onTimeout: () {});
        return;
      } catch (e) {
        _lastAiError = '$e';
        // lỗi mạng / hết lượt → dùng giọng máy, báo 1 lần cho mỗi lỗi khác nhau
        if (_shownError != '$e') {
          _shownError = '$e';
          messengerKey.currentState?.showSnackBar(SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
            content: Text('$e\nĐang đọc tạm bằng giọng máy.'),
          ));
        }
      }
    }
    // Giọng AI đã tải trước → phát offline, không tốn lượt
    if (s.voiceSource == 'device' && s.useAiCache) {
      final f = await AiVoice.cached(text, lang: lang, v: v, slow: slow);
      if (f != null) {
        final g = await AiVoice.boosted(f, s.voiceVolume);
        await _player.setVolume(s.voiceVolume.clamp(0.0, 1.0).toDouble());
        await _player.setPlaybackRate(slow ? 0.75 : speed);
        await _player.play(DeviceFileSource(g.path));
        if (wait) await _player.onPlayerComplete.first.timeout(const Duration(minutes: 2), onTimeout: () {});
        return;
      }
    }
    var locale = lang == 'zh' ? v.locale : 'en-US';
    var key = lang == 'zh' ? v.key : 'en-${v.gender}';
    // Máy không có giọng Đài Loan / Hồng Kông → đọc bằng giọng phổ thông đại lục (vẫn đúng tiếng Trung)
    if (lang == 'zh') {
      final e = await effective(v);
      locale = e.locale;
      key = e.key;
    }
    if (s.ttsEngine.isNotEmpty && s.ttsEngine != _engineSet) {
      try {
        await _tts.setEngine(s.ttsEngine);
        _engineSet = s.ttsEngine;
        _voices = null;
      } catch (_) {}
    }
    await _tts.awaitSpeakCompletion(wait);
    await _tts.setLanguage(locale);
    var matched = false;
    try {
      final picked = await _pick(locale, key, v.gender);
      if (picked != null && (picked.voice['name'] ?? '').isNotEmpty) {
        await _tts.setVoice(picked.voice);
        matched = picked.matched;
      }
    } catch (_) {}
    await _tts.setVolume(s.voiceVolume.clamp(0.0, 1.0).toDouble()); // giọng máy tối đa 100%
    await _tts.setSpeechRate((rate * v.rateFactor * s.voiceSpeed).clamp(0.1, 1.0).toDouble());
    // Chỉnh cao độ nhiều làm giọng máy bị rè → giữ trong khoảng hẹp.
    var p = s.voicePitch;
    if (!s.naturalVoice) p *= (pitch ?? v.pitch);
    // máy không có giọng đúng giới tính → hạ / nâng cao độ để vẫn ra giọng nam / nữ
    if (!matched) p *= v.gender == 'm' ? 0.8 : 1.08;
    await _tts.setPitch(p.clamp(0.7, 1.25).toDouble());
    lastDeviceVoice = '${_lastPicked ?? 'giọng mặc định'}${matched ? '' : ' (máy không có giọng ${v.gender == 'm' ? 'nam' : 'nữ'} → chỉnh cao độ)'}';
    await _tts.speak(slow && s.slowSplit && lang == 'zh' ? _split(text) : text);
  }

  static String? _lastAiError;
  static String _shownError = '';

  /// Lỗi giọng AI gần nhất (để màn Cài đặt báo cho người dùng).
  static String? takeAiError() {
    final e = _lastAiError;
    _lastAiError = null;
    return e;
  }

  static Future<void> stop() async {
    await _tts.stop();
    try {
      await _player.stop();
    } catch (_) {}
  }
}

class SpeakButton extends StatelessWidget {
  final String text;
  final String lang;
  final double size;
  const SpeakButton(this.text, {super.key, required this.lang, this.size = 40});
  @override
  Widget build(BuildContext context) {
    final red = lang == 'zh';
    return SizedBox(
      width: size,
      height: size,
      child: IconButton(
        tooltip: 'Nghe phát âm',
        style: IconButton.styleFrom(backgroundColor: red ? C.redBg : C.blueBg),
        onPressed: () => Speaker.say(text, lang: lang),
        icon: SIcon(Ico.speaker, color: red ? C.red : C.blue, size: size * 0.5),
      ),
    );
  }
}

/// Dùng để báo lỗi từ chỗ không có BuildContext (vd. giọng AI).
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

class BackHeader extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? trailing;
  final bool showBack;
  const BackHeader(this.title, {super.key, this.sub, this.trailing, this.showBack = false});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      if (showBack)
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: IconButton.outlined(
            tooltip: 'Quay lại',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.chevron_left),
          ),
        ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
      ),
      if (trailing != null) trailing!,
    ]);
  }
}

/// Chọn giọng: vùng (đại lục / Đài Loan), nam / nữ, độ tuổi.
class VoiceChips extends StatelessWidget {
  final VoiceProfile value;
  final ValueChanged<VoiceProfile> onChanged;
  final bool showRegion;
  const VoiceChips({super.key, required this.value, required this.onChanged, this.showRegion = true});

  Widget _group(Map<String, String> items, String cur, ValueChanged<String> pick) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final e in items.entries)
            ChoiceChip(
              label: Text(e.value, style: const TextStyle(fontSize: 13)),
              selected: cur == e.key,
              onSelected: (_) => pick(e.key),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (showRegion) ...[
        _group(VoiceProfile.regionNames, v.region, (x) => onChanged(VoiceProfile(x, v.gender, v.age))),
        const SizedBox(height: 6),
      ],
      _group(VoiceProfile.genderNames, v.gender, (x) => onChanged(VoiceProfile(v.region, x, v.age))),
      const SizedBox(height: 6),
      _group(VoiceProfile.ageNames, v.age, (x) => onChanged(VoiceProfile(v.region, v.gender, x))),
    ]);
  }
}

/// "5 phút trước", "hôm qua", "3 ngày trước"…
String fmtAgo(int ms) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'vừa xong';
  if (d.inHours < 1) return '${d.inMinutes} phút trước';
  if (d.inDays < 1) return '${d.inHours} giờ trước';
  if (d.inDays == 1) return 'hôm qua';
  return '${d.inDays} ngày trước';
}

/// Màu thanh điệu (kiểu Anki Chinese Support): 1 đỏ, 2 cam, 3 xanh lá, 4 xanh dương, nhẹ xám.
const toneColors = [Color(0xFF8A8A93), Color(0xFFD32F2F), Color(0xFFE07A00), Color(0xFF2E8B3D), Color(0xFF1E5BD8), Color(0xFF8A8A93)];

Color toneColor(int t) => toneColors[t.clamp(0, 5)];

/// Pinyin tô màu theo thanh điệu (tắt được trong Cài đặt).
class PinyinText extends StatelessWidget {
  final String pinyin;
  final double size;
  final FontWeight weight;
  final Color? color; // màu khi tắt tô màu
  final TextAlign align;
  const PinyinText(this.pinyin, {super.key, this.size = 14, this.weight = FontWeight.w500, this.color, this.align = TextAlign.start});

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: size, fontWeight: weight, color: color ?? C.muted, height: 1.35);
    if (!Store.i.toneColor) return Text(pinyin, style: base, textAlign: align);
    return Text.rich(
      TextSpan(children: [
        for (final p in splitPinyin(pinyin))
          TextSpan(text: p.text, style: p.tone == 0 ? base : base.copyWith(color: toneColor(p.tone))),
      ]),
      textAlign: align,
    );
  }
}

/// Ảnh đại diện nhân vật AI (ảnh người dùng tải lên, không có thì hiện chữ cái đầu).
class AiAvatar extends StatelessWidget {
  final String keyName, label;
  final Color color;
  final double size;
  const AiAvatar(this.keyName, {super.key, required this.label, this.color = C.red, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final path = Store.i.avatars[keyName];
    if (path != null && File(path).existsSync()) {
      return ClipOval(child: Image.file(File(path), width: size, height: size, fit: BoxFit.cover));
    }
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color.withValues(alpha: .15),
      child: Text(label.isEmpty ? '?' : label.characters.first,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: size * .42)),
    );
  }
}

/// Hỏi trước khi xoá. Trả về: null = huỷ, true = xoá nhưng GIỮ dữ liệu đã tải, false = xoá hết.
Future<bool?> confirmDelete(BuildContext context, {required String title, String keepLabel = 'Giữ dữ liệu đã tải về máy'}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: const Text('Có giữ lại dữ liệu đã tải về máy không? Giữ lại thì lần sau dùng lại không phải tải / tốn lượt AI.'),
      actionsAlignment: MainAxisAlignment.end,
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Xoá hết', style: TextStyle(color: C.red))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(keepLabel, textAlign: TextAlign.center)),
      ],
    ),
  );
}
