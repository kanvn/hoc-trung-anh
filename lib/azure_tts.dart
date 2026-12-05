import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Giọng AI của Microsoft qua Azure Speech (REST, chính thức).
/// Câu đã đọc được lưu file mp3 trên máy → đọc lại không tốn lượt.
class AzureTts {
  AzureTts._();

  /// Giọng gợi ý theo vùng · giới tính · độ tuổi.
  static const voices = <String, List<List<String>>>{
    // key: [tên giọng, mô tả]
    'cn-f': [
      ['zh-CN-XiaoxiaoNeural', '晓晓 Xiaoxiao · nữ trẻ, trong (hay nhất)'],
      ['zh-CN-XiaoyiNeural', '晓伊 Xiaoyi · nữ trẻ, dễ thương'],
      ['zh-CN-XiaohanNeural', '晓涵 Xiaohan · nữ, ấm'],
      ['zh-CN-XiaochenNeural', '晓辰 Xiaochen · nữ, tự nhiên'],
      ['zh-CN-XiaoruiNeural', '晓睿 Xiaorui · nữ lớn tuổi'],
      ['zh-CN-XiaoshuangNeural', '晓双 Xiaoshuang · bé gái'],
    ],
    'cn-m': [
      ['zh-CN-YunxiNeural', '云希 Yunxi · nam trẻ, rõ (hay nhất)'],
      ['zh-CN-YunjianNeural', '云健 Yunjian · nam, mạnh'],
      ['zh-CN-YunyangNeural', '云扬 Yunyang · nam, phát thanh viên'],
      ['zh-CN-YunzeNeural', '云泽 Yunze · nam lớn tuổi'],
      ['zh-CN-YunxiaNeural', '云夏 Yunxia · bé trai'],
    ],
    'tw-f': [
      ['zh-TW-HsiaoChenNeural', '曉臻 HsiaoChen · nữ Đài Loan'],
      ['zh-TW-HsiaoYuNeural', '曉雨 HsiaoYu · nữ Đài Loan'],
    ],
    'tw-m': [
      ['zh-TW-YunJheNeural', '雲哲 YunJhe · nam Đài Loan'],
    ],
    'hk-f': [
      ['zh-HK-HiuMaanNeural', '曉曼 HiuMaan · nữ Hồng Kông (Quảng Đông)'],
      ['zh-HK-HiuGaaiNeural', '曉佳 HiuGaai · nữ Hồng Kông (Quảng Đông)'],
    ],
    'hk-m': [
      ['zh-HK-WanLungNeural', '雲龍 WanLung · nam Hồng Kông (Quảng Đông)'],
    ],
    'en-f': [
      ['en-US-JennyNeural', 'Jenny · nữ Mỹ'],
      ['en-US-AriaNeural', 'Aria · nữ Mỹ'],
      ['en-GB-SoniaNeural', 'Sonia · nữ Anh'],
      ['en-IN-NeerjaNeural', 'Neerja · nữ Ấn Độ'],
    ],
    'en-m': [
      ['en-US-GuyNeural', 'Guy · nam Mỹ'],
      ['en-US-AndrewNeural', 'Andrew · nam Mỹ'],
      ['en-GB-RyanNeural', 'Ryan · nam Anh'],
      ['en-IN-PrabhatNeural', 'Prabhat · nam Ấn Độ'],
    ],
  };

  static const regions = ['southeastasia', 'eastasia', 'japaneast', 'eastus', 'westus2', 'westeurope'];

  /// Giọng mặc định theo độ tuổi khi người dùng chưa chọn tay.
  static String pick(String key, String age, Map<String, String> chosen) {
    final c = chosen[key];
    if (c != null && c.isNotEmpty) return c;
    final list = voices[key] ?? voices['cn-f']!;
    String byName(String part) => list.firstWhere((v) => v[0].contains(part), orElse: () => list.first)[0];
    switch (key) {
      case 'cn-f':
        return {'child': byName('Xiaoshuang'), 'adult': byName('Xiaohan'), 'old': byName('Xiaorui')}[age] ?? byName('Xiaoxiao');
      case 'cn-m':
        return {'child': byName('Yunxia'), 'adult': byName('Yunjian'), 'old': byName('Yunze')}[age] ?? byName('Yunxi');
      default:
        return list.first[0];
    }
  }

  static String _esc(String t) =>
      t.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');

  static String _pct(double f) {
    final p = ((f - 1) * 100).round();
    return '${p >= 0 ? '+' : ''}$p%';
  }

  /// Tạo (hoặc lấy từ bộ nhớ đệm) file mp3.
  static Future<File> synth(String text, {required String key, required String region, required String voice, double rate = 1, double pitch = 1}) async {
    final lang = voice.split('-').take(2).join('-');
    final id = sha1.convert(utf8.encode('$voice|${rate.toStringAsFixed(2)}|${pitch.toStringAsFixed(2)}|$text')).toString();
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/azure_tts');
    if (!await dir.exists()) await dir.create(recursive: true);
    final f = File('${dir.path}/$id.mp3');
    if (await f.exists() && await f.length() > 0) return f;
    final ssml = "<speak version='1.0' xml:lang='$lang'><voice name='$voice'>"
        "<prosody rate='${_pct(rate)}' pitch='${_pct(pitch)}'>${_esc(text)}</prosody></voice></speak>";
    final r = await http
        .post(Uri.parse('https://$region.tts.speech.microsoft.com/cognitiveservices/v1'),
            headers: {
              'Ocp-Apim-Subscription-Key': key.trim(),
              'Content-Type': 'application/ssml+xml',
              'X-Microsoft-OutputFormat': 'audio-24khz-48kbitrate-mono-mp3',
              'User-Agent': 'hoc-trung-anh',
            },
            body: utf8.encode(ssml))
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw Exception('Azure TTS lỗi ${r.statusCode}${r.statusCode == 401 ? ' (sai key hoặc sai vùng)' : ''}');
    await f.writeAsBytes(r.bodyBytes);
    return f;
  }

  /// Kiểm tra key: lấy danh sách giọng tiếng Trung có trong vùng.
  static Future<int> test(String key, String region) async {
    final r = await http.get(Uri.parse('https://$region.tts.speech.microsoft.com/cognitiveservices/voices/list'),
        headers: {'Ocp-Apim-Subscription-Key': key.trim()}).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('Key không đúng hoặc sai vùng (${r.statusCode})');
    final list = jsonDecode(utf8.decode(r.bodyBytes)) as List;
    return list.where((v) => '${v['Locale']}'.startsWith('zh-')).length;
  }
}
