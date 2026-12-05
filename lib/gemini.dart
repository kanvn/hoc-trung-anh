import 'dart:convert';
import 'package:http/http.dart' as http;

class GeminiError implements Exception {
  final String message;
  GeminiError(this.message);
  @override
  String toString() => message;
}

/// Gọi Gemini API qua REST (generateContent).
class Gemini {
  static const _base = 'https://generativelanguage.googleapis.com/v1beta';

  /// Các model gợi ý sẵn; nút "Kiểm tra" trong Cài đặt sẽ lấy danh sách thật từ Google.
  static const defaultModels = [
    'gemini-2.5-flash',
    'gemini-2.5-flash-lite',
    'gemini-3.5-flash',
    'gemini-3.5-flash-lite',
  ];

  final String apiKey;
  final String model;
  Gemini(this.apiKey, this.model);

  /// contents: [{'role':'user'|'model','parts':[{'text':...}]}]
  Future<String> generate({
    String? system,
    required List<Map<String, dynamic>> contents,
    bool json = false,
    double temperature = 0.8,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw GeminiError('Chưa có Gemini API key. Vào Cài đặt để nhập key.');
    }
    final uri = Uri.parse('$_base/models/$model:generateContent');
    final body = <String, dynamic>{
      'contents': contents,
      if (system != null)
        'systemInstruction': {
          'parts': [
            {'text': system}
          ]
        },
      'generationConfig': {
        'temperature': temperature,
        if (json) 'responseMimeType': 'application/json',
      },
    };
    http.Response r;
    try {
      r = await http
          .post(uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey.trim(),
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 180));
    } catch (e) {
      throw GeminiError('Không kết nối được Gemini: $e');
    }
    final text = utf8.decode(r.bodyBytes);
    if (r.statusCode != 200) {
      String msg = text;
      try {
        msg = jsonDecode(text)['error']['message'] as String;
      } catch (_) {}
      throw GeminiError('Gemini lỗi ${r.statusCode}: $msg');
    }
    final data = jsonDecode(text) as Map<String, dynamic>;
    final cands = data['candidates'] as List?;
    if (cands == null || cands.isEmpty) {
      throw GeminiError('Gemini không trả lời (có thể bị chặn nội dung).');
    }
    final parts = (cands.first['content']?['parts'] as List?) ?? [];
    final out = StringBuffer();
    for (final p in parts) {
      if (p is Map && p['thought'] == true) continue;
      if (p is Map && p['text'] != null) out.write(p['text']);
    }
    return out.toString().trim();
  }

  /// Gửi 1 câu hỏi, nhận về JSON đã parse.
  Future<dynamic> askJson(String prompt, {String? system, double temperature = 0.7}) async {
    final t = await generate(
      system: system,
      json: true,
      temperature: temperature,
      contents: [
        {
          'role': 'user',
          'parts': [
            {'text': prompt}
          ]
        }
      ],
    );
    return parseJson(t);
  }

  /// Gửi nhiều phần (ảnh, video YouTube, chữ), nhận về JSON.
  /// Ảnh: {'inlineData': {'mimeType': 'image/jpeg', 'data': base64}}
  /// YouTube: {'fileData': {'fileUri': 'https://www.youtube.com/watch?v=...'}}
  Future<dynamic> askJsonParts(List<Map<String, dynamic>> parts, {double temperature = 0.4}) async {
    final t = await generate(
      json: true,
      temperature: temperature,
      contents: [
        {'role': 'user', 'parts': parts}
      ],
    );
    return parseJson(t);
  }

  static dynamic parseJson(String t) {
    var s = t.trim();
    if (s.startsWith('```')) {
      s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*'), '');
      if (s.endsWith('```')) s = s.substring(0, s.length - 3);
    }
    try {
      return jsonDecode(s.trim());
    } catch (_) {
      throw GeminiError('Gemini trả về dữ liệu không đúng định dạng, thử lại.');
    }
  }

  /// Lấy danh sách model hỗ trợ generateContent (dùng để kiểm tra key).
  static Future<List<String>> listModels(String apiKey) async {
    final r = await http.get(Uri.parse('$_base/models?pageSize=200'),
        headers: {'x-goog-api-key': apiKey.trim()}).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) {
      String msg = r.body;
      try {
        msg = jsonDecode(r.body)['error']['message'] as String;
      } catch (_) {}
      throw GeminiError('Key không hợp lệ (${r.statusCode}): $msg');
    }
    final models = (jsonDecode(r.body)['models'] as List?) ?? [];
    final out = <String>[];
    for (final m in models) {
      final methods = (m['supportedGenerationMethods'] as List?)?.cast<String>() ?? [];
      final name = (m['name'] as String).replaceFirst('models/', '');
      if (methods.contains('generateContent') &&
          name.startsWith('gemini') &&
          !name.contains('tts') &&
          !name.contains('image') &&
          !name.contains('embedding')) {
        out.add(name);
      }
    }
    return out;
  }
}
