import 'package:speech_to_text/speech_to_text.dart';
import 'data.dart';

/// Nhận dạng giọng nói (dùng bộ nhận dạng sẵn của Android / iOS).
class Stt {
  Stt._();
  static final SpeechToText _s = SpeechToText();
  static bool _ready = false;

  static Future<bool> init() async {
    if (_ready) return true;
    _ready = await _s.initialize();
    return _ready;
  }

  static bool get listening => _s.isListening;

  static Future<bool> start(String lang, void Function(String text, bool isFinal) onText) async {
    if (!await init()) return false;
    await _s.listen(
      localeId: lang == 'zh' ? Store.i.voice.locale.replaceAll('-', '_') : 'en_US',
      onResult: (r) => onText(r.recognizedWords, r.finalResult),
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
    );
    return true;
  }

  static Future<void> stop() => _s.stop();
}
