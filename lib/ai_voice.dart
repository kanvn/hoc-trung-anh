import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data.dart';
import 'gemini.dart';

/// Giọng AI (Gemini TTS / OpenAI TTS): tự nhiên, không rè, chỉnh được vùng miền, tuổi, cảm xúc bằng lời mô tả.
/// File âm thanh được lưu đệm trên máy nên câu đã nghe rồi không tốn thêm lượt gọi.

const geminiVoices = <String, String>{
  'Kore': 'Nữ · chắc, rõ', 'Leda': 'Nữ · trẻ trung', 'Aoede': 'Nữ · nhẹ nhàng', 'Zephyr': 'Nữ · tươi sáng',
  'Despina': 'Nữ · mềm mại', 'Sulafat': 'Nữ · ấm', 'Vindemiatrix': 'Nữ · dịu dàng', 'Achernar': 'Nữ · trong',
  'Puck': 'Nam · vui vẻ', 'Charon': 'Nam · rõ ràng (tin tức)', 'Orus': 'Nam · chắc', 'Fenrir': 'Nam · hào hứng',
  'Iapetus': 'Nam · trong', 'Algieba': 'Nam · trầm êm', 'Gacrux': 'Nữ · trưởng thành', 'Sadaltager': 'Nam · hiểu biết',
};
const openaiVoices = <String, String>{
  'nova': 'Nữ · tươi', 'shimmer': 'Nữ · trong', 'coral': 'Nữ · ấm', 'sage': 'Nữ · điềm tĩnh',
  'alloy': 'Trung tính', 'echo': 'Nam · rõ', 'onyx': 'Nam · trầm', 'ash': 'Nam · trẻ', 'ballad': 'Nam · mềm', 'verse': 'Nam · biểu cảm',
};

/// Kiểu nói (đưa vào lời dặn cho giọng AI).
const voiceStyles = <String, (String, String)>{
  'natural': ('Tự nhiên', 'Speak naturally and clearly, like a friendly native speaker.'),
  'teacher': ('Giáo viên chậm rãi', 'Speak slowly and very clearly like a patient Mandarin teacher, pronouncing every tone carefully.'),
  'news': ('Phát thanh viên', 'Speak like a professional news anchor: standard, crisp, neutral.'),
  'friend': ('Bạn bè thân mật', 'Speak casually and warmly, like chatting with a close friend.'),
  'happy': ('Vui vẻ', 'Speak in a cheerful, upbeat tone.'),
  'serious': ('Nghiêm túc · công việc', 'Speak in a polite, serious business tone, like a meeting with a client.'),
  'gentle': ('Dịu dàng', 'Speak softly and gently.'),
  'fast': ('Nhanh như người bản xứ', 'Speak at a fast, natural native pace.'),
  'whisper': ('Thì thầm', 'Whisper softly.'),
  'custom': ('Tự mô tả…', ''),
};

String _ageDesc(String age) => const {
      'child': 'a young child (about 8 years old)',
      'young': 'a young adult in their twenties',
      'adult': 'a middle-aged adult',
      'old': 'an elderly person (about 70 years old), slightly slower',
    }[age] ??
    'an adult';

String _regionDesc(String region) => const {
      'tw': 'Mandarin with a natural Taiwanese accent',
      'hk': 'Cantonese as spoken in Hong Kong',
    }[region] ??
    'standard Mainland Mandarin (Putonghua)';

class AiVoice {
  /// Lời dặn đầy đủ: kiểu nói + vùng miền + tuổi + giới tính.
  static String instructions(VoiceProfile v, {bool slow = false, required String lang}) {
    final s = Store.i;
    final style = s.voiceStyle == 'custom' ? s.voiceStyleCustom : (voiceStyles[s.voiceStyle]?.$2 ?? '');
    final who = '${v.gender == 'f' ? 'female' : 'male'} voice, sounding like ${_ageDesc(v.age)}';
    final langPart = lang == 'zh' ? 'Speak ${_regionDesc(v.region)}.' : 'Speak English.';
    return '$langPart Use a $who. $style${slow ? ' Speak slowly, with a short pause between words.' : ''}'.trim();
  }

  static int _fnv(String s) {
    var h = 0xcbf29ce484222325;
    for (final c in utf8.encode(s)) {
      h ^= c;
      h = (h * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return h;
  }

  /// Trả về file âm thanh (đã lưu đệm) cho câu [text].
  static Future<File> synth(String text, {required String lang, required VoiceProfile v, bool slow = false}) async {
    final s = Store.i;
    final src = s.voiceSource;
    final voice = s.aiVoice[src] ?? (src == 'gemini' ? 'Kore' : 'nova');
    final instr = instructions(v, slow: slow, lang: lang);
    final dir = Directory('${(await getTemporaryDirectory()).path}/tts');
    if (!await dir.exists()) await dir.create(recursive: true);
    final key = _fnv('$src|${s.aiTtsModel[src]}|$voice|$instr|$text').toRadixString(16);
    final f = File('${dir.path}/$key.${src == 'gemini' ? 'wav' : 'mp3'}');
    if (await f.exists() && await f.length() > 100) return f;
    final bytes = src == 'gemini' ? await _gemini(text, voice, instr) : await _openai(text, voice, instr);
    await f.writeAsBytes(bytes);
    return f;
  }

  static String _key(String id) {
    final k = Store.i.keys[id] ?? '';
    if (k.trim().isEmpty) {
      throw GeminiError('Giọng AI ${id == 'gemini' ? 'Gemini' : 'ChatGPT'} cần API key của ${id == 'gemini' ? 'Google Gemini' : 'OpenAI'} trong Cài đặt.');
    }
    return k.trim();
  }

  static Future<Uint8List> _gemini(String text, String voice, String instr) async {
    final model = Store.i.aiTtsModel['gemini'] ?? 'gemini-2.5-flash-preview-tts';
    final r = await http
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'),
          headers: {'Content-Type': 'application/json', 'x-goog-api-key': _key('gemini')},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': '$instr\nSay exactly this text, nothing else:\n$text'}
                ]
              }
            ],
            'generationConfig': {
              'responseModalities': ['AUDIO'],
              'speechConfig': {
                'voiceConfig': {
                  'prebuiltVoiceConfig': {'voiceName': voice}
                }
              }
            }
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) throw GeminiError('Giọng Gemini lỗi ${r.statusCode}: ${_err(r)}');
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final parts = (j['candidates']?[0]?['content']?['parts'] as List?) ?? [];
    dynamic data;
    for (final p in parts) {
      if (p is Map && p['inlineData'] is Map) {
        data = (p['inlineData'] as Map)['data'];
        break;
      }
    }
    if (data == null) throw GeminiError('Giọng Gemini không trả âm thanh.');
    return _wav(base64Decode('$data'), 24000);
  }

  static Future<Uint8List> _openai(String text, String voice, String instr) async {
    final model = Store.i.aiTtsModel['openai'] ?? 'gpt-4o-mini-tts';
    final r = await http
        .post(
          Uri.parse('https://api.openai.com/v1/audio/speech'),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${_key('openai')}'},
          body: jsonEncode({
            'model': model,
            'voice': voice,
            'input': text,
            if (!model.startsWith('tts-1')) 'instructions': instr,
            'response_format': 'mp3',
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) throw GeminiError('Giọng ChatGPT lỗi ${r.statusCode}: ${_err(r)}');
    return r.bodyBytes;
  }

  static String _err(http.Response r) {
    try {
      return '${jsonDecode(utf8.decode(r.bodyBytes))['error']['message']}';
    } catch (_) {
      return utf8.decode(r.bodyBytes, allowMalformed: true);
    }
  }

  /// Bọc PCM 16-bit mono thành file WAV.
  static Uint8List _wav(List<int> pcm, int rate) {
    final b = BytesBuilder();
    void str(String x) => b.add(ascii.encode(x));
    void u32(int v) => b.add(Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little));
    void u16(int v) => b.add(Uint8List(2)..buffer.asByteData().setUint16(0, v, Endian.little));
    str('RIFF');
    u32(36 + pcm.length);
    str('WAVE');
    str('fmt ');
    u32(16);
    u16(1);
    u16(1);
    u32(rate);
    u32(rate * 2);
    u16(2);
    u16(16);
    str('data');
    u32(pcm.length);
    b.add(pcm);
    return b.toBytes();
  }

  /// Xoá file âm thanh lưu đệm.
  static Future<int> clearCache() async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/tts');
    if (!await dir.exists()) return 0;
    var n = 0;
    await for (final f in dir.list()) {
      await f.delete();
      n++;
    }
    return n;
  }
}
