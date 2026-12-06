import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../data.dart';
import '../gemini.dart';
import '../widgets.dart';
import 'notebook.dart';
import 'voice_settings.dart';
import 'characters.dart';
import 'data_storage.dart';
import '../app_lock.dart';
import 'local_voice_panel.dart';
import '../ai_voice.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = Store.i;
  late final _key = TextEditingController(text: s.apiKey);
  late final _en = TextEditingController(text: s.enLevel);
  late final _base = TextEditingController(text: s.customBaseUrl);
  late final _customModel = TextEditingController();
  late final _tutor = TextEditingController(text: s.tutorName);
  bool _checking = false;
  bool _hide = true;
  String? _status;
  bool _ok = false;

  List<String> get _models {
    final set = <String>{...s.extraModels, ...s.aiProvider.models, s.model};
    return set.toList()..sort();
  }

  void _switchProvider(String id) {
    s.apiKey = _key.text.trim();
    setState(() {
      s.provider = id;
      _key.text = s.apiKey;
      _status = null;
    });
    s.saveSettings();
  }

  // ----- Giọng máy -----
  List<Map<String, String>> _devVoices = [];
  String _vkey = Store.i.voice.key; // khoá giọng thực dùng (thiếu Đài Loan → đại lục)
  Future<void> _loadVoices() async {
    final e = await Speaker.effective(s.voice);
    final l = await Speaker.voicesFor(e.locale);
    if (mounted) {
      setState(() {
        _devVoices = l;
        _vkey = e.key;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _loadVoices();
  }

  /// Hỏi mật khẩu hiện tại (khi đổi / tắt khoá).
  Future<bool> _askCurrent() async {
    final c = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mật khẩu hiện tại'),
        content: TextField(controller: c, obscureText: true, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
        ],
      ),
    );
    if (pw == null) return false;
    final ok = await AppLockStore.check(pw);
    if (!ok && mounted) toast(context, AppLockStore.wait > Duration.zero ? 'Sai nhiều lần, thử lại sau ${AppLockStore.wait.inSeconds} giây' : 'Sai mật khẩu');
    return ok;
  }

  Future<void> _setPassword() async {
    if (AppLockStore.enabled && !await _askCurrent()) return;
    final a = TextEditingController(), b = TextEditingController();
    String? err;
    if (!mounted) return;
    final pw = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Đặt mật khẩu mới'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: a, obscureText: true, autofocus: true, decoration: const InputDecoration(labelText: 'Mật khẩu (≥ 6 ký tự)')),
            const SizedBox(height: 8),
            TextField(controller: b, obscureText: true, decoration: const InputDecoration(labelText: 'Nhập lại')),
            if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: C.red, fontSize: 12))),
            const SizedBox(height: 8),
            const Text('Nên trộn chữ + số. Quên mật khẩu thì phải xoá dữ liệu app.', style: TextStyle(fontSize: 12, color: C.muted)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
            FilledButton(
              onPressed: () {
                if (a.text.length < 6) {
                  setSt(() => err = 'Mật khẩu phải từ 6 ký tự');
                } else if (a.text != b.text) {
                  setSt(() => err = 'Hai lần nhập không giống nhau');
                } else {
                  Navigator.pop(ctx, a.text);
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (pw == null) return;
    await AppLockStore.setPassword(pw);
    if (mounted) {
      setState(() {});
      toast(context, 'Đã bật khoá mật khẩu');
    }
  }

  Future<void> _backup() async {
    try {
      final f = await s.exportBackup();
      await Share.shareXFiles([XFile(f.path, mimeType: 'application/json')], text: 'Sao lưu Học Trung Anh');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _restore() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.any);
      final path = r?.files.single.path;
      if (path == null) return;
      await s.importBackup(await File(path).readAsString());
      _key.text = s.apiKey;
      if (mounted) {
        setState(() {});
        toast(context, 'Đã khôi phục: ${s.cards.length} thẻ, ${s.sentences.length} câu, ${s.reviewLog.length} lượt ôn');
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _status = null;
    });
    try {
      s.customBaseUrl = _base.text.trim();
      final list = await Gemini.listModels(_key.text, s.aiProvider, s.provider == 'custom' ? s.customBaseUrl : '');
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
    if (_tutor.text.trim().isNotEmpty) s.tutorName = _tutor.text.trim();
    s.customBaseUrl = _base.text.trim();
    s.saveSettings(notify: false).then((_) => Future.microtask(s.refresh));
    _key.dispose();
    _en.dispose();
    super.dispose();
  }

  Future<String?> _askName(String title, String init) {
    final c = TextEditingController(text: init);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Lưu')),
        ],
      ),
    );
  }

  Future<void> _afterSwitch() async {
    _en.text = s.enLevel;
    if (mounted) setState(() {});
  }

  Widget _accountsPanel() => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.people_outline, size: 20, color: C.red),
            SizedBox(width: 8),
            Text('Tài khoản học', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ]),
          for (final p in s.profiles)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: p['id']!,
              groupValue: s.pid,
              title: Text(p['name'] ?? ''),
              subtitle: p['id'] == s.pid
                  ? Text('Đang dùng · ${s.cards.length} thẻ · ${s.sentences.length} câu · chuỗi ${s.shownStreak} ngày', style: const TextStyle(fontSize: 12))
                  : null,
              secondary: p['id'] == s.pid
                  ? null
                  : IconButton(
                      tooltip: 'Xoá tài khoản',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Xoá tài khoản "${p['name']}"?'),
                            content: const Text('Toàn bộ tiến độ học của tài khoản này sẽ bị xoá vĩnh viễn, không khôi phục được.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Huỷ')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xoá vĩnh viễn')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await s.deleteProfile(p['id']!);
                          if (mounted) setState(() {});
                        }
                      },
                    ),
              onChanged: (v) async {
                if (v == null || v == s.pid) return;
                await s.switchProfile(v);
                await _afterSwitch();
                if (mounted) toast(context, 'Đã chuyển sang ${s.name}');
              },
            ),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () async {
                final n = await _askName('Tên người học mới', '');
                if (n == null) return;
                await s.addProfile(n);
                await _afterSwitch();
              },
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Thêm tài khoản'),
            ),
            TextButton(
              onPressed: () async {
                final n = await _askName('Đổi tên tài khoản', s.name);
                if (n == null || n.trim().isEmpty) return;
                await s.renameProfile(n);
                if (mounted) setState(() {});
              },
              child: const Text('Đổi tên'),
            ),
          ]),
          const Text('Mỗi tài khoản lưu riêng thẻ từ, kho câu, lịch sử ôn, lỗi sai, sổ tay và chuỗi ngày học. Key AI và giọng đọc dùng chung.',
              style: TextStyle(fontSize: 12, color: C.muted)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Cài đặt', showBack: true),
          const SizedBox(height: 16),
          _accountsPanel(),
          const SizedBox(height: 14),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.face_retouching_natural, size: 20, color: C.red),
                SizedBox(width: 8),
                Text('Tên gia sư AI', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _tutor,
                decoration: const InputDecoration(hintText: 'vd: A Lý, cô Mai, 李老师'),
                onSubmitted: (v) {
                  if (v.trim().isEmpty) return;
                  s.tutorName = v.trim();
                  s.saveSettings();
                },
              ),
              const SizedBox(height: 4),
              const Text('AI xưng tên này khi chat, sửa lỗi và trong nhóm chat.', style: TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46)),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CharactersScreen()));
                  if (mounted) setState(() => _tutor.text = s.tutorName);
                },
                icon: const Icon(Icons.face_retouching_natural, size: 18),
                label: const Text('Nhân vật AI: ảnh đại diện & giọng riêng'),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                SIcon(Ico.key, color: C.blue, size: 20),
                SizedBox(width: 8),
                Text('Mô hình AI & API key', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 10),
              const Text('Nhà cung cấp AI', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: s.provider,
                isExpanded: true,
                items: [
                  for (final p in aiProviders)
                    DropdownMenuItem(value: p.id, child: Text('${p.name}${(s.keys[p.id] ?? '').isNotEmpty ? '  ✓' : ''}')),
                ],
                onChanged: (v) {
                  if (v != null) _switchProvider(v);
                },
              ),
              const SizedBox(height: 10),
              if (s.provider == 'custom') ...[
                TextField(
                  controller: _base,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Địa chỉ API (vd: https://api.xxx.com/v1)'),
                  onChanged: (v) => s.customBaseUrl = v.trim(),
                ),
                const SizedBox(height: 10),
              ],
              Text('API key ${s.aiProvider.name}${s.aiProvider.keyUrl.isEmpty ? '' : ' (lấy tại ${s.aiProvider.keyUrl})'}', style: const TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _key,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      hintText: s.aiProvider.keyHint,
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
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _customModel,
                    decoration: const InputDecoration(hintText: 'Hoặc gõ tên model khác…', isDense: true),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final m = _customModel.text.trim();
                    if (m.isEmpty) return;
                    setState(() {
                      s.extraModels = {...s.extraModels, m}.toList();
                      s.model = m;
                      _customModel.clear();
                    });
                    s.saveSettings();
                  },
                  child: const Text('Dùng'),
                ),
              ]),
              const SizedBox(height: 6),
              Text(
                  s.aiProvider.isGemini
                      ? 'Gợi ý: model "flash" nhanh và rẻ, đủ cho chat & chấm câu.'
                      : 'Gợi ý: model "mini" / "chat" / "plus" rẻ và đủ dùng. Tính năng chép lời YouTube chỉ chạy với Gemini.',
                  style: const TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 6),
              const Text('Mỗi nhà cung cấp lưu key + model riêng; đổi qua lại không mất key.', style: TextStyle(fontSize: 12, color: C.muted)),
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.cloud_off_outlined, color: C.green),
                title: const Text('Chế độ không dùng AI', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'Bài hằng ngày lấy từ bộ HSK, chấm nói bằng so chữ máy nghe được, hội thoại theo kịch bản có sẵn, giọng máy + giọng AI đã tải. '
                    'Không tốn lượt, chạy cả khi mất mạng. (Chưa có key thì app tự chạy kiểu này.)',
                    style: TextStyle(fontSize: 12)),
                value: s.offlineMode,
                onChanged: (v) {
                  setState(() => s.offlineMode = v);
                  s.saveSettings();
                },
              ),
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tô màu pinyin theo thanh', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text.rich(TextSpan(style: TextStyle(fontSize: 12), children: [
                  TextSpan(text: 'mā ', style: TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.w700)),
                  TextSpan(text: 'má ', style: TextStyle(color: Color(0xFFE07A00), fontWeight: FontWeight.w700)),
                  TextSpan(text: 'mǎ ', style: TextStyle(color: Color(0xFF2E8B3D), fontWeight: FontWeight.w700)),
                  TextSpan(text: 'mà ', style: TextStyle(color: Color(0xFF1E5BD8), fontWeight: FontWeight.w700)),
                  TextSpan(text: 'ma — thanh 1 đỏ, 2 cam, 3 xanh lá, 4 xanh dương'),
                ])),
                value: s.toneColor,
                onChanged: (v) {
                  setState(() => s.toneColor = v);
                  s.saveSettings();
                },
              ),              const Divider(height: 1),
              const Padding(
                padding: EdgeInsets.only(top: 6, bottom: 4),
                child: Text('Nhận dạng giọng nói', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              Row(children: [
                SizedBox(
                  width: 150,
                  child: Text('Ngừng nói ${s.sttPause.toStringAsFixed(1)}s thì tự dừng', style: const TextStyle(fontSize: 13)),
                ),
                Expanded(
                  child: Slider(
                    value: s.sttPause,
                    min: 1.0,
                    max: 5.0,
                    divisions: 8,
                    onChanged: (v) => setState(() => s.sttPause = v),
                    onChangeEnd: (_) => s.saveSettings(),
                  ),
                ),
              ]),
              const Text('Lọc tiếng ồn', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Tắt')),
                  ButtonSegment(value: 1, label: Text('Vừa')),
                  ButtonSegment(value: 2, label: Text('Mạnh')),
                ],
                selected: {s.sttNoise},
                showSelectedIcon: false,
                onSelectionChanged: (v) {
                  setState(() => s.sttNoise = v.first);
                  s.saveSettings();
                },
              ),
              const SizedBox(height: 4),
              const Text('Vừa: bỏ tiếng đệm (嗯, 啊, uh…) và câu nghe không chắc. Mạnh: chỗ ồn (xưởng, quán), bỏ cả tiếng nói quá nhỏ ở xa. '
                  'Bộ nhận dạng của điện thoại tự lọc ồn sẵn; nói gần micro sẽ chính xác nhất.',
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const SIcon(Ico.cards, color: C.red, size: 20),
                title: const Text('Ôn tập mỗi khi mở app', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Có thẻ đến hạn thì mở thẳng màn hình ôn thẻ', style: TextStyle(fontSize: 12)),
                value: s.reviewOnOpen,
                onChanged: (v) {
                  setState(() => s.reviewOnOpen = v);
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
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                SIcon(Ico.speaker, color: C.red, size: 20),
                SizedBox(width: 8),
                Expanded(child: Text('Giọng đọc tiếng Trung', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              ]),
              const SizedBox(height: 4),
              Text(s.voice.label, style: const TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 10),
              const Text('Nguồn giọng', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: [
                  const ButtonSegment(value: 'device', label: Text('Máy')),
                  const ButtonSegment(value: 'local', label: Text('AI offline')),
                  if (s.voiceSource == 'gemini' || s.voiceSource == 'openai')
                    ButtonSegment(value: s.voiceSource, label: Text(s.voiceSource == 'gemini' ? 'Gemini' : 'ChatGPT')),
                ],
                selected: {s.voiceSource},
                showSelectedIcon: false,
                onSelectionChanged: (v) {
                  setState(() => s.voiceSource = v.first);
                  s.saveSettings();
                  if ((v.first == 'gemini' || v.first == 'openai') && (s.keys[v.first] ?? '').isEmpty) {
                    toast(context, 'Cần API key ${v.first == 'gemini' ? 'Google Gemini' : 'OpenAI'} ở mục Mô hình AI phía trên.');
                  }
                },
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.ink),
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const VoiceSettingsScreen()));
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Chỉnh giọng nâng cao: giọng AI, mẫu giọng, âm lượng…'),
              ),
              const SizedBox(height: 10),
              if (s.voiceRegion == 'hk')
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Hồng Kông: máy đọc chữ Hán bằng giọng Quảng Đông (khác tiếng Phổ thông). Pinyin và chấm phát âm vẫn theo Phổ thông.',
                      style: TextStyle(fontSize: 12, color: C.amber)),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Chữ phồn thể (繁體)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Hợp với Đài Loan, Hồng Kông · áp dụng cho nội dung AI tạo mới', style: TextStyle(fontSize: 12)),
                value: s.traditional,
                onChanged: (v) {
                  setState(() => s.traditional = v);
                  s.saveSettings();
                },
              ),
              VoiceChips(
                value: s.voice,
                onChanged: (v) {
                  setState(() {
                    if (v.region != s.voiceRegion && v.region != 'cn') s.traditional = true;
                    s.voiceRegion = v.region;
                    s.voiceGender = v.gender;
                    s.voiceAge = v.age;
                  });
                  s.saveSettings();
                  _loadVoices();
                },
              ),
              const SizedBox(height: 8),
              Row(children: [
                Text('Tốc độ ×${s.voiceSpeed.toStringAsFixed(1)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Expanded(
                  child: Slider(
                    value: s.voiceSpeed,
                    min: 0.5,
                    max: 1.5,
                    divisions: 10,
                    onChanged: (v) => setState(() => s.voiceSpeed = v),
                    onChangeEnd: (_) => s.saveSettings(),
                  ),
                ),
              ]),
              Row(children: [
                SizedBox(
                  width: 92,
                  child: Text(s.voicePitch < 0.95 ? 'Trầm' : s.voicePitch > 1.05 ? 'Bổng' : 'Vừa',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                ),
                const Text('trầm', style: TextStyle(fontSize: 12, color: C.muted)),
                Expanded(
                  child: Slider(
                    value: s.voicePitch,
                    min: 0.85,
                    max: 1.15,
                    divisions: 6,
                    onChanged: (v) => setState(() => s.voicePitch = v),
                    onChangeEnd: (_) => s.saveSettings(),
                  ),
                ),
                const Text('bổng', style: TextStyle(fontSize: 12, color: C.muted)),
              ]),
              Row(children: [
                Text('Âm lượng ${(s.voiceVolume * 100).round()}%', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Expanded(
                  child: Slider(
                    value: s.voiceVolume.clamp(0.2, 1.5).toDouble(),
                    min: 0.2,
                    max: 1.5,
                    divisions: 13,
                    label: '${(s.voiceVolume * 100).round()}%',
                    onChanged: (v) => setState(() => s.voiceVolume = v),
                    onChangeEnd: (_) => s.saveSettings(),
                  ),
                ),
              ]),
              if (s.voiceVolume > 1.0 && s.voiceSource == 'device')
                const Text('Trên 100% chỉ áp dụng cho giọng AI; giọng máy tối đa 100%.', style: TextStyle(fontSize: 12, color: C.muted)),
              if (s.voiceSource == 'device') ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Giọng tự nhiên (không bị rè)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Giữ cao độ gốc; nam/nữ lấy từ giọng thật của máy. Tắt để giả giọng trẻ/già bằng cao độ (có thể rè).',
                    style: TextStyle(fontSize: 12)),
                value: s.naturalVoice,
                onChanged: (v) {
                  setState(() => s.naturalVoice = v);
                  s.saveSettings();
                },
              ),
              const Text('Giọng của máy (tuỳ chọn)', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _devVoices.any((v) => '${v['name']}|${v['locale']}' == s.voiceNames[_vkey]) ? s.voiceNames[_vkey] : '',
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Tự động chọn theo nam / nữ')),
                  for (final v in _devVoices)
                    DropdownMenuItem(
                      value: '${v['name']}|${v['locale']}',
                      child: Text(
                          '${v['name']}${Speaker.guessGender(v) == 'f' ? ' · nữ' : Speaker.guessGender(v) == 'm' ? ' · nam' : ''}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  setState(() {
                    if (v == null || v.isEmpty) {
                      s.voiceNames.remove(_vkey);
                    } else {
                      s.voiceNames[_vkey] = v;
                    }
                  });
                  s.saveSettings();
                },
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46)),
                    onPressed: () async {
                      await Speaker.say(s.voiceRegion == 'tw' ? '你好！今天的样品已经好了，要不要先看一下？' : '你好！今天的样品已经准备好了，你先看一下吧。', lang: 'zh');
                      if (mounted) setState(() {});
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Nghe thử'),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text(
                  _devVoices.isEmpty
                      ? 'Máy chưa có giọng ${s.voiceRegion == 'tw' ? 'Đài Loan (zh-TW)' : 'Trung Quốc (zh-CN)'}. Vào Cài đặt Android → Đầu ra văn bản sang lời nói → Google → tải gói giọng tiếng Trung.'
                      : '${_vkey != s.voice.key ? 'Máy không có giọng ${VoiceProfile.regionNames[s.voiceRegion]} → dùng giọng phổ thông đại lục. ' : ''}'
                        '${Speaker.lastDeviceVoice.isNotEmpty ? 'Vừa đọc bằng: ${Speaker.lastDeviceVoice}. ' : ''}'
                        'Máy có ${_devVoices.length} giọng cho vùng này. Vẫn rè? Chọn giọng khác ở trên, hoặc cài "Dịch vụ lời nói của Google" và tải gói giọng tiếng Trung chất lượng cao.',
                  style: const TextStyle(fontSize: 12, color: C.muted)),
              ] else if (s.voiceSource == 'local') ...[
                const SizedBox(height: 10),
                LocalVoicePanel(onChanged: () => setState(() {})),
              ] else ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: (s.voiceSource == 'gemini' ? geminiVoices : openaiVoices).containsKey(s.aiVoice[s.voiceSource])
                          ? s.aiVoice[s.voiceSource]
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Giọng AI', isDense: true),
                      items: [
                        for (final e in (s.voiceSource == 'gemini' ? geminiVoices : openaiVoices).entries)
                          DropdownMenuItem(value: e.key, child: Text('${e.key} · ${e.value}', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        final desc = (s.voiceSource == 'gemini' ? geminiVoices : openaiVoices)[v] ?? '';
                        setState(() {
                          s.aiVoice[s.voiceSource] = v;
                          if (desc.startsWith('Nam')) s.voiceGender = 'm';
                          if (desc.startsWith('Nữ')) s.voiceGender = 'f';
                        });
                        s.saveSettings();
                        _loadVoices();
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                    s.voiceSource == 'gemini'
                        ? 'Gemini miễn phí chỉ khoảng 10 câu/ngày (câu đã nghe được lưu lại, nghe lại không tốn lượt). Hết lượt app tự đọc bằng giọng máy (vẫn theo nam/nữ đã chọn) — nên chọn luôn giọng máy nam/nữ ở chế độ "Máy".'
                        : 'ChatGPT tính phí theo số chữ (rất rẻ cho câu ngắn), cần key OpenAI có nạp tiền.',
                    style: const TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46)),
                  onPressed: () => Speaker.say(s.voiceRegion == 'tw' ? '你好！今天的样品已经好了，要不要先看一下？' : '你好！今天的样品已经准备好了，你先看一下吧。', lang: 'zh'),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Nghe thử giọng AI'),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(AppLockStore.enabled ? Icons.lock : Icons.lock_open, color: AppLockStore.enabled ? C.green : C.muted, size: 20),
                const SizedBox(width: 8),
                Text(AppLockStore.enabled ? 'Khoá mật khẩu: ĐANG BẬT' : 'Khoá mật khẩu: tắt',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 4),
              const Text('Mật khẩu ít nhất 6 ký tự, lưu dạng mã hoá một chiều (không ai đọc ngược được). Sai 5 lần app tự khoá tạm, càng sai càng khoá lâu.',
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
              const SizedBox(height: 10),
              if (AppLockStore.enabled) ...[
                const Text('Tự khoá khi rời app', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Ngay')),
                    ButtonSegment(value: 60, label: Text('1 phút')),
                    ButtonSegment(value: 300, label: Text('5 phút')),
                  ],
                  selected: {AppLockStore.delaySec},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => AppLockStore.delaySec = v.first),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.fingerprint, color: C.green),
                  title: const Text('Mở khoá bằng vân tay', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Mở app là hỏi vân tay; vẫn mở được bằng mật khẩu', style: TextStyle(fontSize: 12)),
                  value: AppLockStore.bio,
                  onChanged: (v) async {
                    if (v) {
                      if (!await AppLockStore.bioAvailable()) {
                        if (mounted) toast(context, 'Máy chưa cài vân tay / khuôn mặt (vào Cài đặt Android → Bảo mật để thêm)');
                        return;
                      }
                      if (!await AppLockStore.bioUnlock()) return; // xác nhận đúng người
                    }
                    setState(() => AppLockStore.bio = v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.screenshot_monitor, color: C.green),
                  title: const Text('Che nội dung & chặn chụp màn hình', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Ẩn app trong màn đa nhiệm, không chụp / quay màn hình được', style: TextStyle(fontSize: 12)),
                  value: AppLockStore.secure,
                  onChanged: (v) => setState(() => AppLockStore.secure = v),
                ),
                const SizedBox(height: 6),
              ],
              Row(children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => _setPassword(),
                    child: Text(AppLockStore.enabled ? 'Đổi mật khẩu' : 'Đặt mật khẩu'),
                  ),
                ),
                if (AppLockStore.enabled) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                      onPressed: () async {
                        if (!await _askCurrent()) return;
                        await AppLockStore.remove();
                        if (mounted) {
                          setState(() {});
                          toast(context, 'Đã tắt khoá mật khẩu');
                        }
                      },
                      child: const Text('Tắt khoá'),
                    ),
                  ),
                ],
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46)),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DataStorageScreen())),
                icon: const Icon(Icons.storage_outlined, size: 18),
                label: const Text('Dữ liệu đã tải về máy (dung lượng, xoá)'),
              ),
              const SizedBox(height: 12),
              const Text('Sao lưu & khôi phục', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              const Text('Lưu thẻ từ, lịch sử ôn, kho câu, sổ tay ra 1 file .json (gửi lên Google Drive / Zalo). Đổi máy thì mở lại file đó. Không kèm API key.',
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(onPressed: _backup, icon: const Icon(Icons.cloud_upload_outlined), label: const Text('Sao lưu')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
                    onPressed: _restore,
                    icon: const Icon(Icons.restore),
                    label: const Text('Khôi phục'),
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF8EC), border: Border.all(color: const Color(0xFFF1D9A8)), borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'Key chỉ lưu trên máy này. Bản dùng cá nhân như vậy là được. Nếu phát hành lên Google Play / App Store, nên gọi AI qua máy chủ riêng để không lộ key.',
              style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5A3A00)),
            ),
          ),
        ]),
      ),
    );
  }
}
