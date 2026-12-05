import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ai_voice.dart';
import 'local_voice_panel.dart';
import 'azure_voice_panel.dart';
import '../data.dart';
import '../widgets.dart';

/// Chỉnh giọng nâng cao: nguồn giọng (máy / AI), mẫu nhanh, kiểu nói, vùng miền, tuổi, tốc độ, cao độ, âm lượng, lặp lại…
class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({super.key});
  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen> {
  final s = Store.i;
  late final _custom = TextEditingController(text: s.voiceStyleCustom);
  List<Map<String, String>> _devVoices = [];
  List<String> _engines = [];
  bool _testing = false;
  // tải trước giọng AI
  bool _pre = false;
  int _preDone = 0, _preTotal = 0, _cachedN = -1;

  /// Câu cần tải: từ trong thẻ, câu ví dụ, kho câu (tiếng Trung).
  List<String> get _preTexts {
    final out = <String>{};
    for (final c in s.cards) {
      if (c.lang != 'zh') continue;
      out.add(c.term);
      if (c.ex.isNotEmpty) out.add(c.ex);
    }
    for (final x in s.sentences) {
      if (x.lang == 'zh') out.add(x.text);
    }
    return out.toList();
  }

  Future<void> _count() async {
    final n = await AiVoice.countCached(_preTexts, s.aiCacheSource);
    if (mounted) setState(() => _cachedN = n);
  }

  Future<void> _prefetch() async {
    if (_pre) {
      setState(() => _pre = false);
      return;
    }
    if ((s.keys[s.aiCacheSource] ?? '').isEmpty) {
      toast(context, 'Cần API key ${s.aiCacheSource == 'gemini' ? 'Google Gemini' : 'OpenAI'} để tải giọng.');
      return;
    }
    final texts = _preTexts;
    setState(() {
      _pre = true;
      _preDone = 0;
      _preTotal = texts.length;
    });
    try {
      final n = await AiVoice.prefetch(texts,
          source: s.aiCacheSource,
          onProgress: (d, t) => mounted ? setState(() => _preDone = d) : null,
          cancelled: () => !_pre || !mounted);
      if (mounted) toast(context, 'Đã tải thêm $n câu. Từ giờ nghe offline, không tốn lượt.');
    } catch (e) {
      if (mounted) toast(context, 'Dừng tải: $e');
    }
    if (mounted) setState(() => _pre = false);
    _count();
  }

  static const _sample = {
    'cn': '你好！欢迎来我们工厂。今天的样品已经准备好了，你先看一下吧。',
    'tw': '你好！欢迎来我们工厂喔。今天的样品已经好了，要不要先看一下？',
    'hk': '你好！欢迎嚟我哋工厂。今日嘅样品已经准备好喇。',
  };

  @override
  void initState() {
    super.initState();
    _load();
    _count();
  }

  String _vkey = Store.i.voice.key; // khoá giọng thực dùng (thiếu Đài Loan → đại lục)
  Future<void> _load() async {
    final ef = await Speaker.effective(s.voice);
    _vkey = ef.key;
    final v = await Speaker.voicesFor(ef.locale);
    final e = await Speaker.engines();
    if (mounted) {
      setState(() {
        _devVoices = v;
        _engines = e;
      });
    }
  }

  void _save() {
    s.saveSettings(notify: false);
    setState(() {});
  }

  Future<void> _test([String? text]) async {
    setState(() => _testing = true);
    await Speaker.say(text ?? _sample[s.voiceRegion] ?? _sample['cn']!, lang: 'zh', wait: true);
    Speaker.takeAiError(); // lỗi đã được báo bằng thanh thông báo chung
    if (mounted) setState(() => _testing = false);
  }

  /// Mẫu giọng nhanh: đổi nhiều thông số cùng lúc.
  void _preset(String id) {
    switch (id) {
      case 'standard':
        s.voiceSpeed = 1.0;
        s.voicePitch = 1.0;
        s.naturalVoice = true;
        s.voiceStyle = 'natural';
        s.voiceAge = 'young';
      case 'teacher':
        s.voiceSpeed = 0.75;
        s.voicePitch = 1.0;
        s.voiceStyle = 'teacher';
        s.voiceAge = 'adult';
      case 'native':
        s.voiceSpeed = 1.3;
        s.voiceStyle = 'fast';
        s.voiceAge = 'young';
      case 'warm':
        s.voicePitch = 0.92;
        s.voiceSpeed = 0.95;
        s.voiceStyle = 'gentle';
      case 'bright':
        s.voicePitch = 1.08;
        s.voiceStyle = 'happy';
      case 'boss':
        s.voiceStyle = 'serious';
        s.voiceAge = 'adult';
        s.voiceSpeed = 1.0;
      case 'grandpa':
        s.voiceAge = 'old';
        s.voiceSpeed = 0.8;
        s.voicePitch = 0.92;
      case 'kid':
        s.voiceAge = 'child';
        s.voicePitch = 1.12;
        s.naturalVoice = false;
        s.voiceStyle = 'happy';
    }
    _save();
    _test();
  }

  Widget _section(String title, List<Widget> children, {String? sub}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );

  Widget _slider(String label, double value, double min, double max, int div, ValueChanged<double> set, {String Function(double)? fmt}) =>
      Row(children: [
        SizedBox(width: 120, child: Text('$label ${fmt?.call(value) ?? value.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        Expanded(
          child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: div, onChanged: (v) => setState(() => set(v)), onChangeEnd: (_) => _save()),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final ai = s.voiceSource == 'gemini' || s.voiceSource == 'openai';
    final local = s.voiceSource == 'local';
    final voices = s.voiceSource == 'gemini' ? geminiVoices : openaiVoices;
    final curVoice = s.aiVoice[s.voiceSource];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Chỉnh giọng', sub: s.voice.label, showBack: true),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _testing ? null : () => _test(),
            icon: _testing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.play_arrow),
            label: const Text('Nghe thử giọng hiện tại'),
          ),
          const SizedBox(height: 14),
          _section('1. Nguồn giọng', sub: 'AI offline: giọng AI chạy trong máy, tải 1 lần, không cần mạng (khuyên dùng). Microsoft: giọng 晓晓 Xiaoxiao, 云希 Yunxi, Đài Loan, Hồng Kông — trong nhất, cần key Azure (miễn phí ~500.000 ký tự/tháng). Gemini/ChatGPT: giọng online, cần key.', [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'device', label: Text('Máy')),
                ButtonSegment(value: 'local', label: Text('AI offline')),
                ButtonSegment(value: 'gemini', label: Text('Gemini')),
                ButtonSegment(value: 'openai', label: Text('ChatGPT')),
                ButtonSegment(value: 'azure', label: Text('Microsoft')),
              ],
              selected: {s.voiceSource},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                s.voiceSource = v.first;
                _save();
                if ((v.first == 'gemini' || v.first == 'openai') && (s.keys[v.first] ?? '').isEmpty) {
                  toast(context, 'Cần API key ${v.first == 'gemini' ? 'Google Gemini' : 'OpenAI'} — nhập ở Cài đặt → Mô hình AI.');
                }
              },
            ),
            ),
            if (local) ...[
              const SizedBox(height: 12),
              LocalVoicePanel(onChanged: () => setState(() {})),
            ],
            if (s.voiceSource == 'azure') ...[
              const SizedBox(height: 12),
              AzureVoicePanel(onChanged: () => setState(() {})),
            ],
            if (ai) ...[
              const SizedBox(height: 12),
              const Text('Chọn giọng AI', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in voices.entries)
                  ChoiceChip(
                    label: Text('${e.key} · ${e.value}', style: const TextStyle(fontSize: 12)),
                    selected: curVoice == e.key,
                    onSelected: (_) {
                      s.aiVoice[s.voiceSource] = e.key;
                      s.voiceGender = e.value.startsWith('Nam') ? 'm' : e.value.startsWith('Nữ') ? 'f' : s.voiceGender;
                      _save();
                      _test();
                    },
                  ),
              ]),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: s.aiTtsModel[s.voiceSource],
                decoration: const InputDecoration(labelText: 'Model giọng (để mặc định nếu không rõ)', isDense: true),
                onChanged: (v) => s.aiTtsModel[s.voiceSource] = v.trim(),
                onEditingComplete: _save,
              ),
            ],
          ]),
          _section('2. Mẫu giọng nhanh', [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final p in const [
                ('standard', 'Chuẩn'),
                ('teacher', 'Giáo viên chậm rãi'),
                ('native', 'Nhanh như bản xứ'),
                ('warm', 'Trầm ấm'),
                ('bright', 'Trong trẻo, vui'),
                ('boss', 'Sếp / khách hàng'),
                ('grandpa', 'Ông bà'),
                ('kid', 'Trẻ em'),
              ])
                ActionChip(label: Text(p.$2), onPressed: () => _preset(p.$1)),
            ]),
          ]),
          _section('3. Vùng miền · giới tính · tuổi', [
            VoiceChips(
              value: s.voice,
              onChanged: (v) {
                s.voiceRegion = v.region;
                s.voiceGender = v.gender;
                s.voiceAge = v.age;
                _save();
                _load();
              },
            ),
            if (!ai) ...[
              const SizedBox(height: 6),
              const Text('Giọng máy: tuổi chỉ đổi được chút ít qua tốc độ / cao độ. Muốn giọng già, trẻ em, Đài Loan rõ rệt hãy dùng giọng AI.',
                  style: TextStyle(fontSize: 12, color: C.muted)),
            ],
          ]),
          if (ai)
            _section('4. Kiểu nói (giọng AI)', [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in voiceStyles.entries)
                  ChoiceChip(
                    label: Text(e.value.$1, style: const TextStyle(fontSize: 12)),
                    selected: s.voiceStyle == e.key,
                    onSelected: (_) {
                      s.voiceStyle = e.key;
                      _save();
                    },
                  ),
              ]),
              if (s.voiceStyle == 'custom') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _custom,
                  maxLines: 2,
                  decoration: const InputDecoration(hintText: 'Vd: giọng chị bán hàng Quảng Châu, nói nhanh, hơi lớn tiếng', isDense: true),
                  onChanged: (v) => s.voiceStyleCustom = v,
                  onEditingComplete: _save,
                ),
              ],
            ]),
          _section('${ai ? 5 : 4}. Tốc độ · cao độ · âm lượng', [
            _slider('Tốc độ', s.voiceSpeed, 0.5, 1.6, 11, (v) => s.voiceSpeed = v, fmt: (v) => '×${v.toStringAsFixed(1)}'),
            _slider(s.voicePitch < 0.97 ? 'Trầm' : s.voicePitch > 1.03 ? 'Bổng' : 'Cao độ', s.voicePitch, 0.85, 1.15, 6, (v) => s.voicePitch = v,
                fmt: (v) => v.toStringAsFixed(2)),
            _slider('Âm lượng', s.voiceVolume, 0.2, 1.5, 13, (v) => s.voiceVolume = v, fmt: (v) => '${(v * 100).round()}%'),
            if (s.voiceVolume > 1.0 && !ai)
              const Text('Trên 100% chỉ áp dụng cho giọng AI; giọng máy tối đa 100% (tăng âm lượng điện thoại).', style: TextStyle(fontSize: 12, color: C.muted)),
            if (!ai)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Giọng tự nhiên (không bị rè)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('Tắt để giả tuổi / giới tính bằng cao độ (có thể rè)', style: TextStyle(fontSize: 12)),
                value: s.naturalVoice,
                onChanged: (v) {
                  s.naturalVoice = v;
                  _save();
                },
              ),
          ]),
          _section('${ai ? 6 : 5}. Cách đọc khi học', [
            Row(children: [
              const Expanded(child: Text('Đọc lặp lại mỗi câu', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 1, label: Text('1')), ButtonSegment(value: 2, label: Text('2')), ButtonSegment(value: 3, label: Text('3'))],
                selected: {s.voiceRepeat},
                showSelectedIcon: false,
                onSelectionChanged: (v) {
                  s.voiceRepeat = v.first;
                  _save();
                },
              ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Nghe chậm: ngắt từng chữ', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: const Text('Khi bấm "Nghe chậm", đọc tách từng chữ Hán cho dễ nghe thanh', style: TextStyle(fontSize: 12)),
              value: s.slowSplit,
              onChanged: (v) {
                s.slowSplit = v;
                _save();
              },
            ),
          ]),
          if (!ai && !local)
            _section('${ai ? 7 : 6}. Giọng & bộ đọc của máy', sub: 'Giọng bị rè thường do bộ đọc. Chọn "Google" (Dịch vụ lời nói của Google) và giọng chất lượng cao.', [
              if (_engines.length > 1)
                DropdownButtonFormField<String>(
                  value: _engines.contains(s.ttsEngine) ? s.ttsEngine : '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bộ đọc (engine)', isDense: true),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Mặc định của máy')),
                    for (final e in _engines) DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) {
                    s.ttsEngine = v ?? '';
                    _save();
                    Future.delayed(const Duration(milliseconds: 600), _load);
                  },
                ),
              const SizedBox(height: 8),
              if (_devVoices.isEmpty)
                Text('Máy chưa có giọng ${s.voice.locale}. Vào Cài đặt Android → Đầu ra văn bản sang lời nói → Google → tải gói tiếng Trung.',
                    style: const TextStyle(fontSize: 12, color: C.amber)),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: '',
                groupValue: s.voiceNames[_vkey] ?? '',
                title: const Text('Tự chọn theo nam / nữ'),
                onChanged: (_) {
                  s.voiceNames.remove(_vkey);
                  _save();
                },
              ),
              for (final v in _devVoices)
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: '${v['name']}|${v['locale']}',
                  groupValue: s.voiceNames[_vkey] ?? '',
                  title: Text('${v['name']}', overflow: TextOverflow.ellipsis),
                  subtitle: Text([
                    if (Speaker.guessGender(v) != null) Speaker.guessGender(v) == 'f' ? 'nữ' : 'nam',
                    if ((v['quality'] ?? '').isNotEmpty) 'chất lượng ${v['quality']}',
                    if ((v['network_required'] ?? '') == '1' || (v['name'] ?? '').contains('network')) 'cần mạng' else 'offline',
                  ].join(' · ')),
                  secondary: IconButton(
                    tooltip: 'Nghe giọng này',
                    icon: const Icon(Icons.play_circle_outline),
                    onPressed: () {
                      final old = s.voiceNames[_vkey];
                      s.voiceNames[_vkey] = '${v['name']}|${v['locale']}';
                      final src = s.voiceSource;
                      s.voiceSource = 'device';
                      Speaker.say(_sample[s.voiceRegion] ?? _sample['cn']!, lang: 'zh').whenComplete(() {
                        s.voiceSource = src;
                        if (old == null) {
                          s.voiceNames.remove(_vkey);
                        } else {
                          s.voiceNames[_vkey] = old;
                        }
                      });
                    },
                  ),
                  onChanged: (x) {
                    if (x != null) s.voiceNames[_vkey] = x;
                    _save();
                  },
                ),
            ]),
          _section('Tải trước giọng AI · nghe offline mãi',
              sub: 'Khi còn lượt, app tạo sẵn giọng AI cho từ, câu ví dụ, kho câu và lưu luôn trên máy. Sau đó dù chọn "Máy (offline)" vẫn nghe giọng AI cho các câu đã tải, '
                  'không cần mạng, không tốn lượt. Gemini miễn phí chỉ ~10 câu/ngày (mỗi ngày bấm tải tiếp); ChatGPT trả phí thì tải hết một lần.', [
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'gemini', label: Text('Gemini')), ButtonSegment(value: 'openai', label: Text('ChatGPT'))],
              selected: {s.aiCacheSource},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                s.aiCacheSource = v.first;
                _save();
                _count();
              },
            ),
            const SizedBox(height: 8),
            Text(_cachedN < 0 ? 'Đang đếm…' : 'Đã có giọng AI: $_cachedN / ${_preTexts.length} câu (giọng ${s.aiVoice[s.aiCacheSource]}, ${s.voice.label})',
                style: const TextStyle(fontSize: 13)),
            if (_pre) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _preTotal == 0 ? 0 : _preDone / _preTotal),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _prefetch,
              icon: Icon(_pre ? Icons.stop : Icons.download, size: 18),
              label: Text(_pre ? 'Dừng tải ($_preDone/$_preTotal)' : 'Tải trước giọng AI'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dùng giọng AI đã tải khi có', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: const Text('Câu chưa tải thì đọc bằng giọng máy', style: TextStyle(fontSize: 12)),
              value: s.useAiCache,
              onChanged: (v) {
                s.useAiCache = v;
                _save();
              },
            ),
            const Text('Lưu ý: đổi giọng / vùng / tuổi / kiểu nói thì cần tải lại cho giọng mới.', style: TextStyle(fontSize: 12, color: C.muted)),
          ]),
          if (!ai)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
              onPressed: () => launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=com.google.android.tts'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.shop_outlined),
              label: const Text('Cài / cập nhật giọng Google (miễn phí, offline, hay hơn)'),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
              onPressed: () async {
                final n = await AiVoice.clearCache();
                if (context.mounted) toast(context, 'Đã xoá $n file giọng AI đã tải');
                _count();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Xoá giọng AI đã tải'),
            ),
        ]),
      ),
    );
  }
}
