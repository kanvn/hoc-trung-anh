import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Giọng AI chạy ngay trong điện thoại (Kokoro v1.1 tiếng Trung qua sherpa-onnx).
/// Tải mô hình 1 lần (~140 MB), sau đó đọc câu nào cũng được, không cần mạng, không cần key.
class LocalTts {
  LocalTts._();

  static const modelName = 'kokoro-int8-multi-lang-v1_1';
  static const url = 'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$modelName.tar.bz2';
  static const sizeMb = 140;

  // Danh sách giọng trong voices.bin (thứ tự cố định của mô hình): 0–2 tiếng Anh, 3–57 nữ, 58–102 nam.
  static const _zf = [
    1, 2, 3, 4, 5, 6, 7, 8, 17, 18, 19, 21, 22, 23, 24, 26, 27, 28, 32, 36, 38, 39, 40, 42, 43, 44, 46, 47, 48, 49, 51, 59, 60, 67, //
    70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 83, 84, 85, 86, 87, 88, 90, 92, 93, 94, 99,
  ];
  static const _zm = [
    9, 10, 11, 12, 13, 14, 15, 16, 20, 25, 29, 30, 31, 33, 34, 35, 37, 41, 45, 50, 52, 53, 54, 55, 56, 57, 58, 61, 62, 63, 64, 65, //
    66, 68, 69, 80, 81, 82, 89, 91, 95, 96, 97, 98, 100,
  ];

  /// sid -> tên hiển thị
  static Map<int, String> get femaleVoices => {for (var i = 0; i < _zf.length; i++) 3 + i: 'Nữ ${i + 1} (zf_${_zf[i].toString().padLeft(3, '0')})'};
  static Map<int, String> get maleVoices => {for (var i = 0; i < _zm.length; i++) 58 + i: 'Nam ${i + 1} (zm_${_zm[i].toString().padLeft(3, '0')})'};
  static bool isMale(int sid) => sid >= 58;
  static const defaultFemale = 3, defaultMale = 58;

  /// Chọn giọng cho 1 nhân vật theo giới tính, mỗi nhân vật 1 giọng khác nhau (ổn định theo tên).
  static int pick(String gender, String seed) {
    final list = gender == 'm' ? maleVoices.keys.toList() : femaleVoices.keys.toList();
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return list[h % list.length];
  }

  static Future<Directory> _base() async => getApplicationSupportDirectory();
  static Future<String> _modelDir() async => '${(await _base()).path}/$modelName';

  static bool? _readyCache;
  static Future<bool> isReady() async {
    if (_readyCache == true) return true;
    final d = await _modelDir();
    final ok = await File('$d/model.int8.onnx').exists() && await File('$d/voices.bin').exists() && await File('$d/tokens.txt').exists();
    _readyCache = ok;
    return ok;
  }

  /// Tải + giải nén mô hình. Tải dở (mất mạng, tắt app) thì lần sau TẢI TIẾP, không tải lại từ đầu.
  static Future<void> download(void Function(double p, String label) onProgress, bool Function() cancelled) async {
    if (await isReady()) {
      onProgress(1, 'Đã có sẵn trên máy');
      return;
    }
    final base = await _base();
    final tmp = File('${base.path}/$modelName.tar.bz2');
    final client = http.Client();
    try {
      final have = await tmp.exists() ? await tmp.length() : 0;
      final req = http.Request('GET', Uri.parse(url));
      if (have > 0) req.headers['Range'] = 'bytes=$have-';
      final res = await client.send(req);
      if (res.statusCode == 416) {
        // đã tải đủ từ lần trước
      } else if (res.statusCode == 200 || res.statusCode == 206) {
        final append = res.statusCode == 206;
        final total = (res.contentLength ?? sizeMb * 1048576) + (append ? have : 0);
        final sink = tmp.openWrite(mode: append ? FileMode.append : FileMode.write);
        var got = append ? have : 0;
        try {
          await for (final chunk in res.stream) {
            if (cancelled()) throw Exception('Đã tạm dừng — lần sau bấm tải sẽ tải tiếp phần còn lại');
            sink.add(chunk);
            got += chunk.length;
            onProgress(got / total * 0.85,
                '${append && got == have ? 'Tải tiếp' : 'Đang tải'} ${(got / 1048576).toStringAsFixed(0)} / ${(total / 1048576).toStringAsFixed(0)} MB');
          }
        } finally {
          await sink.close();
        }
      } else {
        throw Exception('Tải lỗi ${res.statusCode}');
      }
    } finally {
      client.close();
    }
    await _extract(tmp.path, onProgress);
  }

  /// Nhập mô hình từ file .tar.bz2 có sẵn trong máy (vd. đã tải bằng trình duyệt, hoặc giữ lại từ lần trước).
  static Future<void> importFile(String path, void Function(double p, String label) onProgress) async {
    await _extract(path, onProgress, deleteAfter: false);
  }

  static Future<void> _extract(String src, void Function(double p, String label) onProgress, {bool deleteAfter = true}) async {
    onProgress(0.88, 'Đang giải nén (1–3 phút, đừng tắt app)…');
    final dst = (await _base()).path;
    try {
      await Isolate.run(() => extractFileToDisk(src, dst));
    } catch (e) {
      // file hỏng → xoá để lần sau tải lại sạch
      if (deleteAfter) {
        try {
          await File(src).delete();
        } catch (_) {}
      }
      throw Exception('Giải nén lỗi (file tải chưa đủ hoặc hỏng): $e');
    }
    if (deleteAfter) {
      try {
        await File(src).delete();
      } catch (_) {}
    }
    _readyCache = null;
    if (!await isReady()) throw Exception('Giải nén xong nhưng thiếu file mô hình');
    onProgress(1, 'Xong!');
  }

  /// Phần đã tải dở (MB), để hiện "tải tiếp".
  static Future<int> partialMb() async {
    final f = File('${(await _base()).path}/$modelName.tar.bz2');
    return await f.exists() ? (await f.length()) ~/ 1048576 : 0;
  }

  static Future<void> deleteModel({bool keepAudio = false}) async {
    await _stop();
    final d = Directory(await _modelDir());
    if (await d.exists()) await d.delete(recursive: true);
    final c = Directory('${(await _base()).path}/ltts');
    if (!keepAudio && await c.exists()) await c.delete(recursive: true);
    _readyCache = false;
  }

  static Future<int> sizeOnDisk() async {
    final d = Directory(await _modelDir());
    if (!await d.exists()) return 0;
    var n = 0;
    await for (final f in d.list(recursive: true)) {
      if (f is File) n += await f.length();
    }
    return n;
  }

  // ---------- Isolate chạy mô hình (khởi động 1 lần, giữ lại) ----------
  static SendPort? _worker;
  static Isolate? _iso;
  static Completer<void>? _starting;
  static final _pending = <int, Completer<String>>{};
  static int _id = 0;

  static Future<void> _start() async {
    if (_worker != null) return;
    if (_starting != null) return _starting!.future;
    final c = _starting = Completer<void>();
    final d = await _modelDir();
    final rp = ReceivePort();
    _iso = await Isolate.spawn(_entry, [rp.sendPort, d]);
    rp.listen((m) {
      if (m is SendPort) {
        _worker = m;
      } else if (m is List && m.isNotEmpty && m[0] == 'ready') {
        if (!c.isCompleted) c.complete();
      } else if (m is List && m[0] == 'init-error') {
        if (!c.isCompleted) c.completeError(Exception('Không mở được giọng offline: ${m[1]}'));
        _stop();
      } else if (m is List && m[0] == 'done') {
        _pending.remove(m[1])?.complete(m[2] as String);
      } else if (m is List && m[0] == 'error') {
        _pending.remove(m[1])?.completeError(Exception('${m[2]}'));
      }
    });
    try {
      await c.future;
    } finally {
      _starting = null;
    }
  }

  static Future<void> _stop() async {
    _iso?.kill(priority: Isolate.immediate);
    _iso = null;
    _worker = null;
    for (final p in _pending.values) {
      if (!p.isCompleted) p.completeError(Exception('Đã dừng'));
    }
    _pending.clear();
  }

  static void _entry(List args) {
    final main = args[0] as SendPort;
    final d = args[1] as String;
    final rp = ReceivePort();
    main.send(rp.sendPort);
    sherpa.OfflineTts? tts;
    try {
      sherpa.initBindings();
      tts = sherpa.OfflineTts(sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          kokoro: sherpa.OfflineTtsKokoroModelConfig(
            model: '$d/model.int8.onnx',
            voices: '$d/voices.bin',
            tokens: '$d/tokens.txt',
            lexicon: '$d/lexicon-us-en.txt,$d/lexicon-zh.txt',
            dataDir: Directory('$d/espeak-ng-data').existsSync() ? '$d/espeak-ng-data' : '',
          ),
          numThreads: Platform.numberOfProcessors >= 6 ? 4 : 2,
        ),
        ruleFsts: '$d/phone-zh.fst,$d/date-zh.fst,$d/number-zh.fst',
        maxNumSentences: 2,
      ));
      main.send(['ready', tts.numSpeakers]);
    } catch (e) {
      main.send(['init-error', '$e']);
      return;
    }
    rp.listen((m) {
      if (m is! List) return;
      final id = m[0] as int;
      try {
        final a = tts!.generate(text: m[1] as String, sid: m[2] as int, speed: (m[3] as num).toDouble());
        sherpa.writeWave(filename: m[4] as String, samples: a.samples, sampleRate: a.sampleRate);
        main.send(['done', id, m[4]]);
      } catch (e) {
        main.send(['error', id, '$e']);
      }
    });
  }

  static int _fnv(String s) {
    var h = 0xcbf29ce484222325;
    for (final c in utf8.encode(s)) {
      h ^= c;
      h = (h * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return h;
  }

  /// Đọc câu thành file WAV (có lưu đệm). speed: 1.0 = bình thường.
  static Future<File> synth(String text, {required int sid, double speed = 1.0}) async {
    final dir = Directory('${(await _base()).path}/ltts');
    if (!await dir.exists()) await dir.create(recursive: true);
    final sp = (speed * 20).round() / 20; // gom tốc độ gần nhau để dùng lại file
    final f = File('${dir.path}/${_fnv('$sid|$sp|$text').toRadixString(16)}.wav');
    if (await f.exists() && await f.length() > 100) return f;
    await _start();
    final id = ++_id;
    final c = _pending[id] = Completer<String>();
    _worker!.send([id, text, sid, sp, f.path]);
    await c.future.timeout(const Duration(minutes: 2));
    return f;
  }

  /// Tách câu dài thành đoạn ngắn (theo dấu câu) để đọc được ngay đoạn đầu.
  static List<String> chunks(String text) {
    final parts = <String>[];
    final b = StringBuffer();
    for (final ch in text.split('')) {
      b.write(ch);
      final hard = '。！？!?；;\n'.contains(ch);
      final soft = '，,、：:'.contains(ch) && b.length >= 14;
      if (hard || soft) {
        if (b.toString().trim().isNotEmpty) parts.add(b.toString().trim());
        b.clear();
      }
    }
    if (b.toString().trim().isNotEmpty) parts.add(b.toString().trim());
    // gộp mẩu quá ngắn vào đoạn trước
    final out = <String>[];
    for (final p in parts) {
      if (out.isNotEmpty && p.length < 4) {
        out[out.length - 1] += p;
      } else {
        out.add(p);
      }
    }
    return out.isEmpty ? [text] : out;
  }

  /// Khởi động sẵn mô hình (gọi khi mở app để lần đọc đầu nhanh hơn).
  static Future<void> warmUp({int? sid, String? sample}) async {
    if (await isReady()) {
      try {
        await _start();
        // tạo sẵn câu nghe thử → bấm "Nghe thử" phát ngay
        if (sid != null && sample != null) {
          for (final c in chunks(sample)) {
            await synth(c, sid: sid);
          }
        }
      } catch (_) {}
    }
  }
}
