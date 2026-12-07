import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data.dart';
import '../local_tts.dart';
import '../widgets.dart';

/// Phần "Giọng AI offline": tải mô hình 1 lần, chọn giọng nam/nữ, nghe thử, xoá.
class LocalVoicePanel extends StatefulWidget {
  final VoidCallback? onChanged;
  const LocalVoicePanel({super.key, this.onChanged});
  @override
  State<LocalVoicePanel> createState() => _LocalVoicePanelState();
}

class _LocalVoicePanelState extends State<LocalVoicePanel> {
  final s = Store.i;
  bool? _ready;
  bool _busy = false, _cancel = false, _testing = false;
  double _p = 0;
  String _label = '';
  int _size = 0, _partial = 0;

  @override
  void initState() {
    super.initState();
    _check();
  }

  static const _sampleCn = '你好！欢迎来我们工厂，今天的样品已经准备好了。';
  static const _sampleTw = '你好！今天的样品已经好了，要不要先看一下？';
  String get _sample => s.voiceRegion == 'tw' ? _sampleTw : _sampleCn;

  Future<void> _check() async {
    final r = await LocalTts.isReady();
    if (r) LocalTts.warmUp(sid: s.localVoice, sample: _sample); // mở mô hình sẵn khi vào màn này
    final sz = r ? await LocalTts.sizeOnDisk() : 0;
    final part = r ? 0 : await LocalTts.partialMb();
    if (mounted) {
      setState(() {
        _ready = r;
        _size = sz;
        _partial = part;
      });
    }
  }

  Future<void> _importFile() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = r?.files.single.path;
    if (path == null) return;
    if (!path.endsWith('.tar.bz2')) {
      toast(context, 'Chọn file ${LocalTts.modelName}.tar.bz2');
      return;
    }
    setState(() {
      _busy = true;
      _p = 0.88;
      _label = 'Đang giải nén…';
    });
    try {
      await LocalTts.importFile(path, (p, l) {
        if (mounted) setState(() => _label = l);
      });
      s.voiceSource = 'local';
      s.saveSettings(notify: false);
      if (mounted) toast(context, 'Đã nhập giọng AI offline từ file!');
    } catch (e) {
      if (mounted) toast(context, '$e'.replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _busy = false);
    await _check();
    widget.onChanged?.call();
  }

  Future<void> _download() async {
    setState(() {
      _busy = true;
      _cancel = false;
      _p = 0;
      _label = 'Bắt đầu tải…';
    });
    try {
      await LocalTts.download((p, l) {
        if (mounted) {
          setState(() {
            _p = p;
            _label = l;
          });
        }
      }, () => _cancel);
      s.voiceSource = 'local';
      s.saveSettings(notify: false);
      LocalTts.warmUp();
      if (mounted) toast(context, 'Đã có giọng AI offline! Từ giờ đọc không cần mạng.');
    } catch (e) {
      if (mounted) toast(context, '$e'.replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _busy = false);
    await _check();
    widget.onChanged?.call();
  }

  Future<void> _test([int? sid]) async {
    final old = s.localVoice;
    if (sid != null) s.localVoice = sid;
    setState(() => _testing = true);
    final src = s.voiceSource;
    s.voiceSource = 'local';
    await Speaker.say(_sample, lang: 'zh', wait: true);
    s.voiceSource = src;
    if (sid != null) s.localVoice = old;
    if (mounted) setState(() => _testing = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_ready == null) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
    if (!_ready!) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text(
            'Giọng AI chạy ngay trong điện thoại: tải 1 lần khoảng 140 MB (nên dùng Wi-Fi), sau đó đọc câu nào cũng được, không cần mạng, không cần key, không giới hạn lượt. '
            'Có 55 giọng nữ và 45 giọng nam tiếng Trung phổ thông.',
            style: TextStyle(fontSize: 12, color: C.muted, height: 1.4)),
        const SizedBox(height: 10),
        if (_busy) ...[
          LinearProgressIndicator(value: _p),
          const SizedBox(height: 6),
          Text(_label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          if (_p < 0.86)
            OutlinedButton(onPressed: () => setState(() => _cancel = true), child: const Text('Tạm dừng (lần sau tải tiếp)')),
        ] else ...[
          FilledButton.icon(
            onPressed: _download,
            icon: const Icon(Icons.download, size: 18),
            label: Text(_partial > 0 ? 'Tải tiếp (đã có $_partial / ~140 MB)' : 'Tải giọng AI offline (~140 MB)'),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _importFile,
            icon: const Icon(Icons.folder_open, size: 18),
            label: const Text('Đã có file? Nhập từ máy (.tar.bz2)'),
          ),
          const SizedBox(height: 4),
          const Text('Chỉ tải 1 lần: mô hình lưu trong máy, cập nhật app không mất. Muốn giữ phòng khi gỡ app: tải file bằng trình duyệt vào Download rồi bấm "Nhập từ máy".',
              style: TextStyle(fontSize: 11, color: C.muted, height: 1.4)),
        ],
      ]);
    }
    final female = LocalTts.femaleVoices, male = LocalTts.maleVoices;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Đã tải giọng AI offline (${(_size / 1048576).round()} MB). Không cần mạng, không tốn lượt.',
          style: const TextStyle(fontSize: 12, color: C.green, fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      SegmentedButton<String>(
        segments: const [ButtonSegment(value: 'f', label: Text('Giọng nữ')), ButtonSegment(value: 'm', label: Text('Giọng nam'))],
        selected: {LocalTts.isMale(s.localVoice) ? 'm' : 'f'},
        showSelectedIcon: false,
        onSelectionChanged: (v) {
          setState(() {
            s.localVoice = v.first == 'm' ? LocalTts.defaultMale : LocalTts.defaultFemale;
            s.voiceGender = v.first;
          });
          s.saveSettings(notify: false);
          widget.onChanged?.call();
          _test();
        },
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            value: s.localVoice,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Giọng', isDense: true),
            items: [
              for (final e in (LocalTts.isMale(s.localVoice) ? male : female).entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => s.localVoice = v);
              s.saveSettings(notify: false);
              _test();
            },
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Nghe thử',
          onPressed: _testing ? null : () => _test(),
          icon: _testing
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.play_arrow),
        ),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        IconButton(
          tooltip: 'Giọng trước',
          onPressed: () {
            final list = (LocalTts.isMale(s.localVoice) ? male : female).keys.toList();
            final i = list.indexOf(s.localVoice);
            setState(() => s.localVoice = list[(i - 1 + list.length) % list.length]);
            s.saveSettings(notify: false);
            _test();
          },
          icon: const Icon(Icons.chevron_left),
        ),
        const Expanded(
          child: Text('Bấm ‹ › để nghe lần lượt từng giọng. Lần đọc đầu mất vài giây để mở mô hình.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.muted)),
        ),
        IconButton(
          tooltip: 'Giọng sau',
          onPressed: () {
            final list = (LocalTts.isMale(s.localVoice) ? male : female).keys.toList();
            final i = list.indexOf(s.localVoice);
            setState(() => s.localVoice = list[(i + 1) % list.length]);
            s.saveSettings(notify: false);
            _test();
          },
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
      TextButton.icon(
        onPressed: () async {
          final r = await confirmDelete(context,
              title: 'Xoá giọng AI offline (~${(_size / 1048576).round()} MB)?', keepLabel: 'Giữ các câu đã tạo giọng');
          if (r == null) return;
          await LocalTts.deleteModel(keepAudio: r);
          if (s.voiceSource == 'local') {
            s.voiceSource = 'device';
            s.saveSettings(notify: false);
          }
          await _check();
          widget.onChanged?.call();
        },
        icon: const Icon(Icons.delete_outline, size: 18),
        label: const Text('Xoá giọng AI offline (giải phóng bộ nhớ)'),
      ),
    ]);
  }
}
