import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../data.dart';
import '../local_tts.dart';
import '../widgets.dart';

/// Dữ liệu đã tải về máy: xem dung lượng, xoá từng phần. Mọi thứ tải về đều được giữ để lần sau không tải lại.
class DataStorageScreen extends StatefulWidget {
  const DataStorageScreen({super.key});
  @override
  State<DataStorageScreen> createState() => _DataStorageScreenState();
}

class _Part {
  final String title, sub, path;
  final IconData icon;
  final bool deletable;
  int bytes = 0, files = 0;
  _Part(this.title, this.sub, this.path, this.icon, {this.deletable = true});
}

class _DataStorageScreenState extends State<DataStorageScreen> {
  List<_Part> _parts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    final sup = (await getApplicationSupportDirectory()).path;
    final doc = (await getApplicationDocumentsDirectory()).path;
    final parts = [
      _Part('Giọng AI offline (mô hình)', 'Tải 1 lần, đọc mọi câu không cần mạng', '$sup/${LocalTts.modelName}', Icons.record_voice_over),
      _Part('Câu đã tạo giọng AI offline', 'Đọc lại câu cũ ngay, không phải tạo lại', '$sup/ltts', Icons.graphic_eq),
      _Part('Giọng AI online đã tải (Gemini / ChatGPT)', 'Nghe lại không tốn lượt', '$sup/tts', Icons.cloud_download_outlined),
      _Part('Lời YouTube & karaoke đã chép', 'Mở lại video / bài cũ không tốn lượt AI', '$sup/cache', Icons.smart_display_outlined),
      _Part('Ảnh trong chat', 'Ảnh đã xem trong Chat với mọi người', '$sup/teamchat_img', Icons.image_outlined),
      _Part('Ảnh nhân vật AI', 'Ảnh đại diện bạn đã tải lên', '$sup/avatars', Icons.face_outlined, deletable: false),
      _Part('Dữ liệu học (thẻ, lịch sử, kho câu, sổ tay)', 'Dữ liệu chính — sao lưu trong Cài đặt', doc, Icons.school_outlined, deletable: false),
    ];
    for (final p in parts) {
      final d = Directory(p.path);
      if (!await d.exists()) continue;
      await for (final f in d.list(recursive: true, followLinks: false)) {
        if (f is File) {
          try {
            p.bytes += await f.length();
            p.files++;
          } catch (_) {}
        }
      }
    }
    if (mounted) {
      setState(() {
        _parts = parts;
        _loading = false;
      });
    }
  }

  String _mb(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : '${(b / 1024).toStringAsFixed(0)} KB';

  Future<void> _delete(_Part p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xoá "${p.title}"?'),
        content: Text('Giải phóng ${_mb(p.bytes)}. Lần sau cần thì app sẽ tải / tạo lại (có thể tốn lượt AI).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Giữ lại')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok != true) return;
    if (p.path.endsWith(LocalTts.modelName)) {
      await LocalTts.deleteModel(keepAudio: true);
      if (Store.i.voiceSource == 'local') {
        Store.i.voiceSource = 'device';
        await Store.i.saveSettings(notify: false);
      }
    } else {
      final d = Directory(p.path);
      if (await d.exists()) await d.delete(recursive: true);
    }
    setState(() => _loading = true);
    await _scan();
  }

  @override
  Widget build(BuildContext context) {
    final total = _parts.fold<int>(0, (a, p) => a + p.bytes);
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Dữ liệu trên máy', sub: _loading ? 'Đang tính…' : 'Tổng ${_mb(total)}', showBack: true),
          const SizedBox(height: 10),
          const Text(
            'Mọi thứ tải về (giọng, lời YouTube, karaoke, ảnh…) đều được lưu lại trên máy, lần sau dùng ngay không tải lại. '
            'Khi gỡ app, Android sẽ hỏi có giữ dữ liệu không; thẻ, lịch sử và cài đặt còn được Google tự sao lưu (cài lại là có lại).',
            style: TextStyle(fontSize: 12, color: C.muted, height: 1.5),
          ),
          const SizedBox(height: 14),
          if (_loading) const LinearProgressIndicator(),
          for (final p in _parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Row(children: [
                  Icon(p.icon, color: C.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('${p.sub}\n${_mb(p.bytes)} · ${p.files} tệp', style: const TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
                    ]),
                  ),
                  if (p.deletable && p.bytes > 0)
                    IconButton(tooltip: 'Xoá', onPressed: () => _delete(p), icon: const Icon(Icons.delete_outline, color: C.red)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
