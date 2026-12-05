import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'data.dart';

/// Icon nét vẽ từ SVG (khớp bản thiết kế).
class SIcon extends StatelessWidget {
  final String paths;
  final Color color;
  final double size;
  const SIcon(this.paths, {super.key, this.color = C.ink, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$hex" '
      'stroke-width="2" stroke-linecap="round" stroke-linejoin="round">$paths</svg>',
      width: size,
      height: size,
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: color == Colors.white ? const BorderSide(color: C.line) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Đọc to bằng giọng máy (TTS) theo ngôn ngữ.
class Speaker {
  Speaker._();
  static final FlutterTts _tts = FlutterTts();
  static Future<void> say(String text, {required String lang, double rate = 0.45, double pitch = 1.0, bool wait = false}) async {
    await _tts.stop();
    await _tts.awaitSpeakCompletion(wait);
    await _tts.setLanguage(lang == 'zh' ? 'zh-CN' : 'en-US');
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    await _tts.speak(text);
  }
}

class SpeakButton extends StatelessWidget {
  final String text;
  final String lang;
  final double size;
  const SpeakButton(this.text, {super.key, required this.lang, this.size = 40});
  @override
  Widget build(BuildContext context) {
    final red = lang == 'zh';
    return SizedBox(
      width: size,
      height: size,
      child: IconButton(
        tooltip: 'Nghe phát âm',
        style: IconButton.styleFrom(backgroundColor: red ? C.redBg : C.blueBg),
        onPressed: () => Speaker.say(text, lang: lang),
        icon: SIcon(Ico.speaker, color: red ? C.red : C.blue, size: size * 0.5),
      ),
    );
  }
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

class BackHeader extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? trailing;
  final bool showBack;
  const BackHeader(this.title, {super.key, this.sub, this.trailing, this.showBack = false});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      if (showBack)
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: IconButton.outlined(
            tooltip: 'Quay lại',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.chevron_left),
          ),
        ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
      ),
      if (trailing != null) trailing!,
    ]);
  }
}
