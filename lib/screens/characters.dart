import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data.dart';
import '../local_tts.dart';
import '../widgets.dart';
import 'group_chat.dart';

/// Nhân vật AI: đổi ảnh đại diện (tải ảnh lên) và chọn giọng riêng cho gia sư + từng bạn trong nhóm chat.
class CharactersScreen extends StatefulWidget {
  const CharactersScreen({super.key});
  @override
  State<CharactersScreen> createState() => _CharactersScreenState();
}

class _CharactersScreenState extends State<CharactersScreen> {
  final s = Store.i;
  bool _localReady = false;

  @override
  void initState() {
    super.initState();
    LocalTts.isReady().then((r) {
      if (mounted) setState(() => _localReady = r);
    });
  }

  Future<void> _pick(String key) async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512, imageQuality: 85);
      if (x == null) return;
      await s.setAvatar(key, x.path);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) toast(context, 'Không mở được ảnh: $e');
    }
  }

  Widget _card({
    required String key,
    required String name,
    required String role,
    required Color color,
    required VoiceProfile voice,
    required ValueChanged<VoiceProfile> onVoice,
    required String sample,
    required String lang,
    bool editableName = false,
  }) {
    final sid = s.charSid[key];
    final male = voice.gender == 'm';
    final list = male ? LocalTts.maleVoices : LocalTts.femaleVoices;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            GestureDetector(onTap: () => _pick(key), child: AiAvatar(key, label: name, color: color, size: 64)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (editableName)
                  TextFormField(
                    initialValue: name,
                    decoration: const InputDecoration(labelText: 'Tên gia sư', isDense: true),
                    onChanged: (v) {
                      if (v.trim().isNotEmpty) s.tutorName = v.trim();
                    },
                    onEditingComplete: () => s.saveSettings(),
                  )
                else
                  Text(name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color)),
                Text(role, style: const TextStyle(fontSize: 12, color: C.muted)),
                Row(children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                    onPressed: () => _pick(key),
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text('Tải ảnh lên'),
                  ),
                  if (s.avatars[key] != null)
                    TextButton(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () async {
                        await s.setAvatar(key, null);
                        if (mounted) setState(() {});
                      },
                      child: const Text('Bỏ ảnh'),
                    ),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          VoiceChips(
            value: voice,
            showRegion: lang == 'zh',
            onChanged: (v) {
              // đổi giới tính → bỏ giọng offline riêng không còn khớp
              if (v.gender != voice.gender) s.charSid.remove(key);
              onVoice(v);
              s.saveSettings(notify: false);
              setState(() {});
            },
          ),
          if (_localReady && lang == 'zh') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: sid != null && list.containsKey(sid) ? sid : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Giọng AI offline', isDense: true),
              hint: const Text('Tự chọn theo nam / nữ'),
              items: [for (final e in list.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) {
                if (v == null) return;
                setState(() => s.charSid[key] = v);
                s.saveSettings(notify: false);
                Speaker.say(sample, lang: lang, voice: voice, localSid: v);
              },
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: () => Speaker.say(sample, lang: lang, voice: voice, localSid: s.charSid[key]),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Nghe thử giọng'),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zhSample = '你好，我是老师${s.tutorName}。今天我们一起练习说中文吧！';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const BackHeader('Nhân vật AI', sub: 'Ảnh đại diện và giọng riêng cho từng nhân vật', showBack: true),
          const SizedBox(height: 14),
          _card(
            key: 'tutor',
            name: s.tutorName,
            role: 'Gia sư AI · Hội thoại & nhóm chat',
            color: C.red,
            voice: s.tutorVoice,
            onVoice: (v) => s.personaVoices['tutor'] = v.code,
            sample: zhSample,
            lang: 'zh',
            editableName: true,
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('BẠN TRONG NHÓM CHAT', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
          ),
          for (final p in allPersonas)
            _card(
              key: p.name,
              name: p.name,
              role: p.role,
              color: p.color,
              voice: p.voice,
              onVoice: (v) => s.personaVoices[p.name] = v.code,
              sample: RegExp(r'[㐀-鿿]').hasMatch(p.name)
                  ? '你好，我是${p.name}。今天的样品已经检查好了，你看一下吧。'
                  : 'Hi, I am ${p.name}. The samples are ready, please take a look.',
              lang: RegExp(r'[㐀-鿿]').hasMatch(p.name) ? 'zh' : 'en',
            ),
          if (!_localReady)
            const Text('Mẹo: tải "Giọng AI offline" trong Cài đặt → Giọng đọc để chọn được 100 giọng AI riêng cho từng nhân vật.',
                style: TextStyle(fontSize: 12, color: C.muted)),
        ]),
      ),
    );
  }
}
