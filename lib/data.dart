import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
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
  static const iso = '<circle cx="12" cy="9" r="6"/><path d="M9 14l-2 7 5-3 5 3-2-7"/><path d="M9.5 9l2 2 3-3.5"/>';
  static const plastic = '<path d="M10 2h4v3l2 3v12a2 2 0 01-2 2h-4a2 2 0 01-2-2V8l2-3z"/><path d="M8 12h8M8 16h8"/>';
  static const bag = '<path d="M6 8h12l1 13H5z"/><path d="M9 8V6a3 3 0 016 0v2"/><path d="M9 13h6"/>';
  static const accessory = '<circle cx="7" cy="7" r="3"/><path d="M6 6h.01M8 8h.01"/><path d="M14 3v18M12 6h4M12 10h4M12 14h4M12 18h4"/>';
  static const audit = '<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4V2h6v2"/><path d="M8 11l2 2 4-4M8 17h8"/>';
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
  Topic('iso', 'Hệ thống ISO · tuân thủ', '体系认证', 'ISO systems', Ico.iso, Color(0xFF2B5C8A), Color(0xFFE5EEF7),
      'ISO 9001, 14001, 45001, 17025, đánh giá nội bộ, đánh giá chứng nhận, CAPA, kiểm soát tài liệu, rủi ro, hồ sơ, BSCI/Higg/ZDHC'),
  Topic('audit', 'Kiểm xưởng · audit nhà máy', '验厂', 'Factory audit', Ico.audit, Color(0xFF6B3E1F), Color(0xFFF6ECE4),
      'kiểm xưởng của khách / brand, an toàn PCCC, lao động, giờ làm, hồ sơ, đi xưởng, phát hiện lỗi, kế hoạch khắc phục'),
  Topic('sell_fabric', 'Bán vải', '卖面料', 'Selling fabric', Ico.fabric, Color(0xFF16707A), Color(0xFFE3F3F4),
      'chào bán vải, mẫu vải, thành phần, khổ, định lượng, màu, MOQ, giá theo mét/yard, thời gian giao, test vải'),
  Topic('sell_food', 'Bán thực phẩm', '卖食品', 'Selling food', Ico.food, Color(0xFF2E7D32), Color(0xFFE6F4E7),
      'chào bán thực phẩm, nông sản, hạn sử dụng, đóng gói, chứng nhận HACCP/ISO 22000, giá sỉ, vận chuyển lạnh'),
  Topic('plastic', 'Nhựa · bao bì nhựa', '塑料', 'Plastics', Ico.plastic, Color(0xFF00838F), Color(0xFFE0F4F6),
      'hạt nhựa, PVC/PE/PP/TPU, ép phun, bao bì nhựa, độ dày, màu, test REACH/RoHS, báo giá theo kg'),
  Topic('bags', 'Túi xách · ba lô', '箱包', 'Bags', Ico.bag, Color(0xFF8E3B5E), Color(0xFFF7E8EF),
      'túi xách, ba lô, vali, vải/da, khoá kéo, quai, đường may, chịu lực, mẫu, đơn hàng, kiểm hàng túi'),
  Topic('sell_shoes', 'Bán giày', '卖鞋', 'Selling shoes', Ico.shoe, Color(0xFFB23A2E), Color(0xFFFBEAE8),
      'chào bán giày, size, form, màu, chất liệu, giá FOB, MOQ, mẫu chào, khách đặt hàng, đổi trả'),
  Topic('accessory', 'Phụ kiện · nguyên phụ liệu', '辅料', 'Trims & accessories', Ico.accessory, Color(0xFF6A4C93), Color(0xFFF0EBF7),
      'khoá kéo, nút, nhãn, dây, khoen, móc, chỉ, băng dính, mút, phụ liệu giày và may mặc, test phụ liệu'),
  Topic('hsk', 'Từ vựng HSK 1–9', '汉语水平', 'HSK', Ico.cards, Color(0xFFC8372D), Color(0xFFFBEAE8),
      'từ vựng chuẩn HSK 3.0, giao tiếp hằng ngày'),
];

// ---------- Bộ từ HSK 3.0 có sẵn (offline, nguồn: complete-hsk-vocabulary, MIT) ----------
class HskWord {
  final String s, t, p, en;
  final int level; // 1–6, 7 = HSK 7–9
  const HskWord(this.s, this.t, this.p, this.en, this.level);
  String term(bool trad) => trad ? t : s;
}

String hskLevelName(int l) => l >= 7 ? 'HSK 7–9' : 'HSK $l';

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

// ---------- Giọng đọc ----------
/// Giọng: vùng (cn = Trung Quốc đại lục / tw = Đài Loan), giới tính, độ tuổi.
class VoiceProfile {
  final String region, gender, age; // cn|tw · f|m · child|young|adult|old
  const VoiceProfile(this.region, this.gender, this.age);

  factory VoiceProfile.parse(String s, [VoiceProfile fallback = const VoiceProfile('cn', 'f', 'young')]) {
    final p = s.split('-');
    if (p.length != 3) return fallback;
    return VoiceProfile(p[0], p[1], p[2]);
  }
  String get code => '$region-$gender-$age';
  String get key => '$region-$gender';
  String get locale => const {'tw': 'zh-TW', 'hk': 'zh-HK'}[region] ?? 'zh-CN';

  /// Cao độ giọng: nữ cao hơn nam, trẻ em cao nhất, người già trầm hơn.
  /// Chỉnh cao độ rất nhẹ theo tuổi (chỉnh mạnh làm giọng máy bị rè).
  double get pitch => const {'child': 1.12, 'young': 1.03, 'adult': 1.0, 'old': 0.95}[age] ?? 1.0;

  /// Bù nhẹ khi máy không có giọng đúng giới tính.
  double get genderShift => gender == 'f' ? 1.06 : 0.92;

  /// Tốc độ: người già nói chậm hơn, thanh niên nhanh hơn chút.
  double get rateFactor => const {'child': 1.0, 'young': 1.05, 'adult': 1.0, 'old': 0.88}[age] ?? 1.0;

  String get label => '${regionNames[region]} · ${genderNames[gender]} · ${ageNames[age]}';

  static const regionNames = {'cn': 'Trung Quốc (đại lục)', 'tw': 'Đài Loan', 'hk': 'Hồng Kông (Quảng Đông)'};
  static const genderNames = {'f': 'Nữ', 'm': 'Nam'};
  static const ageNames = {'child': 'Trẻ em', 'young': 'Thanh niên', 'adult': 'Trung niên', 'old': 'Người già'};
}

// ---------- Mục tiêu mỗi chủ đề ----------
const wordTarget = 500; // từ flashcard / chủ đề
const newWordsPerDay = 20; // từ mới mở ra mỗi ngày / chủ đề

/// Nhóm từ xoay vòng để 500 từ phủ đủ mảng, không trùng.
const _wordGroups = [
  'danh từ: vật liệu, nguyên phụ liệu', 'danh từ: máy móc, dụng cụ, thiết bị', 'động từ: thao tác, công đoạn',
  'tính từ: chất lượng, tình trạng', 'lỗi, khuyết tật, sự cố', 'giấy tờ, chứng từ, báo cáo, tiêu chuẩn',
  'số đo, đơn vị, thông số kỹ thuật', 'chức danh, bộ phận, con người', 'giao tiếp: hỏi, yêu cầu, xác nhận',
  'an toàn, môi trường, tuân thủ', 'khẩu ngữ, thành ngữ hay nói ở chỗ làm', 'thời gian, kế hoạch, giao hàng, số lượng',
];

// ---------- Kho câu theo chủ đề ----------
const sentenceTarget = 500;

class Sentence {
  String id, lang, topic, text, reading, vi, other;
  bool known;
  int plays;
  Sentence({required this.id, required this.lang, required this.topic, required this.text, this.reading = '', this.vi = '', this.other = '', this.known = false, this.plays = 0});

  Map<String, dynamic> toJson() => {'id': id, 'lang': lang, 'topic': topic, 'text': text, 'reading': reading, 'vi': vi, 'other': other, 'known': known, 'plays': plays};
  factory Sentence.fromJson(Map<String, dynamic> j) => Sentence(
        id: '${j['id']}', lang: '${j['lang']}', topic: '${j['topic']}', text: '${j['text']}', reading: '${j['reading'] ?? ''}',
        vi: '${j['vi'] ?? ''}', other: '${j['other'] ?? ''}', known: j['known'] == true, plays: (j['plays'] ?? 0) as int);

  static String norm(String t) => t.replaceAll(RegExp(r'[\s，。！？、,.!?；;：:“”"‘’()（）…-]'), '').toLowerCase();
}

/// Các tình huống xoay vòng để 500 câu không bị trùng ý.
const _situations = [
  'chào hỏi, giới thiệu bản thân và công ty', 'hỏi và trả lời thông tin cơ bản', 'đưa ra yêu cầu, đề nghị lịch sự',
  'báo cáo vấn đề, sự cố', 'thương lượng, mặc cả', 'xác nhận, hẹn lịch, nhắc hạn', 'xin lỗi và giải thích lý do',
  'gọi điện thoại, nhắn WeChat', 'viết email, văn bản ngắn', 'số lượng, giá, ngày giờ, đơn vị đo',
  'so sánh, đánh giá chất lượng', 'hướng dẫn quy trình từng bước', 'an toàn, quy định, tuân thủ', 'cảm ơn, khen, kết thúc cuộc nói chuyện',
  'khẩu ngữ đời thường hay gặp', 'họp hành, trình bày ý kiến', 'đồng ý, từ chối khéo', 'hỏi lại khi chưa hiểu, xin nói chậm',
  'tình huống gấp, khẩn cấp', 'tán gẫu, giữ quan hệ với khách / đồng nghiệp',
];

// ---------- Kho dữ liệu ----------
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  late SharedPreferences _p;
  SharedPreferences get prefs => _p;
  File? _notebook;

  // AI: mỗi nhà cung cấp có key + model riêng
  String provider = 'gemini';
  Map<String, String> keys = {};
  Map<String, String> models = {};
  Map<String, List<String>> modelLists = {};
  String get apiKey => keys[provider] ?? '';
  set apiKey(String v) => keys[provider] = v;
  String get model => models[provider] ?? providerById(provider).models.first;
  set model(String v) => models[provider] = v;
  List<String> get extraModels => modelLists[provider] ?? const [];
  set extraModels(List<String> v) => modelLists[provider] = v;
  AiProvider get aiProvider => providerById(provider);

  // Tài khoản: mỗi người học có tiến độ riêng trên cùng máy
  List<Map<String, String>> profiles = [];
  String pid = 'default';
  String get name => profiles.firstWhere((p) => p['id'] == pid, orElse: () => {'name': 'Kan'})['name'] ?? 'Kan';
  String _k(String key) => pid == 'default' ? key : 'p_${pid}_$key';
  String _f(String file) => pid == 'default' ? file : file.replaceFirst('.', '_$pid.');

  String tutorName = 'A Lý'; // tên gọi của AI gia sư
  bool traditional = false; // chữ phồn thể
  String customBaseUrl = ''; // địa chỉ API cho nhà cung cấp "Tuỳ chỉnh"
  String get zhScript => traditional ? 'phồn thể' : 'giản thể';

  /// Gợi ý vùng miền + kiểu chữ đưa vào prompt.
  String get regionHint {
    if (lang != 'zh') return '';
    final script = 'Viết chữ Hán $zhScript.';
    switch (voiceRegion) {
      case 'tw':
        return '$script Dùng từ ngữ, cách nói của người Đài Loan.';
      case 'hk':
        return '$script Người nói là người Hồng Kông: tiếng Phổ thông kiểu Hồng Kông, có thể chen ít từ Quảng Đông thông dụng (giải thích nghĩa).';
      default:
        return '$script Dùng tiếng Phổ thông chuẩn Trung Quốc đại lục.';
    }
  }

  // Giọng đọc
  String voiceRegion = 'cn', voiceGender = 'f', voiceAge = 'young';
  double voiceSpeed = 1.0;
  double voicePitch = 1.0; // <1 trầm, >1 bổng
  // Chat nhóm (máy chủ Apps Script trên Drive của chủ)
  String chatUrl = '', chatCode = '', chatName = '', chatRole = '';
  bool chatShowVi = true, chatSendVi = false;
  double sttPause = 2.0; // ngừng nói bao nhiêu giây thì tự dừng nghe
  int sttNoise = 1; // lọc tiếng ồn: 0 tắt, 1 vừa, 2 mạnh
  bool offlineMode = false; // không gọi AI (dùng dữ liệu có sẵn)
  bool useAiCache = true; // có giọng AI đã tải trước thì dùng (offline)
  String aiCacheSource = 'gemini';
  bool naturalVoice = true; // giữ cao độ gốc của giọng máy (không rè)
  String voiceSource = 'device'; // device | local (AI offline) | gemini | openai
  int localVoice = 3; // giọng AI offline đang chọn (3–57 nữ, 58–102 nam)
  Map<String, String> aiVoice = {'gemini': 'Kore', 'openai': 'nova'};
  Map<String, String> aiTtsModel = {'gemini': 'gemini-3.1-flash-tts-preview', 'openai': 'gpt-4o-mini-tts'};
  String voiceStyle = 'natural'; // kiểu nói cho giọng AI
  String voiceStyleCustom = '';
  double voiceVolume = 1.2; // >1 = khuếch đại (giọng AI)
  int voiceRepeat = 1; // đọc lặp 1–3 lần
  bool slowSplit = true; // nghe chậm: ngắt từng chữ
  String ttsEngine = ''; // engine TTS của máy (Android)
  bool reviewOnOpen = true; // mở app là vào ôn thẻ
  bool pinyinStrict = true; // chấm cả thanh điệu
  bool toneColor = true; // tô màu pinyin theo thanh
  int pinyinRight = 0, pinyinTotal = 0;
  Map<String, String> voiceNames = {}; // 'cn-f' -> 'tên giọng|locale'
  Map<String, String> personaVoices = {}; // tên nhân vật (hoặc 'tutor') -> 'cn-m-young'
  Map<String, String> avatars = {}; // nhân vật -> đường dẫn ảnh đại diện
  Map<String, int> charSid = {}; // nhân vật -> giọng AI offline riêng
  VoiceProfile get voice => VoiceProfile(voiceRegion, voiceGender, voiceAge);
  /// Giọng của gia sư AI (mặc định = giọng chung).
  VoiceProfile get tutorVoice => personaVoices['tutor'] != null ? VoiceProfile.parse(personaVoices['tutor']!, voice) : voice;

  /// Lưu ảnh đại diện cho nhân vật (copy vào thư mục app).
  Future<void> setAvatar(String key, String? srcPath) async {
    final old = avatars[key];
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    if (srcPath == null) {
      avatars.remove(key);
    } else {
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/avatars');
      if (!await dir.exists()) await dir.create(recursive: true);
      final safe = key.codeUnits.map((c) => c.toRadixString(16)).join();
      final f = await File(srcPath).copy('${dir.path}/${safe}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      avatars[key] = f.path;
    }
    await saveSettings();
  }

  // Kho câu & lịch sử ôn thẻ
  List<Sentence> sentences = [];
  List<List<dynamic>> reviewLog = []; // [cardId, grade 0-3, thời điểm ms]
  File? _sentFile, _logFile;
  String lang = 'zh'; // zh | en
  String hskLevel = 'HSK 4';
  String enLevel = 'B1 (trung cấp)';
  bool dailyLesson = true;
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

  Gemini get ai => Gemini(apiKey, model, aiProvider, provider == 'custom' ? customBaseUrl : '');
  String get langName => lang == 'zh' ? 'tiếng Trung' : 'tiếng Anh';
  String get level => lang == 'zh' ? hskLevel : enLevel;

  static String today() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> load() async {
    await loadPresetIndex();
    _p = await SharedPreferences.getInstance();
    provider = _p.getString('provider') ?? 'gemini';
    keys = Map<String, String>.from(jsonDecode(_p.getString('aiKeys') ?? '{}'));
    models = Map<String, String>.from(jsonDecode(_p.getString('aiModels') ?? '{}'));
    modelLists = (jsonDecode(_p.getString('aiModelLists') ?? '{}') as Map)
        .map((k, v) => MapEntry('$k', List<String>.from(v as List)));
    // chuyển dữ liệu bản cũ (chỉ có Gemini)
    final oldKey = _p.getString('apiKey');
    if (oldKey != null && oldKey.isNotEmpty) keys.putIfAbsent('gemini', () => oldKey);
    final oldModel = _p.getString('model');
    if (oldModel != null) models.putIfAbsent('gemini', () => oldModel);
    final oldList = _p.getStringList('extraModels');
    if (oldList != null) modelLists.putIfAbsent('gemini', () => oldList);
    voiceRegion = _p.getString('voiceRegion') ?? 'cn';
    voiceGender = _p.getString('voiceGender') ?? 'f';
    voiceAge = _p.getString('voiceAge') ?? 'young';
    voiceSpeed = _p.getDouble('voiceSpeed') ?? 1.0;
    voicePitch = (_p.getDouble('voicePitch') ?? 1.0).clamp(0.85, 1.15).toDouble();
    naturalVoice = _p.getBool('naturalVoice') ?? true;
    offlineMode = _p.getBool('offlineMode') ?? false;
    sttPause = _p.getDouble('sttPause') ?? 2.0;
    chatUrl = _p.getString('chatUrl') ?? '';
    chatCode = _p.getString('chatCode') ?? '';
    chatName = _p.getString('chatName') ?? '';
    chatRole = _p.getString('chatRole') ?? '';
    chatShowVi = _p.getBool('chatShowVi') ?? true;
    chatSendVi = _p.getBool('chatSendVi') ?? false;
    sttNoise = _p.getInt('sttNoise') ?? 1;
    useAiCache = _p.getBool('useAiCache') ?? true;
    aiCacheSource = _p.getString('aiCacheSource') ?? 'gemini';
    voiceSource = _p.getString('voiceSource') ?? 'device';
    localVoice = _p.getInt('localVoice') ?? 3;
    aiVoice = {...aiVoice, ...Map<String, String>.from(jsonDecode(_p.getString('aiVoice') ?? '{}'))};
    aiTtsModel = {...aiTtsModel, ...Map<String, String>.from(jsonDecode(_p.getString('aiTtsModel') ?? '{}'))};
    if ((aiTtsModel['gemini'] ?? '').contains('2.5-flash-preview-tts')) aiTtsModel['gemini'] = 'gemini-3.1-flash-tts-preview';
    voiceStyle = _p.getString('voiceStyle') ?? 'natural';
    voiceStyleCustom = _p.getString('voiceStyleCustom') ?? '';
    voiceVolume = _p.getDouble('voiceVolume') ?? 1.2;
    if (_p.getBool('volBoost') != true) {
      if (voiceVolume == 1.0) voiceVolume = 1.2; // mặc định mới: 120%
      _p.setBool('volBoost', true);
    }
    voiceRepeat = _p.getInt('voiceRepeat') ?? 1;
    slowSplit = _p.getBool('slowSplit') ?? true;
    ttsEngine = _p.getString('ttsEngine') ?? '';
    reviewOnOpen = _p.getBool('reviewOnOpen') ?? true;
    pinyinStrict = _p.getBool('pinyinStrict') ?? true;
    toneColor = _p.getBool('toneColor') ?? true;
    pinyinRight = _p.getInt('pinyinRight') ?? 0;
    pinyinTotal = _p.getInt('pinyinTotal') ?? 0;
    voiceNames = Map<String, String>.from(jsonDecode(_p.getString('voiceNames') ?? '{}'));
    personaVoices = Map<String, String>.from(jsonDecode(_p.getString('personaVoices') ?? '{}'));
    avatars = Map<String, String>.from(jsonDecode(_p.getString('avatars') ?? '{}'));
    charSid = (jsonDecode(_p.getString('charSid') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt()));
    tutorName = _p.getString('tutorName') ?? 'A Lý';
    traditional = _p.getBool('traditional') ?? false;
    customBaseUrl = _p.getString('customBaseUrl') ?? '';
    profiles = (jsonDecode(_p.getString('profiles') ?? '[]') as List).map((e) => Map<String, String>.from(e)).toList();
    if (profiles.isEmpty) profiles = [{'id': 'default', 'name': 'Kan'}];
    pid = _p.getString('pid') ?? 'default';
    if (!profiles.any((p) => p['id'] == pid)) pid = profiles.first['id']!;
    await _loadProfile();
  }

  /// Tải tiến độ học của tài khoản đang chọn.
  Future<void> _loadProfile() async {
    sentences = [];
    reviewLog = [];
    speakQueue = [];
    lang = _p.getString(_k('lang')) ?? 'zh';
    hskLevel = _p.getString(_k('hsk')) ?? hskLevel;
    enLevel = _p.getString(_k('enLevel')) ?? enLevel;
    dailyLesson = _p.getBool(_k('daily')) ?? true;
    mistakes = _p.getStringList(_k('mistakes')) ?? [];
    speakScores = (_p.getStringList(_k('speak')) ?? []).map(int.parse).toList();
    streak = _p.getInt(_k('streak')) ?? 0;
    lastStudy = _p.getString(_k('lastStudy')) ?? '';
    activity = Map<String, int>.from(jsonDecode(_p.getString(_k('activity')) ?? '{}'));
    examDate = _p.getString(_k('examDate')) ?? '';
    dailyGoal = _p.getInt(_k('dailyGoal')) ?? 30;
    showPinyin = _p.getBool(_k('showPinyin')) ?? true;
    final raw = _p.getString(_k('cards'));
    if (raw == null) {
      cards = _seed.map((c) => VCard.fromJson(c.toJson())).toList();
    } else {
      cards = (jsonDecode(raw) as List).map((e) => VCard.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    lessons = jsonDecode(_p.getString(_k('lessons')) ?? '{}');
    try {
      final dir = await getApplicationDocumentsDirectory();
      _notebook = File('${dir.path}/${_f('so_tay.md')}');
      if (!await _notebook!.exists()) {
        await _notebook!.writeAsString('# Sổ tay học Trung – Anh\n\nAI tự bồi thêm từ mới, lỗi sai và câu mẫu mỗi ngày.\n');
      }
      _sentFile = File('${dir.path}/${_f('kho_cau.json')}');
      if (await _sentFile!.exists()) {
        sentences = (jsonDecode(await _sentFile!.readAsString()) as List)
            .map((e) => Sentence.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      _logFile = File('${dir.path}/${_f('lich_su_the.json')}');
      if (await _logFile!.exists()) {
        reviewLog = (jsonDecode(await _logFile!.readAsString()) as List).map((e) => List<dynamic>.from(e)).toList();
      }
    } catch (_) {}
    await _saveCards();
  }

  Future<void> _saveCards() => _p.setString(_k('cards'), jsonEncode(cards.map((c) => c.toJson()).toList()));

  Future<void> saveSettings({bool notify = true}) async {
    await _p.setString('provider', provider);
    await _p.setString('aiKeys', jsonEncode(keys));
    await _p.setString('aiModels', jsonEncode(models));
    await _p.setString('aiModelLists', jsonEncode(modelLists));
    await _p.remove('apiKey');
    await _p.setString('voiceRegion', voiceRegion);
    await _p.setString('voiceGender', voiceGender);
    await _p.setString('voiceAge', voiceAge);
    await _p.setDouble('voiceSpeed', voiceSpeed);
    await _p.setDouble('voicePitch', voicePitch);
    await _p.setBool('naturalVoice', naturalVoice);
    await _p.setBool('offlineMode', offlineMode);
    await _p.setDouble('sttPause', sttPause);
    await _p.setString('chatUrl', chatUrl);
    await _p.setString('chatCode', chatCode);
    await _p.setString('chatName', chatName);
    await _p.setString('chatRole', chatRole);
    await _p.setBool('chatShowVi', chatShowVi);
    await _p.setBool('chatSendVi', chatSendVi);
    await _p.setInt('sttNoise', sttNoise);
    await _p.setBool('useAiCache', useAiCache);
    await _p.setString('aiCacheSource', aiCacheSource);
    await _p.setString('voiceSource', voiceSource);
    await _p.setInt('localVoice', localVoice);
    await _p.setString('aiVoice', jsonEncode(aiVoice));
    await _p.setString('aiTtsModel', jsonEncode(aiTtsModel));
    await _p.setString('voiceStyle', voiceStyle);
    await _p.setString('voiceStyleCustom', voiceStyleCustom);
    await _p.setDouble('voiceVolume', voiceVolume);
    await _p.setInt('voiceRepeat', voiceRepeat);
    await _p.setBool('slowSplit', slowSplit);
    await _p.setString('ttsEngine', ttsEngine);
    await _p.setBool('reviewOnOpen', reviewOnOpen);
    await _p.setBool('pinyinStrict', pinyinStrict);
    await _p.setBool('toneColor', toneColor);
    await _p.setString('voiceNames', jsonEncode(voiceNames));
    await _p.setString('personaVoices', jsonEncode(personaVoices));
    await _p.setString('avatars', jsonEncode(avatars));
    await _p.setString('charSid', jsonEncode(charSid));
    await _p.setString('tutorName', tutorName);
    await _p.setBool('traditional', traditional);
    await _p.setString('customBaseUrl', customBaseUrl);
    await _p.setString(_k('hsk'), hskLevel);
    await _p.setString(_k('enLevel'), enLevel);
    await _p.setBool(_k('daily'), dailyLesson);
    await _p.setString(_k('examDate'), examDate);
    await _p.setInt(_k('dailyGoal'), dailyGoal);
    await _p.setBool(_k('showPinyin'), showPinyin);
    if (notify) notifyListeners();
  }

  void refresh() => notifyListeners();

  // ----- Quản lý tài khoản -----
  Future<void> _saveProfiles() async {
    await _p.setString('profiles', jsonEncode(profiles));
    await _p.setString('pid', pid);
  }

  Future<void> switchProfile(String id) async {
    pid = id;
    await _saveProfiles();
    await _loadProfile();
    tab = 0;
    notifyListeners();
  }

  Future<void> addProfile(String n) async {
    final id = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    profiles.add({'id': id, 'name': n.trim().isEmpty ? 'Bạn mới' : n.trim()});
    await switchProfile(id);
  }

  Future<void> renameProfile(String n) async {
    for (final p in profiles) {
      if (p['id'] == pid) p['name'] = n.trim();
    }
    await _saveProfiles();
    notifyListeners();
  }

  Future<void> deleteProfile(String id) async {
    if (profiles.length <= 1 || id == pid) return;
    for (final key in _p.getKeys().where((k) => k.startsWith('p_${id}_')).toList()) {
      await _p.remove(key);
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      for (final f in ['so_tay.md', 'kho_cau.json', 'lich_su_the.json']) {
        final file = File('${dir.path}/${id == 'default' ? f : f.replaceFirst('.', '_$id.')}');
        if (await file.exists()) await file.delete();
      }
    } catch (_) {}
    profiles.removeWhere((p) => p['id'] == id);
    await _saveProfiles();
    notifyListeners();
  }

  void setLang(String l) {
    lang = l;
    _p.setString(_k('lang'), l);
    notifyListeners();
  }

  /// Mở tab ôn thẻ nếu bật "Ôn tập mỗi khi mở app" và có thẻ đến hạn.
  bool openReviewIfDue() {
    if (!reviewOnOpen || dueCards().isEmpty) return false;
    go(1);
    return true;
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
  Future<void> deleteCard(VCard c) async {
    cards.removeWhere((x) => x.id == c.id);
    await _saveCards();
    notifyListeners();
  }

  Future<void> moveCard(VCard c, String topic) async {
    c.topic = topic;
    await _saveCards();
    notifyListeners();
  }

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
    reviewLog.add([c.id, grade, DateTime.now().millisecondsSinceEpoch]);
    if (reviewLog.length > 30000) reviewLog = reviewLog.sublist(reviewLog.length - 30000);
    await _saveLog();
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
    await _p.setStringList(_k('mistakes'), mistakes);
    await appendNotebook('- ❌ Sai: $m');
  }

  Future<void> addSpeakScore(int s) async {
    speakScores.add(s);
    if (speakScores.length > 30) speakScores = speakScores.sublist(speakScores.length - 30);
    await _p.setStringList(_k('speak'), speakScores.map((e) => '$e').toList());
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
    await _p.setString(_k('activity'), jsonEncode(activity));
    if (lastStudy == t) {
      notifyListeners();
      return;
    }
    final y = DateTime.now().subtract(const Duration(days: 1));
    final ys = '${y.year}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
    streak = lastStudy == ys ? streak + 1 : 1;
    lastStudy = t;
    await _p.setInt(_k('streak'), streak);
    await _p.setString(_k('lastStudy'), t);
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

  /// Pinyin tự động (offline) theo bộ từ HSK + thẻ: "测试报告" -> "cèshì bàogào".
  String autoPinyin(String text) {
    if (hsk.isEmpty) return '';
    final out = StringBuffer();
    for (final t in segmentOffline(text)) {
      final p = '${t['p']}';
      if (p.isNotEmpty) {
        if (out.isNotEmpty) out.write(' ');
        out.write(p);
      } else {
        final w = '${t['w']}'.trim();
        // dấu câu Trung → dấu câu Latin, bỏ chữ Hán không tra được
        final punct = w.replaceAll('，', ',').replaceAll('。', '.').replaceAll('？', '?').replaceAll('！', '!').replaceAll(RegExp(r'[\u3400-\u9fff]'), '');
        out.write(punct);
      }
    }
    return out.toString().trim();
  }

  Map<String, String> _withPinyin(Map<String, String> m) {
    if (lang == 'zh' && (m['reading'] ?? '').isEmpty) return {...m, 'reading': autoPinyin(m['text'] ?? '')};
    return m;
  }

  /// Có dùng AI được không (có key và không bật chế độ offline).
  bool get aiOn => apiKey.isNotEmpty && !offlineMode;

  /// Câu mẫu có sẵn trên máy (kho câu, câu ví dụ trong thẻ, bài học cũ) — không cần AI.
  List<Map<String, String>> offlineSentences(String topic, int n) {
    final rnd = Random();
    final pool = <Map<String, String>>[
      for (final x in sentences)
        if (x.lang == lang && (topic.isEmpty || x.topic == topic)) {'text': x.text, 'reading': x.reading, 'vi': x.vi, 'topic': x.topic},
      for (final c in cards)
        if (c.lang == lang && c.ex.isNotEmpty && (topic.isEmpty || c.topic == topic)) {'text': c.ex, 'reading': '', 'vi': c.exVi, 'topic': c.topic},
      for (final l in lessons.values)
        if (l is Map)
          for (final sp in (l['speaking'] as List? ?? []))
            if (sp is Map) {'text': '${sp['text']}', 'reading': '${sp['reading'] ?? ''}', 'vi': '${sp['vi'] ?? ''}', 'topic': '${l['topic'] ?? topic}'},
    ];
    if (pool.isEmpty && topic.isNotEmpty) return offlineSentences('', n);
    pool.shuffle(rnd);
    return pool.take(n).map(_withPinyin).toList();
  }

  /// Hội thoại mẫu có sẵn (từ bài học cũ, hoặc ghép câu trong kho) — dùng cho hội thoại offline.
  List<Map<String, String>> offlineDialogue(String topic) {
    final rnd = Random();
    final ds = [
      for (final l in lessons.values)
        if (l is Map && (l['dialogue'] as List? ?? []).length >= 4) l,
      // bài nghe AI đã tạo cũng là hội thoại liền mạch
      for (final l in savedOf('listening'))
        if ((l['lines'] as List? ?? []).length >= 4 && '${l['lang'] ?? lang}' == lang) {...l, 'dialogue': l['lines']},
    ]..shuffle(rnd);
    final pick = ds.where((l) => '${l['topic']}' == topic).firstOrNull ?? ds.firstOrNull;
    if (pick != null) {
      return [
        for (final d in pick['dialogue'] as List)
          if (d is Map) _withPinyin({'text': '${d['text']}', 'reading': '${d['reading'] ?? ''}', 'vi': '${d['vi'] ?? ''}'})
      ];
    }
    return [for (final x in offlineSentences(topic, 8)) x];
  }

  /// Bài học hằng ngày không cần AI: 8 từ HSK mới đúng trình độ + hội thoại / câu luyện nói có sẵn.
  Future<Map<String, dynamic>> offlineLesson() async {
    await ensureHsk();
    final m = RegExp(r'\d').firstMatch(hskLevel);
    final lv = (m == null ? 3 : int.parse(m.group(0)!)).clamp(1, 7);
    var words = hskOf(lv).where((w) => !hskAdded(w)).take(8).toList();
    if (words.length < 8) words = [...words, ...hskOf((lv + 1).clamp(1, 7)).where((w) => !hskAdded(w)).take(8 - words.length)];
    final dia = offlineDialogue('');
    final j = <String, dynamic>{
      'title': 'Bài offline ${hskLevelName(lv)}: ${words.take(3).map((w) => w.term(traditional)).join('、')}…',
      'topic': 'hsk',
      'offline': true,
      'words': [
        for (final w in words) {'term': w.term(traditional), 'reading': w.p, 'vi': w.en, 'other': w.en, 'ex': '', 'exVi': ''}
      ],
      'dialogue': [
        for (var k = 0; k < dia.length && k < 8; k++) {'who': k.isEven ? 'A' : 'B', ...dia[k]}
      ],
      'speaking': offlineSentences('', 10),
    };
    await addCards([for (final w in (j['words'] as List)) VCard.fromAi(Map<String, dynamic>.from(w), 'zh', 'hsk')]);
    lessons['${today()}|$lang'] = j;
    await _p.setString(_k('lessons'), jsonEncode(lessons));
    await appendNotebook('### Bài offline: ${j['title']}\n${words.map((w) => '- **${w.term(traditional)}** ${w.p} — ${w.en}').join('\n')}');
    notifyListeners();
    return j;
  }

  Future<Map<String, dynamic>> generateLesson() async {
    if (!aiOn && lang == 'zh') return offlineLesson();
    final recent = mistakes.take(10).join('; ');
    final isZh = lang == 'zh';
    final prompt = '''
Bạn là giáo viên ${isZh ? 'tiếng Trung (chữ $zhScript, có pinyin)' : 'tiếng Anh'} cho người Việt tên $name, làm quản lý chất lượng / lab / tuân thủ hoá chất ở nhà máy giày – vải tại Việt Nam, thường làm việc với khách Trung Quốc, Đài Loan và khách nước ngoài.
Trình độ: $level. $regionHint
Hãy soạn bài học hôm nay (${today()}), chọn 1 tình huống công việc thực tế trong các mảng: công ty, bán hàng, sản xuất, giày, vải, thực phẩm/tiếp khách, dung môi/hoá chất, lab/QA/ISO.
${recent.isEmpty ? '' : 'Ưu tiên ôn lại các lỗi gần đây: $recent'}
Trả về JSON đúng mẫu:
{"title":"tên bài bằng tiếng Việt","topic":"một trong: office|sales|production|shoes|textile|food|solvent|qa",
"words":[{"term":"${isZh ? 'chữ Hán' : 'từ tiếng Anh'}","reading":"${isZh ? 'pinyin có dấu' : 'phiên âm IPA'}","vi":"nghĩa tiếng Việt","other":"${isZh ? 'nghĩa tiếng Anh' : 'nghĩa tiếng Trung'}","ex":"câu ví dụ","exVi":"dịch câu ví dụ"}] (đúng 8 từ),
"dialogue":[{"who":"A hoặc B","text":"câu","reading":"${isZh ? 'pinyin' : ''}","vi":"dịch"}] (6-8 câu),
"speaking":[{"text":"câu để luyện nói","reading":"${isZh ? 'pinyin' : ''}","vi":"dịch"}] (đúng 10 câu, dễ đến khó)}''';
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
    await _p.setString(_k('lessons'), jsonEncode(lessons));
    final md = StringBuffer('### Bài AI (${isZh ? '中文' : 'English'}): ${j['title']}\n');
    for (final w in words) {
      md.writeln('- **${w.term}** ${w.reading} — ${w.vi} / ${w.other}  \n  _${w.ex}_ — ${w.exVi}');
    }
    await appendNotebook(md.toString());
    notifyListeners();
    return j;
  }

  // ----- Bộ từ soạn sẵn (offline, không cần AI): assets/words/<chủ đề>.tsv -----
  Map<String, int> presetIndex = {};
  Future<void> loadPresetIndex() async {
    try {
      presetIndex = Map<String, int>.from(jsonDecode(await rootBundle.loadString('assets/words/index.json')));
    } catch (_) {
      presetIndex = {};
    }
  }

  int presetCount(String topic) => lang == 'zh' ? (presetIndex[topic] ?? 0) : 0;

  /// Số từ soạn sẵn của chủ đề chưa có trong flashcard.
  int presetMissing(String topic) {
    final n = presetCount(topic);
    if (n == 0) return 0;
    final have = cards.where((c) => c.lang == 'zh' && c.topic == topic).length;
    return (n - have).clamp(0, n).toInt();
  }

  /// Nạp từ soạn sẵn của chủ đề vào flashcard (bỏ từ đã có). Mở dần [newWordsPerDay] từ / ngày.
  Future<int> loadPresetWords(Topic t) async {
    if (lang != 'zh') return 0;
    String raw;
    try {
      raw = await rootBundle.loadString('assets/words/${t.id}.tsv');
    } catch (_) {
      return 0;
    }
    final mine = cards.where((c) => c.lang == 'zh' && c.topic == t.id).toList();
    final ids = cards.map((c) => c.id).toSet();
    final list = <VCard>[];
    for (final line in raw.split('\n')) {
      final p = line.split('\t');
      if (p.length < 6 || p[0].isEmpty) continue;
      final c = VCard(id: 'zh:${p[0]}', lang: 'zh', topic: t.id, term: p[0], reading: p[1], vi: p[2], other: p[3], ex: p[4], exVi: p[5]);
      if (!ids.add(c.id)) continue;
      list.add(c);
    }
    _stagger(mine, list);
    return addCards(list);
  }

  /// Rải lịch từ mới: tiếp nối sau ngày mở từ mới xa nhất của chủ đề, mỗi ngày [newWordsPerDay] từ.
  void _stagger(List<VCard> mine, List<VCard> list) {
    final now = DateTime.now();
    final today0 = DateTime(now.year, now.month, now.day);
    var startDay = 0, inDay = mine.where((c) => c.reps == 0 && !DateTime.fromMillisecondsSinceEpoch(c.due).isAfter(now)).length;
    for (final c in mine.where((c) => c.reps == 0)) {
      final d = DateTime.fromMillisecondsSinceEpoch(c.due).difference(today0).inDays;
      if (d > startDay) {
        startDay = d;
        inDay = 0;
      }
      if (d == startDay && d > 0) inDay++;
    }
    for (final c in list) {
      if (inDay >= newWordsPerDay) {
        startDay++;
        inDay = 0;
      }
      c.due = startDay == 0 ? now.millisecondsSinceEpoch : today0.add(Duration(days: startDay, hours: 5)).millisecondsSinceEpoch;
      inDay++;
    }
  }

  /// AI tạo thêm [n] từ cho 1 chủ đề (tối đa [wordTarget] từ / chủ đề). Trả về số từ mới.
  /// Từ mới được rải lịch: mỗi ngày [newWordsPerDay] từ / chủ đề, để flashcard không dồn một lúc.
  Future<int> generateTopicWords(Topic t, {int n = 25}) async {
    final isZh = lang == 'zh';
    final mine = cards.where((c) => c.lang == lang && c.topic == t.id).toList();
    if (mine.length >= wordTarget) return 0;
    n = n.clamp(1, wordTarget - mine.length);
    final batch = mine.length ~/ 25;
    final group = _wordGroups[batch % _wordGroups.length];
    final stage = mine.length < 150
        ? 'từ cơ bản, hay dùng nhất (~HSK 1–3)'
        : mine.length < 350
            ? 'từ trung cấp, chuyên môn thường gặp (~HSK 3–5)'
            : 'từ nâng cao, thuật ngữ chuyên sâu, thành ngữ / khẩu ngữ (~HSK 5–6)';
    final existing = mine.map((c) => c.term).join('、');
    final prompt = """
Tạo đúng $n từ / cụm từ ${isZh ? 'tiếng Trung chữ $zhScript' : 'tiếng Anh'} cho bộ flashcard $wordTarget từ, chủ đề "${t.name}" (${t.hint}) ở nhà máy giày – vải Việt Nam. $regionHint
Đợt ${batch + 1}/${wordTarget ~/ 25}. Nhóm từ đợt này: $group. Mức độ: $stage. Người học trình độ $level.
Từ phải dùng thật trong công việc; KHÔNG lặp bất kỳ từ nào đã có: $existing
Trả về JSON: {"items":[{"term":"","reading":"${isZh ? 'pinyin có dấu' : 'IPA'}","vi":"nghĩa tiếng Việt","other":"${isZh ? 'tiếng Anh' : 'tiếng Trung chữ $zhScript'}","ex":"câu ví dụ ngắn trong ngữ cảnh nhà máy","exVi":"dịch"}]}""";
    final j = await ai.askJson(prompt, temperature: 0.8);
    final seen = mine.map((c) => c.term.trim()).toSet();
    final list = <VCard>[];
    for (final w in Gemini.asList(j)) {
      if (w is! Map) continue;
      final c = VCard.fromAi(Map<String, dynamic>.from(w), lang, t.id);
      if (c.term.isEmpty || !seen.add(c.term.trim())) continue;
      if (mine.length + list.length >= wordTarget) break;
      list.add(c);
    }
    _stagger(mine, list);
    final added = await addCards(list);
    if (list.isNotEmpty) {
      final md = StringBuffer('### Từ mới chủ đề ${t.name} (${mine.length + added}/$wordTarget)\n');
      for (final w in list) {
        md.writeln('- **${w.term}** ${w.reading} — ${w.vi} / ${w.other}');
      }
      await appendNotebook(md.toString());
    }
    return added;
  }

  // ----- Bộ từ HSK (offline) -----
  List<HskWord> hsk = [];
  final Map<String, HskWord> _hskMap = {};
  Future<void>? _hskLoading;

  Future<void> ensureHsk() => _hskLoading ??= () async {
        try {
          final raw = await rootBundle.loadString('assets/hsk.json');
          hsk = [
            for (final e in jsonDecode(raw) as List)
              HskWord('${e[0]}', '${e[1]}', '${e[2]}', '${e[3]}', e[4] as int)
          ];
          for (final w in hsk) {
            _hskMap.putIfAbsent(w.s, () => w);
            _hskMap.putIfAbsent(w.t, () => w);
          }
          notifyListeners();
        } catch (_) {}
      }();

  HskWord? hskWord(String term) => _hskMap[term];
  int? hskLevelOf(String term) => _hskMap[term]?.level;
  List<HskWord> hskOf(int level) => hsk.where((w) => w.level == level).toList();
  bool hskAdded(HskWord w) => cards.any((c) => c.lang == 'zh' && (c.term == w.s || c.term == w.t));

  /// Thêm [n] từ HSK chưa học vào thẻ. Có API key thì nhờ AI dịch nghĩa Việt + câu ví dụ, không thì dùng nghĩa tiếng Anh.
  Future<int> addHskWords(int level, {int n = 20}) async {
    await ensureHsk();
    final picked = hskOf(level).where((w) => !hskAdded(w)).take(n).toList();
    if (picked.isEmpty) return 0;
    Map<String, dynamic> extra = {};
    if (apiKey.isNotEmpty) {
      try {
        final j = await ai.askJson('''
Cho người Việt học tiếng Trung (chữ $zhScript). Với mỗi từ sau, cho nghĩa tiếng Việt ngắn gọn và 1 câu ví dụ đơn giản (trình độ ${hskLevelName(level)}), ưu tiên ngữ cảnh đời thường / công việc.
Từ: ${picked.map((w) => w.term(traditional)).join('、')}
Trả JSON: {"items":[{"term":"từ","vi":"nghĩa tiếng Việt","ex":"câu ví dụ chữ $zhScript","exVi":"dịch câu ví dụ"}]}''', temperature: 0.4, cache: true);
        for (final e in Gemini.asList(j)) {
          if (e is Map) extra['${e['term']}'] = e;
        }
      } catch (_) {}
    }
    final list = [
      for (final w in picked)
        VCard(
          id: 'zh:${w.term(traditional)}',
          lang: 'zh',
          topic: 'hsk',
          term: w.term(traditional),
          reading: w.p,
          vi: '${extra[w.term(traditional)]?['vi'] ?? w.en}',
          other: w.en,
          ex: '${extra[w.term(traditional)]?['ex'] ?? ''}',
          exVi: '${extra[w.term(traditional)]?['exVi'] ?? ''}',
        )
    ];
    return addCards(list);
  }

  /// Tách từ offline theo bộ từ HSK + thẻ của mình (khớp dài nhất), gắn pinyin.
  List<Map<String, dynamic>> segmentOffline(String text) {
    final mine = {for (final c in cards) if (c.lang == 'zh') c.term: c};
    final out = <Map<String, dynamic>>[];
    final chars = text.characters.toList();
    var i = 0;
    final han = RegExp(r'[\u3400-\u9fff]');
    while (i < chars.length) {
      if (!han.hasMatch(chars[i])) {
        // gom dấu câu / chữ Latin lại thành 1 token
        final b = StringBuffer();
        while (i < chars.length && !han.hasMatch(chars[i])) {
          b.write(chars[i]);
          i++;
        }
        out.add({'w': b.toString(), 'p': '', 'vi': ''});
        continue;
      }
      var len = 1;
      for (var L = 6; L >= 1; L--) {
        if (i + L > chars.length) continue;
        final cand = chars.sublist(i, i + L).join();
        if (mine.containsKey(cand) || _hskMap.containsKey(cand)) {
          len = L;
          break;
        }
      }
      final w = chars.sublist(i, i + len).join();
      final c = mine[w];
      final h = _hskMap[w];
      out.add({'w': w, 'p': c?.reading ?? h?.p ?? '', 'vi': c?.vi ?? '', 'en': h?.en ?? c?.other ?? ''});
      i += len;
    }
    return out;
  }

  // ----- Karaoke: bài hát người dùng tự dán / AI sáng tác -----
  List<Map<String, dynamic>> get songs {
    try {
      return [for (final e in jsonDecode(_p.getString(_k('songs')) ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSong(Map<String, dynamic> song) async {
    final l = songs;
    final i = l.indexWhere((x) => x['id'] == song['id']);
    if (i >= 0) {
      l[i] = song;
    } else {
      l.insert(0, song);
    }
    await _p.setString(_k('songs'), jsonEncode(l));
    notifyListeners();
  }

  Future<void> deleteSong(String id) async {
    await _p.setString(_k('songs'), jsonEncode(songs.where((x) => x['id'] != id).toList()));
    notifyListeners();
  }

  // ----- Ghi nhớ mục pinyin hay sai (âm đầu / vần / âm ghép) -----
  Map<String, int> get pinyinWeak {
    try {
      return (jsonDecode(_p.getString(_k('pinyinWeak')) ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<void> markPinyinItem(String key, bool ok) async {
    final m = pinyinWeak;
    final v = (m[key] ?? 0) + (ok ? -1 : 2);
    if (v <= 0) {
      m.remove(key);
    } else {
      m[key] = v.clamp(0, 10);
    }
    await _p.setString(_k('pinyinWeak'), jsonEncode(m));
  }

  // ----- Bộ nhớ đệm lâu dài: dữ liệu AI / mạng đã tải về, lần sau dùng lại không tải nữa -----
  Future<File> _cacheFile(String kind, String key) async {
    final dir = Directory('${(await getApplicationSupportDirectory()).path}/cache/$kind');
    if (!await dir.exists()) await dir.create(recursive: true);
    var h = 0xcbf29ce484222325;
    for (final c in utf8.encode(key)) {
      h ^= c;
      h = (h * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return File('${dir.path}/${h.toRadixString(16)}.json');
  }

  /// Gắn bộ nhớ đệm AI (gọi 1 lần khi mở app).
  void attachAiCache() {
    Gemini.cacheRead = (k) => cacheGet('ai', k);
    Gemini.cacheWrite = (k, v) => cachePut('ai', k, v);
  }

  /// Bài AI đã tạo (truyện, bài nghe…) lưu lại để mở lại không cần AI.
  List<Map<String, dynamic>> savedOf(String kind) {
    try {
      return [for (final e in jsonDecode(_p.getString(_k('saved_$kind')) ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveGenerated(String kind, Map<String, dynamic> item) async {
    final l = savedOf(kind);
    l.insert(0, {...item, '_at': DateTime.now().millisecondsSinceEpoch});
    await _p.setString(_k('saved_$kind'), jsonEncode(l.take(60).toList()));
  }

  Future<void> cacheDelete(String kind, String key) async {
    try {
      final f = await _cacheFile(kind, key);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<dynamic> cacheGet(String kind, String key) async {
    try {
      final f = await _cacheFile(kind, key);
      if (await f.exists()) return jsonDecode(await f.readAsString());
    } catch (_) {}
    return null;
  }

  Future<void> cachePut(String kind, String key, dynamic data) async {
    try {
      await (await _cacheFile(kind, key)).writeAsString(jsonEncode(data));
    } catch (_) {}
  }

  // ----- Luyện pinyin -----
  Future<void> addPinyinResult(bool ok, String wrongNote) async {
    pinyinTotal++;
    if (ok) pinyinRight++;
    await _p.setInt('pinyinRight', pinyinRight);
    await _p.setInt('pinyinTotal', pinyinTotal);
    if (!ok) await addMistake('Pinyin: $wrongNote');
    await markStudied();
  }

  // ----- Lịch sử ôn thẻ -----
  Future<void> _saveLog() async {
    try {
      await _logFile?.writeAsString(jsonEncode(reviewLog));
    } catch (_) {}
  }

  VCard? cardById(String id) => cards.where((c) => c.id == id).firstOrNull;

  /// Lịch sử của 1 thẻ (mới nhất trước).
  List<List<dynamic>> historyOf(String cardId) => reviewLog.where((e) => e[0] == cardId).toList().reversed.toList();

  int lapsesOf(String cardId) => reviewLog.where((e) => e[0] == cardId && e[1] == 0).length;

  // ----- Kho câu theo chủ đề -----
  Future<void> _saveSentences() async {
    try {
      await _sentFile?.writeAsString(jsonEncode(sentences.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  List<Sentence> sentencesOf(String topic) => sentences.where((e) => e.lang == lang && e.topic == topic).toList();

  Future<void> markSentence(Sentence x, {bool? known, bool played = false}) async {
    if (known != null) x.known = known;
    if (played) x.plays++;
    await _saveSentences();
    notifyListeners();
  }

  /// AI soạn thêm [n] câu cho chủ đề (tối đa 500). Trả về số câu mới.
  Future<int> generateSentences(Topic t, {int n = 40}) async {
    final isZh = lang == 'zh';
    final have = sentencesOf(t.id);
    if (have.length >= sentenceTarget) return 0;
    n = n.clamp(1, sentenceTarget - have.length);
    final sit = _situations[(have.length ~/ 40) % _situations.length];
    final avoid = have.reversed.take(60).map((e) => e.text).join(' | ');
    final prompt = """
Soạn đúng $n câu ${isZh ? 'tiếng Trung chữ ${zhScript.toUpperCase()}' : 'tiếng Anh'} giao tiếp thực tế, chủ đề "${t.name}" (${t.hint}), tình huống: $sit.
Người học: $name, người Việt, quản lý QA/lab nhà máy giày – vải, làm việc với người Trung Quốc đại lục và Đài Loan. Trình độ: $level (trộn câu ngắn dễ và câu dài hơn một chút).
Câu tự nhiên như người bản xứ nói ở chỗ làm, không lặp ý, không trùng các câu đã có: $avoid
Trả về JSON: {"items":[{"text":"câu","reading":"${isZh ? 'pinyin có dấu thanh' : 'IPA hoặc để trống'}","vi":"dịch tiếng Việt","other":"${isZh ? 'dịch tiếng Anh' : 'dịch tiếng Trung chữ $zhScript'}"}]}""";
    final j = await ai.askJson(prompt, temperature: 0.9);
    final seen = sentences.where((e) => e.lang == lang).map((e) => Sentence.norm(e.text)).toSet();
    var added = 0;
    for (final w in Gemini.asList(j)) {
      if (w is! Map) continue;
      final text = '${w['text'] ?? ''}'.trim();
      final k = Sentence.norm(text);
      if (text.isEmpty || seen.contains(k)) continue;
      if (have.length + added >= sentenceTarget) break;
      seen.add(k);
      sentences.add(Sentence(
        id: '$lang:${t.id}:${DateTime.now().microsecondsSinceEpoch}:$added',
        lang: lang,
        topic: t.id,
        text: text,
        reading: '${w['reading'] ?? ''}',
        vi: '${w['vi'] ?? ''}',
        other: '${w['other'] ?? ''}',
      ));
      added++;
    }
    await _saveSentences();
    notifyListeners();
    return added;
  }

  /// Thêm 1 câu vào thẻ ôn tập.
  Future<bool> sentenceToCard(Sentence x) async {
    final n = await addCards([
      VCard(id: '${x.lang}:${x.text}', lang: x.lang, topic: x.topic, term: x.text, reading: x.reading, vi: x.vi, other: x.other)
    ]);
    return n > 0;
  }

  // ----- Sao lưu / khôi phục (thay cho đồng bộ tài khoản) -----
  Future<File> exportBackup({bool includeKeys = false}) async {
    final prefs = <String, dynamic>{};
    for (final k in _p.getKeys()) {
      if (!includeKeys && (k == 'aiKeys' || k == 'apiKey')) continue;
      prefs[k] = _p.get(k);
    }
    final data = {
      'app': 'hoc_trung_anh',
      'version': 2,
      'date': DateTime.now().toIso8601String(),
      'prefs': prefs,
      'sentences': sentences.map((e) => e.toJson()).toList(),
      'reviewLog': reviewLog,
      'notebook': await readNotebook(),
    };
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/HocTrungAnh_saoluu_${today()}.json');
    await f.writeAsString(jsonEncode(data));
    return f;
  }

  Future<void> importBackup(String raw) async {
    final data = jsonDecode(raw);
    if (data is! Map || data['app'] != 'hoc_trung_anh') {
      throw GeminiError('File này không phải bản sao lưu của app.');
    }
    final prefs = Map<String, dynamic>.from(data['prefs'] ?? {});
    for (final e in prefs.entries) {
      if (e.key == 'pid') continue; // khôi phục vào tài khoản đang chọn
      final v = e.value;
      if (v is bool) {
        await _p.setBool(e.key, v);
      } else if (v is int) {
        await _p.setInt(e.key, v);
      } else if (v is double) {
        await _p.setDouble(e.key, v);
      } else if (v is String) {
        await _p.setString(e.key, v);
      } else if (v is List) {
        await _p.setStringList(e.key, v.map((x) => '$x').toList());
      }
    }
    // giữ key AI đang có nếu bản sao lưu không chứa key
    if (!prefs.containsKey('aiKeys')) await _p.setString('aiKeys', jsonEncode(keys));
    sentences = ((data['sentences'] as List?) ?? []).map((e) => Sentence.fromJson(Map<String, dynamic>.from(e))).toList();
    reviewLog = ((data['reviewLog'] as List?) ?? []).map((e) => List<dynamic>.from(e)).toList();
    await _saveSentences();
    await _saveLog();
    final nb = data['notebook'];
    if (nb is String && nb.isNotEmpty) await _notebook?.writeAsString(nb);
    await load();
    notifyListeners();
  }
}
