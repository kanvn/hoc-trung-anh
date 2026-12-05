import 'package:flutter/material.dart';
import '../data.dart';
import '../gemini.dart';
import '../widgets.dart';
import 'notebook.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = Store.i;
  late final _key = TextEditingController(text: s.apiKey);
  late final _en = TextEditingController(text: s.enLevel);
  bool _checking = false;
  bool _hide = true;
  String? _status;
  bool _ok = false;

  List<String> get _models {
    final set = <String>{...s.extraModels, ...Gemini.defaultModels, s.model};
    return set.toList()..sort();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _status = null;
    });
    try {
      final list = await Gemini.listModels(_key.text);
      s.apiKey = _key.text.trim();
      s.extraModels = list;
      if (!list.contains(s.model) && list.isNotEmpty) {
        s.model = list.firstWhere((m) => m.contains('flash') && !m.contains('lite'), orElse: () => list.first);
      }
      await s.saveSettings();
      _ok = true;
      _status = 'Kết nối OK · ${list.length} model dùng được';
    } catch (e) {
      _ok = false;
      _status = '$e';
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  void dispose() {
    s.apiKey = _key.text.trim();
    s.enLevel = _en.text.trim().isEmpty ? s.enLevel : _en.text.trim();
    s.saveSettings(notify: false).then((_) => Future.microtask(s.refresh));
    _key.dispose();
    _en.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Cài đặt', showBack: true),
          const SizedBox(height: 16),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                SIcon(Ico.key, color: C.blue, size: 20),
                SizedBox(width: 8),
                Text('Gemini API', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 10),
              const Text('API key (lấy miễn phí tại aistudio.google.com/apikey)', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _key,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      hintText: 'AIza…',
                      suffixIcon: IconButton(
                        tooltip: _hide ? 'Hiện key' : 'Ẩn key',
                        onPressed: () => setState(() => _hide = !_hide),
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.ink),
                  onPressed: _checking ? null : _check,
                  child: _checking
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Kiểm tra'),
                ),
              ]),
              if (_status != null) ...[
                const SizedBox(height: 8),
                Text(_status!, style: TextStyle(fontSize: 12, color: _ok ? C.green : C.red)),
              ],
              const SizedBox(height: 12),
              const Text('Model', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: s.model,
                isExpanded: true,
                items: [for (final m in _models) DropdownMenuItem(value: m, child: Text(m))],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => s.model = v);
                  s.saveSettings();
                },
              ),
              const SizedBox(height: 6),
              const Text('Gợi ý: model "flash" nhanh và rẻ, đủ cho chat & chấm câu.', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const SIcon(Ico.spark, color: C.red, size: 20),
                title: const Text('AI soạn bài mới mỗi ngày', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Tự soạn khi mở app lần đầu trong ngày', style: TextStyle(fontSize: 12)),
                value: s.dailyLesson,
                onChanged: (v) {
                  setState(() => s.dailyLesson = v);
                  s.saveSettings();
                },
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const SIcon(Ico.note, color: Color(0xFF7A4E12), size: 20),
                title: const Text('Sổ tay Markdown (.md)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Xem & xuất sang Drive, Zalo, email…', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotebookScreen())),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  const Expanded(child: Text('Trình độ tiếng Trung', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                  DropdownButton<String>(
                    value: s.hskLevel,
                    items: [for (var i = 1; i <= 6; i++) DropdownMenuItem(value: 'HSK $i', child: Text('HSK $i'))],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => s.hskLevel = v);
                      s.saveSettings();
                    },
                  ),
                ]),
              ),
              const Divider(height: 1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hiện pinyin', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Tắt để luyện đọc chữ Hán không nhìn pinyin', style: TextStyle(fontSize: 12)),
                value: s.showPinyin,
                onChanged: (v) {
                  setState(() => s.showPinyin = v);
                  s.saveSettings();
                },
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ngày thi (HSK / IELTS)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(s.examDate.isEmpty ? 'Chưa đặt — trang chủ sẽ đếm ngược' : s.examDate, style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.event),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    firstDate: now,
                    lastDate: now.add(const Duration(days: 730)),
                    initialDate: DateTime.tryParse(s.examDate) ?? now.add(const Duration(days: 90)),
                  );
                  if (d == null) return;
                  setState(() => s.examDate = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                  s.saveSettings();
                },
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Expanded(child: Text('Mục tiêu: ${s.dailyGoal} lượt / ngày', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                  SizedBox(
                    width: 150,
                    child: Slider(
                      value: s.dailyGoal.toDouble(),
                      min: 10,
                      max: 100,
                      divisions: 9,
                      label: '${s.dailyGoal}',
                      onChanged: (v) => setState(() => s.dailyGoal = v.round()),
                      onChangeEnd: (_) => s.saveSettings(),
                    ),
                  ),
                ]),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: TextField(
                  controller: _en,
                  decoration: const InputDecoration(labelText: 'Trình độ / mục tiêu tiếng Anh (vd: IELTS 6.5)'),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF8EC), border: Border.all(color: const Color(0xFFF1D9A8)), borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'Key chỉ lưu trên máy này. Bản dùng cá nhân như vậy là được. Nếu phát hành lên Google Play / App Store, nên gọi Gemini qua Firebase AI Logic để không lộ key.',
              style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5A3A00)),
            ),
          ),
        ]),
      ),
    );
  }
}
