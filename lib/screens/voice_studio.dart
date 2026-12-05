import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data.dart';
import '../widgets.dart';
import 'voice_settings.dart';

/// Phòng thu giọng: dán chữ → nghe, chỉnh tốc độ / cao độ, lặp lại để nhại theo (shadowing).
class VoiceStudioScreen extends StatefulWidget {
  const VoiceStudioScreen({super.key});
  @override
  State<VoiceStudioScreen> createState() => _VoiceStudioScreenState();
}

class _VoiceStudioScreenState extends State<VoiceStudioScreen> {
  final s = Store.i;
  final _text = TextEditingController(text: '你好！欢迎来到我们公司。请问这批货的质量检验标准是什么？');
  double _rate = 1.0; // ×
  double _pitch = 1.0; // ×
  bool _loop = false, _playing = false, _paused = false;
  int _run = 0; // tăng mỗi lần bấm Dừng để huỷ vòng lặp
  String _lang = Store.i.lang;

  static const _samples = [
    ['Chào hỏi chuẩn', '你好，很高兴认识你！请问你贵姓？', 'Nǐ hǎo, hěn gāoxìng rènshi nǐ! Qǐngwèn nǐ guìxìng?', 'Xin chào, rất vui được làm quen! Xin hỏi quý danh?'],
    ['Nhà máy / QA-QC', '这批产品的尺寸公差超标了，需要重新返工。', 'Zhè pī chǎnpǐn de chǐcùn gōngchā chāobiāo le, xūyào chóngxīn fǎngōng.', 'Dung sai kích thước lô hàng này vượt chuẩn, cần làm lại.'],
    ['Biến điệu thanh 3', '我也很好，你想买哪一种水果？', 'Wǒ yě hěn hǎo, nǐ xiǎng mǎi nǎ yī zhǒng shuǐguǒ?', 'Tôi cũng khỏe, bạn muốn mua loại trái cây nào?'],
    ['Chữ đa âm 多音字', '银行行长说这个行业的发展前景很好。', 'Yínháng hángzhǎng shuō zhège hángyè de fāzhǎn qiánjǐng hěn hǎo.', 'Giám đốc ngân hàng nói triển vọng ngành này rất tốt.'],
    ['Đặt hàng / Giao nhận', '请确认一下装箱单和发票上的数量是否一致。', 'Qǐng quèrèn yīxià zhuāngxiāngdān hé fāpiào shàng de shùliàng shìfǒu yīzhì.', 'Vui lòng xác nhận số lượng trên phiếu đóng gói và hoá đơn có khớp không.'],
    ['Hoá chất / Dung môi', '溶剂要放在通风的地方，远离火源。', 'Róngjì yào fàng zài tōngfēng de dìfang, yuǎnlí huǒyuán.', 'Dung môi phải để nơi thông gió, tránh xa nguồn lửa.'],
    ['Đọc tin tức', '人工智能技术正在快速改变我们的生活方式。', 'Réngōng zhìnéng jìshù zhèngzài kuàisù gǎibiàn wǒmen de shēnghuó fāngshì.', 'Công nghệ AI đang nhanh chóng thay đổi lối sống của chúng ta.'],
    ['English · QA', 'The fabric failed the colorfastness to rubbing test.', '', 'Vải không đạt test độ bền màu ma sát.'],
  ];

  Future<void> _play() async {
    final t = _text.text.trim();
    if (t.isEmpty) {
      toast(context, 'Nhập chữ cần đọc trước đã');
      return;
    }
    final run = ++_run;
    setState(() {
      _playing = true;
      _paused = false;
    });
    do {
      await Speaker.say(t, lang: _lang, rate: 0.45 * _rate, pitchFactor: _pitch, wait: true);
      if (!_loop || run != _run || !mounted) break;
      await Future.delayed(const Duration(milliseconds: 1200));
    } while (_loop && run == _run && mounted);
    if (mounted && run == _run) setState(() => _playing = false);
    if (run == _run) await s.markStudied();
  }

  Future<void> _stop() async {
    _run++;
    await Speaker.stop();
    if (mounted) {
      setState(() {
        _playing = false;
        _paused = false;
      });
    }
  }

  Future<void> _pause() async {
    if (_paused) {
      if (Speaker.lastAudio) {
        await Speaker.resume();
        setState(() => _paused = false);
      } else {
        _play(); // giọng máy không tạm dừng được → đọc lại từ đầu
      }
    } else {
      await Speaker.pause();
      setState(() => _paused = true);
    }
  }

  @override
  void dispose() {
    _run++;
    Speaker.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = const {'device': 'Giọng máy', 'local': 'Giọng AI offline', 'gemini': 'Giọng Gemini', 'openai': 'Giọng ChatGPT', 'azure': 'Giọng Microsoft'}[s.voiceSource] ?? 'Giọng máy';
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Phòng thu giọng', sub: '$engine · ${s.voice.label}', showBack: true),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'zh', label: Text('中文')), ButtonSegment(value: 'en', label: Text('English'))],
            selected: {_lang},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _lang = v.first),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text('${_text.text.characters.length} ký tự', style: const TextStyle(fontSize: 12, color: C.muted)),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _text.text));
                    toast(context, 'Đã copy chữ');
                  },
                  child: const Text('Copy'),
                ),
                TextButton(
                  onPressed: () async {
                    final d = await Clipboard.getData('text/plain');
                    if (d?.text != null) setState(() => _text.text = d!.text!);
                  },
                  child: const Text('Dán'),
                ),
                TextButton(onPressed: () => setState(() => _text.clear()), child: const Text('Xoá')),
              ]),
              TextField(
                controller: _text,
                minLines: 3,
                maxLines: 8,
                style: const TextStyle(fontSize: 20, height: 1.5),
                decoration: const InputDecoration(hintText: 'Nhập / dán chữ tiếng Trung hoặc tiếng Anh…'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _playing && !_paused ? null : _play,
                    style: FilledButton.styleFrom(minimumSize: const Size(44, 52)),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(_playing && !_paused ? 'Đang đọc…' : 'Đọc ngay'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: _paused ? 'Tiếp tục' : 'Tạm dừng',
                  onPressed: _playing ? _pause : null,
                  icon: Icon(_paused ? Icons.play_circle_outline : Icons.pause),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(tooltip: 'Dừng', onPressed: _playing ? _stop : null, icon: const Icon(Icons.stop)),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('Tốc độ', style: TextStyle(fontWeight: FontWeight.w600))),
                Text('${_rate.toStringAsFixed(2)}×', style: const TextStyle(color: C.red, fontWeight: FontWeight.w700)),
              ]),
              Slider(value: _rate, min: 0.5, max: 1.5, divisions: 20, onChanged: (v) => setState(() => _rate = v)),
              Wrap(spacing: 6, children: [
                for (final r in [0.75, 1.0, 1.25])
                  ChoiceChip(
                    label: Text(r == 0.75 ? '0.75× nghe kỹ' : r == 1.0 ? '1.0× chuẩn' : '1.25× tự nhiên', style: const TextStyle(fontSize: 12)),
                    selected: (_rate - r).abs() < 0.01,
                    onSelected: (_) => setState(() => _rate = r),
                  ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                const Expanded(child: Text('Độ cao giọng', style: TextStyle(fontWeight: FontWeight.w600))),
                Text(_pitch.toStringAsFixed(2), style: const TextStyle(color: C.red, fontWeight: FontWeight.w700)),
              ]),
              Slider(value: _pitch, min: 0.7, max: 1.3, divisions: 12, onChanged: (v) => setState(() => _pitch = v)),
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Trầm ấm', style: TextStyle(fontSize: 11, color: C.muted)),
                Text('Mặc định', style: TextStyle(fontSize: 11, color: C.muted)),
                Text('Trong sáng', style: TextStyle(fontSize: 11, color: C.muted)),
              ]),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lặp lại liên tục (shadowing)', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Tự đọc lại sau 1,2 giây để nhại theo', style: TextStyle(fontSize: 12)),
                value: _loop,
                onChanged: (v) => setState(() => _loop = v),
              ),
              TextButton.icon(
                onPressed: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const VoiceSettingsScreen()));
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.record_voice_over_outlined),
                label: const Text('Đổi giọng (Xiaoxiao, Yunxi, Đài Loan, Hồng Kông…)'),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          const Text('CÂU MẪU THỬ THANH ĐIỆU & NGỮ CẢNH', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: .6)),
          const SizedBox(height: 8),
          for (final x in _samples)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.all(12),
                onTap: () {
                  setState(() {
                    _text.text = x[1];
                    _lang = x[2].isEmpty ? 'en' : 'zh';
                  });
                  _play();
                },
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x[0].toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: C.red, letterSpacing: .6)),
                      const SizedBox(height: 2),
                      Text(x[1], style: const TextStyle(fontSize: 16)),
                      if (x[2].isNotEmpty && s.showPinyin) Text(x[2], style: const TextStyle(fontSize: 11, color: C.muted)),
                      Text(x[3], style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  const Icon(Icons.volume_up_outlined, color: C.red),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
