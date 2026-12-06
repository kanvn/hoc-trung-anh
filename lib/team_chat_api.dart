import 'dart:convert';
import 'package:http/http.dart' as http;
import 'gemini.dart';

/// Gọi máy chủ chat (Apps Script của chủ). Apps Script trả 302 cho POST → tự đi theo link.
class TeamChatApi {
  final String url, code;
  TeamChatApi(this.url, this.code);

  Future<Map<String, dynamic>> call(String action, [Map<String, dynamic> data = const {}]) async {
    final c = http.Client();
    try {
      final req = http.Request('POST', Uri.parse(url.trim()))
        ..followRedirects = false
        ..headers['Content-Type'] = 'text/plain;charset=utf-8'
        ..body = jsonEncode({'action': action, 'code': code.trim(), ...data});
      var res = await http.Response.fromStream(await c.send(req).timeout(const Duration(seconds: 40)));
      if (res.statusCode == 302 || res.statusCode == 303 || res.statusCode == 301) {
        final loc = res.headers['location'];
        if (loc == null) throw GeminiError('Máy chủ chat trả về sai');
        res = await c.get(Uri.parse(loc)).timeout(const Duration(seconds: 40));
      }
      final text = utf8.decode(res.bodyBytes);
      if (res.statusCode != 200) throw GeminiError('Máy chủ chat lỗi ${res.statusCode}');
      dynamic j;
      try {
        j = jsonDecode(text);
      } catch (_) {
        throw GeminiError('Link máy chủ không đúng (cần link Ứng dụng web …/exec, quyền "Bất kỳ ai").');
      }
      if (j is! Map || j['ok'] != true) throw GeminiError('${j is Map ? j['error'] : 'Lỗi máy chủ chat'}');
      return Map<String, dynamic>.from(j);
    } finally {
      c.close();
    }
  }
}
