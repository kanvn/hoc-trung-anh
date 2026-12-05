import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'gemini.dart';

// ---------- Màu & icon ----------
class C {
  static const bg = Color(0xFFF7F6F2);
  static const ink = Color(0xFF1B1B1F);
  static const muted = Color(0xFF5B5B66);
  static const line = Color(0xFFE6E3DA);
  static const red = Color(0xFFC8372D);
  static const redBg = Color(0xFFFBEAE8);
  static const blue = Color(0xFF2457C5);
  static const blueBg = Color(0xFFE6EDFA);
  static const green = Color(0xFF1F6B47);
  static const greenBg = Color(0xFFE3F2EA);
  static const amber = Color(0xFF8A5300);
  static const amberBg = Color(0xFFFDF1DE);
}

/// Đường vẽ icon (SVG 24x24, nét) — giống bản thiết kế.
class Ico {
  static const home = '<path d="M3 11l9-7 9 7v9H3z"/><path d="M9 20v-6h6v6"/>';
  static const cards = '<rect x="3" y="6" width="14" height="14" rx="2"/><path d="M7 3h12a2 2 0 012 2v12"/>';
  static const chat = '<path d="M4 5h16v11H9l-5 4z"/><path d="M8 10h8M8 13h5"/>';
  static const mic = '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0014 0M12 18v3"/>';
  static const headphones = '<path d="M4 15v-3a8 8 0 0116 0v3"/><rect x="3" y="14" width="5" height="7" rx="2"/><rect x="16" y="14" width="5" height="7" rx="2"/>';
  static const grid = '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>';
  static const spark = '<path d="M12 3l1.8 4.6L18 9l-4.2 1.4L12 15l-1.8-4.6L6 9l4.2-1.4z"/><path d="M19 15l.8 2 2 .8-2 .8-.8 2-.8-2-2-.8 2-.8z"/>';
  static const flame = '<path d="M12 2c1 4 5 5 5 10a5 5 0 01-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-3-1-5 1-9z"/>';
  static const note = '<path d="M6 3h10l3 3v15H6z"/><path d="M15 3v4h4M9 12h7M9 16h5"/>';
  static const speaker = '<path d="M4 9v6h4l5 4V5L8 9z"/><path d="M16 9a4 4 0 010 6M19 6a8 8 0 010 12"/>';
  static const send = '<path d="M4 12l16-8-6 16-2-7z"/>';
  static const key = '<circle cx="8" cy="15" r="4"/><path d="M11 12l9-9M17 6l3 3M15 8l2 2"/>';
  static const gear = '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1"/>';
  static const pen = '<path d="M12 20h9"/><path d="M16.5 3.5a2 2 0 013 3L7 19l-4 1 1-4z"/>';
  // Chủ đề
  static const office = '<path d="M4 21V5l8-2v18M12 8h8v13"/><path d="M7 8h2M7 12h2M7 16h2M15 12h2M15 16h2M2 21h20"/>';
  static const sales = '<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8.5" r="1.5"/><path d="M11 15l3-3"/>';
  static const factory = '<path d="M3 21V10l6 4V10l6 4V6l6 4v11z"/><path d="M17 6V2h3v6"/><path d="M7 17h2M12 17h2M17 17h2"/>';
  static const shoe = '<path d="M2 17h20v3H2z"/><path d="M2 17l1.5-10 5 2.5 3 3.5 6.5 1.5A3.5 3.5 0 0122 17"/><path d="M9 10l1.5-1.5M11 12l1.5-1.5"/>';
  static const fabric = '<ellipse cx="7" cy="8" rx="4" ry="5"/><path d="M7 3h12M7 13h12v-10"/><path d="M5 6l4 4M4 9l3 3M19 13v8"/>';
  static const food = '<path d="M3 12h18a9 9 0 01-18 0z"/><path d="M14 3l-3 8M19 3l-5 8"/>';
  static const solvent = '<path d="M9 3h6M10 3v6l-5 9a2 2 0 002 3h10a2 2 0 002-3l-5-9V3"/><path d="M7 15h10"/>';
  static const qa = '<path d="M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z"/><path d="M8.5 12l2.5 2.5 4.5-5"/>';
}

class Topic {
  final String id, name, zh, en, icon, hint;
  final Color color, bg;
  const Topic(this.id, this.name, this.zh, this.en, this.icon, this.color, this.bg, this.hint);
}

const topics = <Topic>[
  Topic('office', 'Công ty · văn phòng', '公司', 'Office', Ico.office, Color(0xFF1D4AA8), Color(0xFFE6EDFA),
      'văn phòng, phòng ban, họp, email, báo cáo, nhân sự'),
  Topic('sales', 'Bán hàng · báo giá', '销售', 'Sales', Ico.sales, Color(0xFF8A5300), Color(0xFFFDF1DE),
      'báo giá, đơn hàng, giao hàng, thanh toán, đàm phán với khách'),
  Topic('production', 'Sản xuất · chuyền', '生产', 'Production', Ico.factory, Color(0xFF5B4A9E), Color(0xFFEEEAF8),
      'chuyền sản xuất, năng suất, máy móc, kế hoạch, tồn kho'),
  Topic('shoes', 'Giày · da · đế', '鞋类', 'Footwear', Ico.shoe, Color(0xFFA12A21), Color(0xFFFBEAE8),
      'mũ giày, đế, keo, da, phom, mẫu, đóng gói giày'),
  Topic('textile', 'Vải · dệt may', '面料', 'Textile', Ico.fabric, Color(0xFF1C6E75), Color(0xFFE6F3F4),
      'vải, sợi, nhuộm, độ bền màu, co rút, may'),
  Topic('food', 'Thực phẩm · tiếp khách', '食品', 'Food', Ico.food, Color(0xFF1F6B47), Color(0xFFE3F2EA),
      'món ăn, ăn uống tiếp khách, an toàn thực phẩm, nhà hàng'),
  Topic('solvent', 'Dung môi · hoá chất', '溶剂', 'Solvents', Ico.solvent, Color(0xFF7A2E8E), Color(0xFFF4ECF7),
      'dung môi, keo, MSDS/SDS, RSL, VOC, lưu kho hoá chất, an toàn'),
  Topic('qa', 'Lab · QA/QC · ISO', '质检', 'Quality', Ico.qa, Color(0xFF3A3A44), Color(0xFFEDEDF0),
      'phòng lab, test vật liệu, kiểm hàng, AQL, ISO, báo cáo test'),
];

Topic topicById(String id) => topics.firstWhere((t) => t.id == id, orElse: () => topics.first);

// ---------- Thẻ từ ----------
class VCard {
  String id, lang, topic, term, reading, vi, other, ex, exVi;
  double ef;
  int interval, reps, due;
  VCard({
    required this.id,
    required this.lang,
    required this.topic,
    required this.term,
    this.reading = '',
    this.vi = '',
    this.other = '',
    this.ex = '',
    this.exVi = '',
    this.ef = 2.5,
    this.interval = 0,
    this.reps = 0,
    int? due,
  }) : due = due ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id, 'lang': lang, 'topic': topic, 'term': term, 'reading': reading, 'vi': vi,
        'other': other, 'ex': ex, 'exVi': exVi, 'ef': ef, 'interval': interval, 'reps': reps, 'due': due,
      };

  factory VCard.fromJson(Map<String, dynamic> j) => VCard(
        id: j['id'], lang: j['lang'], topic: j['topic'] ?? 'office', term: j['term'],
        reading: j['reading'] ?? '', vi: j['vi'] ?? '', other: j['other'] ?? '', ex: j['ex'] ?? '',
        exVi: j['exVi'] ?? '', ef: (j['ef'] ?? 2.5).toDouble(), interval: j['interval'] ?? 0,
        reps: j['reps'] ?? 0, due: j['due'],
      );

  /// Tạo thẻ từ JSON Gemini trả về.
  static VCard fromAi(Map<String, dynamic> w, String lang, String topic) {
    final term = (w['term'] ?? '').toString().trim();
    return VCard(
      id: '$lang:$term',
      lang: lang,
      topic: topic,
      term: term,
      reading: (w['reading'] ?? '').toString(),
      vi: (w['vi'] ?? '').toString(),
      other: (w['other'] ?? '').toString(),
      ex: (w['ex'] ?? '').toString(),
      exVi: (w['exVi'] ?? '').toString(),
    );
  }
}

// Bộ từ khởi đầu (để app dùng được ngay cả khi chưa có key)
final _seed = <VCard>[
  VCard(id: 'zh:鞋面', lang: 'zh', topic: 'shoes', term: '鞋面', reading: 'xiémiàn', vi: 'Mũ giày (phần trên của giày)', other: 'shoe upper', ex: '这个鞋面的颜色和样品不一样。', exVi: 'Màu mũ giày này khác với mẫu.'),
  VCard(id: 'zh:鞋底', lang: 'zh', topic: 'shoes', term: '鞋底', reading: 'xiédǐ', vi: 'Đế giày', other: 'outsole', ex: '鞋底开胶了。', exVi: 'Đế giày bị bong keo rồi.'),
  VCard(id: 'zh:样品', lang: 'zh', topic: 'sales', term: '样品', reading: 'yàngpǐn', vi: 'Hàng mẫu', other: 'sample', ex: '样品什么时候寄出？', exVi: 'Khi nào gửi mẫu đi?'),
  VCard(id: 'zh:报价', lang: 'zh', topic: 'sales', term: '报价', reading: 'bàojià', vi: 'Báo giá', other: 'quotation', ex: '请给我最新的报价。', exVi: 'Vui lòng gửi tôi báo giá mới nhất.'),
  VCard(id: 'zh:出货', lang: 'zh', topic: 'sales', term: '出货', reading: 'chūhuò', vi: 'Xuất hàng', other: 'ship goods', ex: '这批货下周出货。', exVi: 'Lô hàng này tuần sau xuất.'),
  VCard(id: 'zh:生产线', lang: 'zh', topic: 'production', term: '生产线', reading: 'shēngchǎnxiàn', vi: 'Chuyền sản xuất', other: 'production line', ex: '这条生产线每天可以做三千双鞋。', exVi: 'Chuyền này mỗi ngày làm được 3.000 đôi.'),
  VCard(id: 'zh:面料', lang: 'zh', topic: 'textile', term: '面料', reading: 'miànliào', vi: 'Vải (nguyên liệu)', other: 'fabric', ex: '这种面料容易褪色。', exVi: 'Loại vải này dễ phai màu.'),
  VCard(id: 'zh:溶剂', lang: 'zh', topic: 'solvent', term: '溶剂', reading: 'róngjì', vi: 'Dung môi', other: 'solvent', ex: '溶剂要放在通风的地方。', exVi: 'Dung môi phải để nơi thông gió.'),
  VCard(id: 'zh:测试报告', lang: 'zh', topic: 'qa', term: '测试报告', reading: 'cèshì bàogào', vi: 'Báo cáo thử nghiệm', other: 'test report', ex: '测试报告明天给你。', exVi: 'Mai gửi anh báo cáo test.'),
  VCard(id: 'zh:会议', lang: 'zh', topic: 'office', term: '会议', reading: 'huìyì', vi: 'Cuộc họp', other: 'meeting', ex: '下午两点开会议。', exVi: '2 giờ chiều họp.'),
  VCard(id: 'zh:干杯', lang: 'zh', topic: 'food', term: '干杯', reading: 'gānbēi', vi: 'Cạn ly', other: 'cheers', ex: '为我们的合作干杯！', exVi: 'Cạn ly vì sự hợp tác của chúng ta!'),
  VCard(id: 'en:upper', lang: 'en', topic: 'shoes', term: 'upper', reading: '/ˈʌpər/', vi: 'Mũ giày', other: '鞋面', ex: 'The upper color does not match the approved sample.', exVi: 'Màu mũ giày không khớp mẫu đã duyệt.'),
  VCard(id: 'en:quotation', lang: 'en', topic: 'sales', term: 'quotation', reading: '/kwoʊˈteɪʃn/', vi: 'Báo giá', other: '报价', ex: 'Please send us your latest quotation.', exVi: 'Vui lòng gửi báo giá mới nhất.'),
  VCard(id: 'en:lead time', lang: 'en', topic: 'production', term: 'lead time', reading: '/ˈliːd taɪm/', vi: 'Thời gian sản xuất/giao', other: '交期', ex: 'The lead time is 45 days after PO.', exVi: 'Thời gian giao là 45 ngày sau PO.'),
  VCard(id: 'en:colorfastness', lang: 'en', topic: 'textile', term: 'colorfastness', reading: '/ˈkʌlərfæstnəs/', vi: 'Độ bền màu', other: '色牢度', ex: 'The fabric failed the colorfastness to rubbing test.', exVi: 'Vải không đạt test độ bền màu ma sát.'),
  VCard(id: 'en:solvent', lang: 'en', topic: 'solvent', term: 'solvent', reading: '/ˈsɑːlvənt/', vi: 'Dung môi', other: '溶剂', ex: 'Store solvents in a ventilated area.', exVi: 'Lưu dung môi ở khu vực thông gió.'),
  VCard(id: 'en:non-conformity', lang: 'en', topic: 'qa', term: 'non-conformity', reading: '/ˌnɑːn kənˈfɔːrməti/', vi: 'Điểm không phù hợp', other: '不符合项', ex: 'The auditor raised two minor non-conformities.', exVi: 'Chuyên gia đánh giá nêu 2 điểm không phù hợp nhỏ.'),
];

// ---------- Kho dữ liệu ----------
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  late SharedPreferences _p;
  File? _notebook;

  String apiKey = '';
  String model = 'gemini-2.5-flash';
  String lang = 'zh'; // zh | en
  String hskLevel = 'HSK 4';
  String enLevel = 'B1 (trung cấp)';
  bool dailyLesson = true;
  List<String> extraModels = [];
  List<VCard> cards = [];
  List<String> mistakes = [];
  List<int> speakScores = [];
  Map<String, dynamic> lessons = {}; // key: 'yyyy-mm-dd|lang'
  int streak = 0;
  String lastStudy = '';
  Map<String, int> activity = {}; // 'yyyy-mm-dd' -> số lượt học
  String examDate = ''; // ngày thi HSK / IELTS (yyyy-mm-dd)
  int dailyGoal = 30; // lượt học / ngày
  bool showPinyin = true;

  // điều hướng
  int tab = 0;
  String chatTopic = 'sales';
  List<Map<String, String>> speakQueue = [];

  Gemini get ai => Gemini(apiKey, model);
  String get langName => lang == 'zh' ? 'tiếng Trung' : 'tiếng Anh';
  String get level => lang == 'zh' ? hskLevel : enLevel;

  static String today() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    apiKey = _p.getString('apiKey') ?? '';
    model = _p.getString('model') ?? model;
    lang = _p.getString('lang') ?? 'zh';
    hskLevel = _p.getString('hsk') ?? hskLevel;
    enLevel = _p.getString('enLevel') ?? enLevel;
    dailyLesson = _p.getBool('daily') ?? true;
    extraModels = _p.getStringList('extraModels') ?? [];
    mistakes = _p.getStringList('mistakes') ?? [];
    speakScores = (_p.getStringList('speak') ?? []).map(int.parse).toList();
    streak = _p.getInt('streak') ?? 0;
    lastStudy = _p.getString('lastStudy') ?? '';
    activity = Map<String, int>.from(jsonDecode(_p.getString('activity') ?? '{}'));
    examDate = _p.getString('examDate') ?? '';
    dailyGoal = _p.getInt('dailyGoal') ?? 30;
    showPinyin = _p.getBool('showPinyin') ?? true;
    final raw = _p.getString('cards');
    if (raw == null) {
      cards = List.of(_seed);
    } else {
      cards = (jsonDecode(raw) as List).map((e) => VCard.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    lessons = jsonDecode(_p.getString('lessons') ?? '{}');
    try {
      final dir = await getApplicationDocumentsDirectory();
      _notebook = File('${dir.path}/so_tay.md');
      if (!await _notebook!.exists()) {
        await _notebook!.writeAsString('# Sổ tay học Trung – Anh\n\nAI tự bồi thêm từ mới, lỗi sai và câu mẫu mỗi ngày.\n');
      }
    } catch (_) {}
    await _saveCards();
  }

  Future<void> _saveCards() => _p.setString('cards', jsonEncode(cards.map((c) => c.toJson()).toList()));

  Future<void> saveSettings({bool notify = true}) async {
    await _p.setString('apiKey', apiKey);
    await _p.setString('model', model);
    await _p.setString('hsk', hskLevel);
    await _p.setString('enLevel', enLevel);
    await _p.setBool('daily', dailyLesson);
    await _p.setStringList('extraModels', extraModels);
    await _p.setString('examDate', examDate);
    await _p.setInt('dailyGoal', dailyGoal);
    await _p.setBool('showPinyin', showPinyin);
    if (notify) notifyListeners();
  }

  void refresh() => notifyListeners();

  void setLang(String l) {
    lang = l;
    _p.setString('lang', l);
    notifyListeners();
  }

  void go(int t) {
    tab = t;
    notifyListeners();
  }

  // ----- Thẻ -----
  List<VCard> dueCards() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final l = cards.where((c) => c.lang == lang && c.due <= now).toList();
    l.sort((a, b) => a.due.compareTo(b.due));
    return l;
  }

  int countTopic(String t) => cards.where((c) => c.lang == lang && c.topic == t).length;
  int learnedTopic(String t) => cards.where((c) => c.lang == lang && c.topic == t && c.reps > 0).length;

  /// Thêm thẻ mới, trả về số thẻ thật sự mới.
  Future<int> addCards(List<VCard> list) async {
    var n = 0;
    for (final c in list) {
      if (c.term.isEmpty) continue;
      if (cards.any((x) => x.id == c.id)) continue;
      cards.add(c);
      n++;
    }
    await _saveCards();
    notifyListeners();
    return n;
  }

  /// Chấm thẻ theo SM-2. grade: 0 quên, 1 khó, 2 nhớ, 3 dễ
  Future<void> review(VCard c, int grade) async {
    final q = [1, 3, 4, 5][grade];
    if (q < 3) {
      c.reps = 0;
      c.interval = 0;
      c.due = DateTime.now().add(Duration(minutes: grade == 0 ? 1 : 10)).millisecondsSinceEpoch;
      if (grade == 0) await addMistake('${c.term} (${c.reading}) = ${c.vi}');
    } else {
      c.reps += 1;
      if (c.reps == 1) {
        c.interval = grade == 3 ? 4 : 1;
      } else if (c.reps == 2) {
        c.interval = grade == 3 ? 8 : 4;
      } else {
        c.interval = (c.interval * c.ef).round();
      }
      c.due = DateTime.now().add(Duration(days: c.interval)).millisecondsSinceEpoch;
    }
    c.ef = (c.ef + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02))).clamp(1.3, 2.8).toDouble();
    await _saveCards();
    await markStudied();
  }

  String nextLabel(VCard c, int grade) {
    if (grade == 0) return '1 phút';
    if (grade == 1) return '10 phút';
    if (c.reps == 0) return grade == 3 ? '4 ngày' : '1 ngày';
    if (c.reps == 1) return grade == 3 ? '8 ngày' : '4 ngày';
    return '${(c.interval * c.ef).round()} ngày';
  }

  // ----- Lỗi sai, điểm nói, streak -----
  Future<void> addMistake(String m) async {
    mistakes.insert(0, m);
    if (mistakes.length > 40) mistakes = mistakes.sublist(0, 40);
    await _p.setStringList('mistakes', mistakes);
    await appendNotebook('- ❌ Sai: $m');
  }

  Future<void> addSpeakScore(int s) async {
    speakScores.add(s);
    if (speakScores.length > 30) speakScores = speakScores.sublist(speakScores.length - 30);
    await _p.setStringList('speak', speakScores.map((e) => '$e').toList());
    await markStudied();
  }

  int get avgSpeak =>
      speakScores.isEmpty ? 0 : (speakScores.reduce((a, b) => a + b) / speakScores.length).round();

  int get todayCount => activity[today()] ?? 0;

  int? get daysToExam {
    if (examDate.isEmpty) return null;
    final d = DateTime.tryParse(examDate);
    if (d == null) return null;
    final now = DateTime.now();
    return DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  /// Ghi 1 lượt học (thẻ, nghe, nói, chat…) + cập nhật chuỗi ngày.
  Future<void> markStudied([int n = 1]) async {
    final t = today();
    activity[t] = (activity[t] ?? 0) + n;
    if (activity.length > 400) {
      final keys = activity.keys.toList()..sort();
      for (final k in keys.take(activity.length - 400)) {
        activity.remove(k);
      }
    }
    await _p.setString('activity', jsonEncode(activity));
    if (lastStudy == t) {
      notifyListeners();
      return;
    }
    final y = DateTime.now().subtract(const Duration(days: 1));
    final ys = '${y.year}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
    streak = lastStudy == ys ? streak + 1 : 1;
    lastStudy = t;
    await _p.setInt('streak', streak);
    await _p.setString('lastStudy', t);
    notifyListeners();
  }

  int get shownStreak {
    if (lastStudy == today()) return streak;
    final y = DateTime.now().subtract(const Duration(days: 1));
    final ys = '${y.year}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
    return lastStudy == ys ? streak : 0;
  }

  // ----- Sổ tay .md -----
  Future<void> appendNotebook(String md) async {
    final f = _notebook;
    if (f == null) return;
    final content = await f.readAsString();
    final head = '\n## ${today()}\n';
    final add = content.contains(head) ? '$md\n' : '$head$md\n';
    await f.writeAsString(add, mode: FileMode.append);
  }

  Future<String> readNotebook() async => _notebook == null ? '' : await _notebook!.readAsString();
  String? get notebookPath => _notebook?.path;

  // ----- Bài học AI hằng ngày -----
  Map<String, dynamic>? todayLesson() => lessons['${today()}|$lang'] as Map<String, dynamic>?;

  Future<Map<String, dynamic>> generateLesson() async {
    final recent = mistakes.take(10).join('; ');
    final isZh = lang == 'zh';
    final prompt = '''
Bạn là giáo viên ${isZh ? 'tiếng Trung (giản thể, có pinyin)' : 'tiếng Anh'} cho người Việt tên Kan, làm quản lý chất lượng / lab / tuân thủ hoá chất ở nhà máy giày – vải tại Việt Nam, thường làm việc với khách Trung Quốc, Đài Loan và khách nước ngoài.
Trình độ: $level.
Hãy soạn bài học hôm nay (${today()}), chọn 1 tình huống công việc thực tế trong các mảng: công ty, bán hàng, sản xuất, giày, vải, thực phẩm/tiếp khách, dung môi/hoá chất, lab/QA/ISO.
${recent.isEmpty ? '' : 'Ưu tiên ôn lại các lỗi gần đây: $recent'}
Trả về JSON đúng mẫu:
{"title":"tên bài bằng tiếng Việt","topic":"một trong: office|sales|production|shoes|textile|food|solvent|qa",
"words":[{"term":"${isZh ? 'chữ Hán' : 'từ tiếng Anh'}","reading":"${isZh ? 'pinyin có dấu' : 'phiên âm IPA'}","vi":"nghĩa tiếng Việt","other":"${isZh ? 'nghĩa tiếng Anh' : 'nghĩa tiếng Trung'}","ex":"câu ví dụ","exVi":"dịch câu ví dụ"}] (đúng 8 từ),
"dialogue":[{"who":"A hoặc B","text":"câu","reading":"${isZh ? 'pinyin' : ''}","vi":"dịch"}] (6-8 câu),
"speaking":[{"text":"câu để luyện nói","reading":"${isZh ? 'pinyin' : ''}","vi":"dịch"}] (đúng 3 câu)}''';
    final j = Map<String, dynamic>.from(await ai.askJson(prompt));
    final topic = (j['topic'] ?? 'office').toString();
    final words = (j['words'] as List? ?? []).map((w) => VCard.fromAi(Map<String, dynamic>.from(w), lang, topic)).toList();
    await addCards(words);
    lessons['${today()}|$lang'] = j;
    // chỉ giữ 14 bài gần nhất
    if (lessons.length > 14) {
      final keys = lessons.keys.toList()..sort();
      for (final k in keys.take(lessons.length - 14)) {
        lessons.remove(k);
      }
    }
    await _p.setString('lessons', jsonEncode(lessons));
    final md = StringBuffer('### Bài AI (${isZh ? '中文' : 'English'}): ${j['title']}\n');
    for (final w in words) {
      md.writeln('- **${w.term}** ${w.reading} — ${w.vi} / ${w.other}  \n  _${w.ex}_ — ${w.exVi}');
    }
    await appendNotebook(md.toString());
    notifyListeners();
    return j;
  }

  /// Nhờ AI tạo thêm từ cho 1 chủ đề
  Future<int> generateTopicWords(Topic t, {int n = 10}) async {
    final isZh = lang == 'zh';
    final existing = cards.where((c) => c.lang == lang && c.topic == t.id).map((c) => c.term).join(', ');
    final prompt = '''
Tạo $n từ/cụm từ ${isZh ? 'tiếng Trung giản thể' : 'tiếng Anh'} hay dùng trong công việc chủ đề "${t.name}" (${t.hint}) ở nhà máy giày – vải Việt Nam. Trình độ: $level.
Không lặp các từ đã có: $existing
Trả về JSON: [{"term":"","reading":"${isZh ? 'pinyin có dấu' : 'IPA'}","vi":"nghĩa tiếng Việt","other":"${isZh ? 'tiếng Anh' : 'tiếng Trung'}","ex":"câu ví dụ trong ngữ cảnh nhà máy","exVi":"dịch"}]''';
    final j = await ai.askJson(prompt);
    final list = (j as List).map((w) => VCard.fromAi(Map<String, dynamic>.from(w), lang, t.id)).toList();
    final n2 = await addCards(list);
    final md = StringBuffer('### Từ mới chủ đề ${t.name}\n');
    for (final w in list) {
      md.writeln('- **${w.term}** ${w.reading} — ${w.vi} / ${w.other}');
    }
    await appendNotebook(md.toString());
    return n2;
  }
}
