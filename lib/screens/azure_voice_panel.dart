import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../azure_tts.dart';
import '../data.dart';
import '../widgets.dart';

/// Nhập key Azure Speech + chọn giọng Microsoft (Xiaoxiao, Yunxi, HsiaoChen, HiuMaan…).
class AzureVoicePanel extends StatefulWidget {
  final VoidCallback onChanged;
  const AzureVoicePanel({super.key, required this.onChanged});
  @override
  State<AzureVoicePanel> createState() => _AzureVoicePanelState();
}

class _AzureVoicePanelState extends State<AzureVoicePanel> {
  final s = Store.i;
  late final _key = TextEditingController(text: s.azureKey);
  bool _testing = false, _hide = true, _ok = false;
  String? _status;

  @override
  void dispose() {
    s.azureKey = _key.text.trim();
    s.saveSettings(notify: false);
    _key.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _status = null;
    });
    try {
      final n = await AzureTts.test(_key.text, s.azureRegion);
      s.azureKey = _key.text.trim();
      await s.saveSettings();
      _ok = true;
      _status = 'Kết nối OK · $n giọng tiếng Trung sẵn sàng';
      widget.onChanged();
    } catch (e) {
      _ok = false;
      _status = '$e';
    }
    if (mounted) setState(() => _testing = false);
  }

  Widget _picker(String key, String title) {
    final list = AzureTts.voices[key] ?? [];
    final cur = s.azureVoices[key] ?? '';
    return Row(children: [
      SizedBox(width: 104, child: Text(title, style: const TextStyle(fontSize: 13))),
      Expanded(
        child: DropdownButton<String>(
          isExpanded: true,
          value: list.any((v) => v[0] == cur) ? cur : '',
          items: [
            const DropdownMenuItem(value: '', child: Text('Tự chọn theo tuổi', style: TextStyle(fontSize: 13))),
            for (final v in list) DropdownMenuItem(value: v[0], child: Text(v[1], style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) {
            setState(() => s.azureVoices[key] = v ?? '');
            s.saveSettings();
          },
        ),
      ),
      IconButton(
        tooltip: 'Nghe thử',
        icon: const Icon(Icons.play_arrow),
        onPressed: () {
          final p = key.split('-');
          final zh = p[0] != 'en';
          Speaker.say(
            zh ? (p[0] == 'hk' ? '你好，今日啲貨已經檢查好喇，質素好好。' : '你好！今天的样品已经检查好了，质量很好。') : 'Hello, the samples passed all lab tests today.',
            lang: zh ? 'zh' : 'en',
            voice: VoiceProfile(zh ? p[0] : s.voiceRegion, p[1], s.voice.age),
          );
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
        child: const Text(
          'Cách lấy key miễn phí: vào portal.azure.com → tạo "Speech service" → gói Free F0 → mục Keys and Endpoint → copy KEY 1 và Location/Region. '
          'Câu đã đọc được lưu trên máy, đọc lại không tốn lượt.',
          style: TextStyle(fontSize: 12, height: 1.4),
        ),
      ),
      TextButton.icon(
        onPressed: () => launchUrl(Uri.parse('https://portal.azure.com/#create/Microsoft.CognitiveServicesSpeechServices'), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.open_in_new, size: 16),
        label: const Text('Mở trang tạo Speech service'),
      ),
      TextField(
        controller: _key,
        obscureText: _hide,
        decoration: InputDecoration(
          labelText: 'Azure Speech key',
          suffixIcon: IconButton(
            tooltip: _hide ? 'Hiện key' : 'Ẩn key',
            onPressed: () => setState(() => _hide = !_hide),
            icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
          ),
        ),
        onChanged: (v) => s.azureKey = v.trim(),
      ),
      const SizedBox(height: 6),
      Row(children: [
        const Text('Vùng: ', style: TextStyle(fontSize: 13)),
        Expanded(
          child: DropdownButton<String>(
            isExpanded: true,
            value: AzureTts.regions.contains(s.azureRegion) ? s.azureRegion : AzureTts.regions.first,
            items: [for (final r in AzureTts.regions) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) {
              setState(() => s.azureRegion = v!);
              s.saveSettings();
            },
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: C.ink),
          onPressed: _testing ? null : _test,
          child: Text(_testing ? '…' : 'Kiểm tra'),
        ),
      ]),
      if (_status != null) Text(_status!, style: TextStyle(fontSize: 12, color: _ok ? C.green : C.red)),
      const SizedBox(height: 8),
      const Text('Chọn giọng Microsoft', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      _picker('cn-f', 'Đại lục · nữ'),
      _picker('cn-m', 'Đại lục · nam'),
      _picker('tw-f', 'Đài Loan · nữ'),
      _picker('tw-m', 'Đài Loan · nam'),
      _picker('hk-f', 'Hồng Kông · nữ'),
      _picker('hk-m', 'Hồng Kông · nam'),
      _picker('en-f', 'English · nữ'),
      _picker('en-m', 'English · nam'),
    ]);
  }
}
