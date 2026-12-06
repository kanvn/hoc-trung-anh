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

  static Future<bool> init() async {
    if (_ready) return true;
    _ready = await _s.initialize(
      onStatus: (st) {
        if (st == 'done' || st == 'notListening') {
          state.value = '';
          level.value = 0;
        }
      },
      onError: (_) {
        state.value = '';
        level.value = 0;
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
    _peak = 0;
    state.value = 'listening';
    // ngưỡng: Android trả mức âm khoảng -2..10 dB
    final minPeak = const [-99.0, 3.0, 5.5][s.sttNoise.clamp(0, 2)];
    final minConf = const [0.0, 0.35, 0.55][s.sttNoise.clamp(0, 2)];
    await _s.listen(
      localeId: _localeFor(lang),
      listenFor: const Duration(seconds: 60),
      pauseFor: Duration(milliseconds: (s.sttPause * 1000).round()),
      onSoundLevelChange: (db) {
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
        if (r.finalResult) {
          // lọc tiếng ồn: bỏ kết quả khi tiếng quá nhỏ (ồn nền) hoặc máy không chắc chắn
          final conf = r.hasConfidenceRating ? r.confidence : 1.0;
          if (s.sttNoise > 0 && (_peak < minPeak || (conf > 0 && conf < minConf))) text = '';
          state.value = '';
          level.value = 0;
        }
        onText(text, r.finalResult);
      },
    );
    return true;
  }

  static Future<void> stop() async {
    await _s.stop();
    state.value = '';
    level.value = 0;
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
