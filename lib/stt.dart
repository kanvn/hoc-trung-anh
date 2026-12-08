import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'data.dart';

/// Nhận dạng giọng nói (bộ nhận dạng sẵn của Android / iOS) + tự dừng khi ngừng nói + lọc tiếng ồn.
class Stt {
  Stt._();
  static final SpeechToText _s = SpeechToText();
  static bool _ready = false;
  static Set<String> _locales = {};

  /// Mức âm thanh micro hiện tại (0..1) để vẽ thanh sóng.
  static final level = ValueNotifier<double>(0);

  /// Trạng thái: '' (nghỉ), 'listening' (đang nghe), 'speech' (đang có tiếng nói).
  static final state = ValueNotifier<String>('');

  static double _peak = 0; // âm lượng lớn nhất trong lượt nói (lọc tiếng ồn nền)
  static bool _gotLevel = false; // máy có báo mức âm lượng không (nhiều máy Samsung không báo)
  static String _partial = ''; // chữ nghe được gần nhất (giữ lại nếu kết quả cuối rỗng)
  static bool _delivered = true; // đã trả kết quả cuối cho lượt nghe này chưa
  static void Function(String, bool)? _onText;

  /// Lỗi nhận dạng gần nhất (vd. error_no_match, error_network, error_language_unavailable).
  static String lastError = '';

  /// Kết thúc lượt nghe: luôn trả về chữ đã nghe được (kể cả khi bộ nhận dạng dừng vì lỗi / im lặng).
  static void _finish([String? text]) {
    if (_delivered) return;
    _delivered = true;
    state.value = '';
    level.value = 0;
    final t = (text == null || text.isEmpty) ? _partial : text;
    _onText?.call(t, true);
  }

  /// Gợi ý cho người dùng theo lỗi nhận dạng.
  static String hint() {
    final e = lastError;
    if (e.contains('permission')) return 'App chưa được dùng micro: vào Cài đặt điện thoại → Ứng dụng → Học Trung Anh → Quyền → bật Micro.';
    if (e.contains('network') || e.contains('server')) return 'Nhận dạng giọng cần mạng (hoặc tải gói tiếng Trung ngoại tuyến của Google).';
    if (e.contains('language') || e.contains('not_supported')) {
      return 'Máy chưa có gói nhận dạng tiếng Trung: cài app "Google" + "Dịch vụ lời nói của Google", rồi vào Cài đặt → Quản lý chung → Nhận dạng giọng nói → tải tiếng Trung (Phổ thông).';
    }
    if (e.contains('busy')) return 'Micro đang bận, đợi 1 giây rồi bấm lại.';
    return 'Chưa nghe rõ: bấm mic, đợi chấm xanh rồi nói to, rõ, gần máy (cách 20–30 cm).';
  }

  static Future<bool> init() async {
    if (_ready) return true;
    _ready = await _s.initialize(
      onStatus: (st) {
        if (st == 'done' || st == 'notListening') {
          state.value = '';
          level.value = 0;
          // bộ nhận dạng dừng mà chưa có kết quả cuối → trả chữ nghe được
          Future.delayed(const Duration(milliseconds: 600), () => _finish());
        }
      },
      onError: (e) {
        lastError = e.errorMsg;
        state.value = '';
        level.value = 0;
        _finish();
      },
    );
    if (_ready) {
      try {
        _locales = (await _s.locales()).map((l) => l.localeId.replaceAll('-', '_').toLowerCase()).toSet();
      } catch (_) {}
    }
    return _ready;
  }

  static bool get listening => _s.isListening;

  /// Chọn ngôn ngữ nhận dạng; máy không có tiếng Trung Đài Loan / HK thì dùng tiếng Trung đại lục.
  static String _localeFor(String lang) {
    if (lang != 'zh') return 'en_US';
    final want = Store.i.voice.locale.replaceAll('-', '_');
    if (_locales.isEmpty || _locales.contains(want.toLowerCase())) return want;
    for (final c in ['zh_CN', 'cmn_Hans_CN', 'zh_Hans_CN', 'zh']) {
      if (_locales.contains(c.toLowerCase())) return c;
    }
    return 'zh_CN';
  }

  // từ đệm / tiếng ồn hay bị nhận nhầm
  static final _fillers = RegExp(r'^(嗯+|啊+|呃+|哦+|额+|唉+|uh+|um+|hmm+|ah+|er+)[，。,.!?！？\s]*$', caseSensitive: false);
  static final _fillerInside = RegExp(r'(^|[，。,\s])(嗯+|呃+|额+|um+|uh+)(?=[，。,\s]|$)', caseSensitive: false);

  static String _clean(String t) {
    final s = Store.i;
    var out = t.trim();
    if (s.sttNoise >= 1) {
      out = out.replaceAll(_fillerInside, r'$1').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
      if (_fillers.hasMatch(out)) out = '';
    }
    return out;
  }

  /// [onText] nhận chữ đã lọc; isFinal = true khi bạn ngừng nói (sau [Store.sttPause] giây im lặng).
  static Future<bool> start(String lang, void Function(String text, bool isFinal) onText) async {
    if (!await init()) return false;
    final s = Store.i;
    if (_s.isListening) await _s.cancel();
    _peak = 0;
    _gotLevel = false;
    _partial = '';
    lastError = '';
    _delivered = false;
    _onText = onText;
    state.value = 'listening';
    // ngưỡng: Android trả mức âm khoảng -2..10 dB
    final minPeak = const [-99.0, 3.0, 5.5][s.sttNoise.clamp(0, 2)];
    final minConf = const [0.0, 0.35, 0.55][s.sttNoise.clamp(0, 2)];
    await _s.listen(
      localeId: _localeFor(lang),
      listenFor: const Duration(seconds: 60),
      pauseFor: Duration(milliseconds: (s.sttPause * 1000).round()),
      onSoundLevelChange: (db) {
        _gotLevel = true;
        if (db > _peak) _peak = db;
        level.value = ((db + 2) / 12).clamp(0.0, 1.0);
        if (db > minPeak) state.value = 'speech';
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        autoPunctuation: true,
      ),
      onResult: (SpeechRecognitionResult r) {
        var text = _clean(r.recognizedWords);
        if (!r.finalResult) {
          if (text.isNotEmpty) _partial = text;
          onText(text.isEmpty ? _partial : text, false);
          return;
        }
        // Lọc tiếng ồn chỉ với kết quả rất ngắn (1 chữ) — câu dài hơn là người nói thật.
        // Máy không báo mức âm lượng thì bỏ qua lọc theo âm lượng.
        final units = RegExp(r'[\u3400-\u9fff]').allMatches(text).length + text.split(RegExp(r'\s+')).where((w) => RegExp(r'[a-zA-Z]').hasMatch(w)).length;
        final conf = r.hasConfidenceRating ? r.confidence : 1.0;
        if (s.sttNoise > 0 && units <= 1 && ((_gotLevel && _peak < minPeak) || (conf > 0 && conf < minConf))) text = '';
        _finish(text);
      },
    );
    return true;
  }

  /// Dừng nghe và đợi kết quả cuối (tối đa 2,5 giây).
  static Future<void> stop() async {
    await _s.stop();
    for (var i = 0; i < 25 && !_delivered; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    _finish();
  }
}

/// Thanh hiển thị đang nghe / đang có tiếng nói + mức âm lượng micro.
class SttIndicator extends StatelessWidget {
  const SttIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Stt.state,
      builder: (_, st, __) {
        if (st.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            Icon(st == 'speech' ? Icons.graphic_eq : Icons.mic_none, size: 18, color: st == 'speech' ? const Color(0xFF2E8B3D) : const Color(0xFF8A8A93)),
            const SizedBox(width: 8),
            Text(st == 'speech' ? 'Đang nghe anh nói…' : 'Mời anh nói (im lặng ${Store.i.sttPause.toStringAsFixed(1)}s là tự dừng)',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5A5A63))),
            const SizedBox(width: 8),
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: Stt.level,
                builder: (_, v, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 5,
                    color: st == 'speech' ? const Color(0xFF2E8B3D) : const Color(0xFFB0B0B8),
                    backgroundColor: const Color(0xFFEDEDF0),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}
