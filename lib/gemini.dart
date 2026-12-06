import 'dart:convert';
import 'package:http/http.dart' as http;

class GeminiError implements Exception {
  final String message;
  GeminiError(this.message);
  @override
  String toString() => message;
}

/// Nhà cung cấp AI. Gemini dùng API riêng; ChatGPT, DeepSeek, Qwen dùng chuẩn OpenAI (chat/completions).
class AiProvider {
  final String id, name, keyHint, keyUrl, baseUrl;
  final List<String> models;
  const AiProvider(this.id, this.name, this.keyHint, this.keyUrl, this.baseUrl, this.models);
  bool get isGemini => id == 'gemini';
  bool get isClaude => id == 'claude';
  bool get isCustom => id == 'custom';
}

const aiProviders = <AiProvider>[
  AiProvider('gemini', 'Google Gemini', 'AIza…', 'aistudio.google.com/apikey',
      'https://generativelanguage.googleapis.com/v1beta',
      ['gemini-2.5-flash', 'gemini-2.5-flash-lite', 'gemini-3.5-flash', 'gemini-3.5-flash-lite']),
  AiProvider('openai', 'ChatGPT (OpenAI)', 'sk-…', 'platform.openai.com/api-keys', 'https://api.openai.com/v1',
      ['gpt-4o-mini', 'gpt-4.1-mini', 'gpt-4o', 'gpt-5-mini']),
  AiProvider('deepseek', 'DeepSeek', 'sk-…', 'platform.deepseek.com/api_keys', 'https://api.deepseek.com/v1',
      ['deepseek-chat', 'deepseek-reasoner']),
  AiProvider('qwen', 'Qwen (Alibaba)', 'sk-…', 'modelstudio.console.alibabacloud.com',
      'https://dashscope-intl.aliyuncs.com/compatible-mode/v1', ['qwen-plus', 'qwen-turbo', 'qwen-max']),
  AiProvider('claude', 'Claude (Anthropic)', 'sk-ant-…', 'console.anthropic.com/settings/keys', 'https://api.anthropic.com/v1',
      ['claude-haiku-5-5', 'claude-sonnet-5-5', 'claude-opus-5-5']),
  AiProvider('groq', 'Groq', 'gsk_…', 'console.groq.com/keys', 'https://api.groq.com/openai/v1',
      ['llama-3.3-70b-versatile', 'qwen/qwen3-32b']),
  AiProvider('openrouter', 'OpenRouter', 'sk-or-…', 'openrouter.ai/keys', 'https://openrouter.ai/api/v1',
      ['google/gemini-2.5-flash', 'deepseek/deepseek-chat', 'openai/gpt-4o-mini']),
  AiProvider('custom', 'Tuỳ chỉnh (API kiểu OpenAI)', 'key…', '', '', ['model-cua-ban']),
];

AiProvider providerById(String id) => aiProviders.firstWhere((p) => p.id == id, orElse: () => aiProviders.first);

/// Gọi AI (giữ tên "Gemini" cho các màn hình cũ), tự chọn đúng API theo nhà cung cấp.
class Gemini {
  static const _base = 'https://generativelanguage.googleapis.com/v1beta';

  /// Các model Gemini gợi ý sẵn (giữ cho tương thích).
  static List<String> get defaultModels => aiProviders.first.models;

  final String apiKey;
  final String model;
  final AiProvider provider;
  final String baseOverride; // địa chỉ API cho nhà cung cấp "Tuỳ chỉnh"
  Gemini(this.apiKey, this.model, [AiProvider? provider, this.baseOverride = '']) : provider = provider ?? aiProviders.first;
  String get _baseUrl => (baseOverride.trim().isNotEmpty ? baseOverride.trim() : provider.baseUrl).replaceAll(RegExp(r'/+$'), '');

  /// contents: [{'role':'user'|'model','parts':[{'text':...}]}] (định dạng Gemini; tự đổi sang OpenAI khi cần)
  Future<String> generate({
    String? system,
    required List<Map<String, dynamic>> contents,
    bool json = false,
    double temperature = 0.8,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw GeminiError('Chưa có API key ${provider.name}. Vào Cài đặt để nhập key.');
    }
    if (provider.isCustom && _baseUrl.isEmpty) throw GeminiError('Chưa nhập địa chỉ API cho "Tuỳ chỉnh". Vào Cài đặt để nhập.');
    if (provider.isGemini) return _gemini(system, contents, json, temperature);
    if (provider.isClaude) return _anthropic(system, contents, json, temperature);
    return _openai(system, contents, json, temperature);
  }

  /// Cấu hình suy nghĩ để trả lời nhanh (bản pro không tắt hẳn được).
  Map<String, dynamic>? get _thinking {
    final m = model.toLowerCase();
    if (m.startsWith('gemini-3')) return {'thinkingLevel': m.contains('pro') ? 'low' : 'minimal'};
    if (m.contains('2.5') && !m.contains('pro')) return {'thinkingBudget': 0};
    if (m.contains('2.5') && m.contains('pro')) return {'thinkingBudget': 128};
    return null;
  }

  Future<String> _gemini(String? system, List<Map<String, dynamic>> contents, bool json, double temperature) async {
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
        // Trả lời nhanh: tắt / giảm "suy nghĩ" (model 2.5 và 3.x mặc định suy nghĩ lâu)
        if (_thinking != null) 'thinkingConfig': _thinking,
      },
    };
    Future<http.Response> send() => http
        .post(uri, headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey.trim()}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 120));
    http.Response r;
    try {
      r = await send();
      // model không nhận cấu hình suy nghĩ → gửi lại không có
      if (r.statusCode == 400 && utf8.decode(r.bodyBytes).toLowerCase().contains('think')) {
        (body['generationConfig'] as Map).remove('thinkingConfig');
        r = await send();
      }
    } catch (e) {
      throw GeminiError('Không kết nối được Gemini: $e');
    }
    final text = utf8.decode(r.bodyBytes);
    if (r.statusCode != 200) throw GeminiError('Gemini lỗi ${r.statusCode}: ${_errMsg(text)}');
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

  /// Đổi tin nhắn kiểu Gemini sang kiểu OpenAI.
  List<Map<String, dynamic>> _toOpenAi(String? system, List<Map<String, dynamic>> contents) {
    final msgs = <Map<String, dynamic>>[
      if (system != null) {'role': 'system', 'content': system},
    ];
    for (final c in contents) {
      final role = c['role'] == 'model' ? 'assistant' : 'user';
      final parts = (c['parts'] as List?) ?? [];
      final hasImage = parts.any((p) => p is Map && p['inlineData'] != null);
      if (parts.any((p) => p is Map && p['fileData'] != null)) {
        throw GeminiError('Chỉ Gemini xem được video YouTube. Vào Cài đặt chọn Google Gemini để dùng tính năng này.');
      }
      if (!hasImage) {
        msgs.add({
          'role': role,
          'content': [for (final p in parts) if (p is Map && p['text'] != null) p['text']].join('\n'),
        });
      } else {
        msgs.add({
          'role': role,
          'content': [
            for (final p in parts)
              if (p is Map && p['text'] != null)
                {'type': 'text', 'text': p['text']}
              else if (p is Map && p['inlineData'] != null)
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:${p['inlineData']['mimeType']};base64,${p['inlineData']['data']}'}
                }
          ],
        });
      }
    }
    return msgs;
  }

  Future<String> _openai(String? system, List<Map<String, dynamic>> contents, bool json, double temperature) async {
    final msgs = _toOpenAi(system, contents);
    // response_format json_object yêu cầu có chữ "JSON" trong tin nhắn.
    if (json && !msgs.any((m) => '${m['content']}'.toLowerCase().contains('json'))) {
      msgs.insert(0, {'role': 'system', 'content': 'Always reply with valid JSON only.'});
    }
    Future<http.Response> send(bool withTemp) {
      final body = <String, dynamic>{
        'model': model,
        'messages': msgs,
        if (withTemp) 'temperature': temperature,
        if (json) 'response_format': {'type': 'json_object'},
      };
      return http
          .post(Uri.parse('$_baseUrl/chat/completions'),
              headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${apiKey.trim()}'},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 180));
    }

    http.Response r;
    try {
      r = await send(true);
      // Một số model (vd. gpt-5, o-series) không nhận temperature tuỳ chỉnh → gửi lại không có temperature.
      if (r.statusCode == 400 && utf8.decode(r.bodyBytes).contains('temperature')) r = await send(false);
    } catch (e) {
      throw GeminiError('Không kết nối được ${provider.name}: $e');
    }
    final text = utf8.decode(r.bodyBytes);
    if (r.statusCode != 200) throw GeminiError('${provider.name} lỗi ${r.statusCode}: ${_errMsg(text)}');
    final data = jsonDecode(text) as Map<String, dynamic>;
    final choices = data['choices'] as List?;
    if (choices == null || choices.isEmpty) throw GeminiError('${provider.name} không trả lời.');
    final content = choices.first['message']?['content'];
    var out = content is String ? content : '';
    // Bỏ phần suy nghĩ <think>…</think> nếu model trả kèm.
    out = out.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    return out.trim();
  }

  Future<String> _anthropic(String? system, List<Map<String, dynamic>> contents, bool json, double temperature) async {
    final msgs = <Map<String, dynamic>>[];
    for (final c in contents) {
      final parts = (c['parts'] as List).cast<Map<String, dynamic>>();
      if (parts.any((x) => x.containsKey('fileData'))) {
        throw GeminiError('Video YouTube chỉ chạy với Google Gemini. Vào Cài đặt chọn Gemini.');
      }
      final role = c['role'] == 'model' ? 'assistant' : 'user';
      final content = [
        for (final x in parts)
          if (x.containsKey('inlineData'))
            {
              'type': 'image',
              'source': {'type': 'base64', 'media_type': x['inlineData']['mimeType'], 'data': x['inlineData']['data']}
            }
          else if (x.containsKey('text'))
            {'type': 'text', 'text': '${x['text']}'}
      ];
      // Claude yêu cầu user/assistant xen kẽ → gộp lượt liền nhau cùng vai.
      if (msgs.isNotEmpty && msgs.last['role'] == role) {
        (msgs.last['content'] as List).addAll(content);
      } else {
        msgs.add({'role': role, 'content': content});
      }
    }
    final sys = [if (system != null) system, if (json) 'Chỉ trả về JSON hợp lệ, không thêm chữ nào khác.'].join('\n');
    http.Response r;
    try {
      r = await http
          .post(Uri.parse('$_baseUrl/messages'),
              headers: {'Content-Type': 'application/json', 'x-api-key': apiKey.trim(), 'anthropic-version': '2023-06-01'},
              body: jsonEncode({
                'model': model,
                'max_tokens': 8192,
                if (sys.isNotEmpty) 'system': sys,
                'messages': msgs,
                'temperature': temperature.clamp(0.0, 1.0),
              }))
          .timeout(const Duration(seconds: 180));
    } catch (e) {
      throw GeminiError('Không kết nối được ${provider.name}: $e');
    }
    final text = utf8.decode(r.bodyBytes);
    if (r.statusCode != 200) throw GeminiError('${provider.name} lỗi ${r.statusCode}: ${_errMsg(text)}');
    final out = StringBuffer();
    for (final b in (jsonDecode(text)['content'] as List?) ?? []) {
      if (b is Map && b['type'] == 'text') out.write(b['text']);
    }
    return out.toString().trim();
  }

  static String _errMsg(String text) {
    try {
      final e = jsonDecode(text)['error'];
      if (e is Map && e['message'] != null) return '${e['message']}';
      if (e is String) return e;
    } catch (_) {}
    return text.length > 300 ? text.substring(0, 300) : text;
  }

  /// Bộ nhớ đệm lâu dài (Store gắn vào khi mở app): hỏi đúng câu cũ thì lấy kết quả trên máy, không gọi AI.
  static Future<dynamic> Function(String key)? cacheRead;
  static Future<void> Function(String key, dynamic value)? cacheWrite;

  static String _cacheKey(String prompt, String? system, List<Map<String, dynamic>>? parts) {
    final b = StringBuffer('$system|$prompt');
    for (final p in parts ?? const []) {
      if (p['text'] != null) b.write('|t:${p['text']}');
      if (p['fileData'] != null) b.write('|f:${p['fileData']['fileUri']}');
      if (p['inlineData'] != null) {
        final d = '${p['inlineData']['data']}';
        b.write('|i:${d.length}:${d.hashCode}:${d.substring(0, d.length < 64 ? d.length : 64)}');
      }
    }
    return b.toString();
  }

  /// Gửi 1 câu hỏi, nhận về JSON đã parse.
  Future<dynamic> askJson(String prompt, {String? system, double temperature = 0.7, bool cache = false}) async {
    final key = cache ? _cacheKey(prompt, system, null) : '';
    if (cache && cacheRead != null) {
      final hit = await cacheRead!(key);
      if (hit != null) return hit;
    }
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
    final out = parseJson(t);
    if (cache && cacheWrite != null) await cacheWrite!(key, out);
    return out;
  }

  /// Gửi nhiều phần (ảnh, video YouTube, chữ), nhận về JSON.
  /// Ảnh: {'inlineData': {'mimeType': 'image/jpeg', 'data': base64}}
  /// YouTube: {'fileData': {'fileUri': 'https://www.youtube.com/watch?v=...'}} (chỉ Gemini)
  Future<dynamic> askJsonParts(List<Map<String, dynamic>> parts, {double temperature = 0.4, bool cache = false}) async {
    final key = cache ? _cacheKey('', null, parts) : '';
    if (cache && cacheRead != null) {
      final hit = await cacheRead!(key);
      if (hit != null) return hit;
    }
    final t = await generate(
      json: true,
      temperature: temperature,
      contents: [
        {'role': 'user', 'parts': parts}
      ],
    );
    final out = parseJson(t);
    if (cache && cacheWrite != null) await cacheWrite!(key, out);
    return out;
  }

  static dynamic parseJson(String t) {
    var s = t.trim();
    if (s.startsWith('```')) {
      s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*'), '');
      if (s.endsWith('```')) s = s.substring(0, s.length - 3);
    }
    dynamic j;
    try {
      j = jsonDecode(s.trim());
    } catch (_) {
      // một số AI thêm lời dẫn quanh JSON → cắt lấy phần JSON
      final a = s.indexOf(RegExp(r'[\[{]'));
      final b = s.lastIndexOf(RegExp(r'[\]}]'));
      try {
        if (a < 0 || b <= a) throw const FormatException();
        j = jsonDecode(s.substring(a, b + 1));
      } catch (_) {
        throw GeminiError('AI trả về dữ liệu không đúng định dạng, thử lại.');
      }
    }
    return j;
  }

  /// Nếu cần mảng mà AI trả object chứa đúng 1 mảng → lấy mảng đó.
  static List asList(dynamic j) {
    if (j is List) return j;
    if (j is Map) {
      for (final v in j.values) {
        if (v is List) return v;
      }
    }
    throw GeminiError('AI trả về dữ liệu không đúng định dạng, thử lại.');
  }

  /// Lấy danh sách model (dùng để kiểm tra key).
  static Future<List<String>> listModels(String apiKey, [AiProvider? provider, String baseOverride = '']) async {
    final p = provider ?? aiProviders.first;
    final base = (baseOverride.trim().isNotEmpty ? baseOverride.trim() : p.baseUrl).replaceAll(RegExp(r'/+$'), '');
    if (p.isClaude) {
      final r = await http.get(Uri.parse('$base/models'), headers: {'x-api-key': apiKey.trim(), 'anthropic-version': '2023-06-01'}).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw GeminiError('Key không hợp lệ (${r.statusCode}): ${_errMsg(r.body)}');
      return [for (final m in (jsonDecode(r.body)['data'] as List? ?? [])) '${m['id']}'];
    }
    if (!p.isGemini) return _listOpenAi(apiKey, p, base);
    final r = await http.get(Uri.parse('$_base/models?pageSize=200'),
        headers: {'x-goog-api-key': apiKey.trim()}).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw GeminiError('Key không hợp lệ (${r.statusCode}): ${_errMsg(r.body)}');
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

  static Future<List<String>> _listOpenAi(String apiKey, AiProvider p, String base) async {
    final r = await http.get(Uri.parse('$base/models'),
        headers: {'Authorization': 'Bearer ${apiKey.trim()}'}).timeout(const Duration(seconds: 30));
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw GeminiError('Key không hợp lệ (${r.statusCode}): ${_errMsg(utf8.decode(r.bodyBytes))}');
    }
    if (r.statusCode != 200) {
      // Máy chủ không có danh sách model → thử gọi thật 1 câu ngắn.
      await Gemini(apiKey, p.models.first, p, base).generate(contents: [
        {
          'role': 'user',
          'parts': [
            {'text': 'Say OK'}
          ]
        }
      ]);
      return p.models;
    }
    final data = (jsonDecode(utf8.decode(r.bodyBytes))['data'] as List?) ?? [];
    final out = <String>[];
    for (final m in data) {
      final id = '${m['id']}';
      final bad = ['embed', 'tts', 'whisper', 'dall-e', 'image', 'audio', 'realtime', 'moderation', 'transcribe', 'search', 'vl-ocr'];
      if (bad.any(id.contains)) continue;
      if (p.id == 'openai' && !(id.startsWith('gpt') || id.startsWith('o'))) continue;
      out.add(id);
    }
    return out.isEmpty ? p.models : out;
  }
}
