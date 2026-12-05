import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';

const _gradeNames = ['Quên', 'Khó', 'Nhớ', 'Dễ'];
const _gradeFg = [Color(0xFFA12A21), C.amber, C.green, Color(0xFF1D4AA8)];
const _gradeBg = [C.redBg, C.amberBg, C.greenBg, C.blueBg];

/// Lịch sử học thẻ: thống kê, các lượt ôn gần đây theo ngày, thẻ hay quên.
class FlashHistoryScreen extends StatefulWidget {
  const FlashHistoryScreen({super.key});
  @override
  State<FlashHistoryScreen> createState() => _FlashHistoryScreenState();
}

class _FlashHistoryScreenState extends State<FlashHistoryScreen> {
  int _tab = 0; // 0 gần đây, 1 hay quên, 2 tất cả thẻ

  static String _day(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  static String _time(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final ids = s.cards.where((c) => c.lang == s.lang).map((c) => c.id).toSet();
    final log = s.reviewLog.where((e) => ids.contains(e[0])).toList();
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final week = log.where((e) => (e[2] as int) >= weekAgo).toList();
    final todayStart = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final today = log.where((e) => (e[2] as int) >= todayStart).length;
    final remembered = week.where((e) => (e[1] as int) >= 2).length;
    final retention = week.isEmpty ? 0 : (remembered * 100 / week.length).round();
    final learned = s.cards.where((c) => c.lang == s.lang && c.reps > 0).length;

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          BackHeader('Lịch sử học thẻ', sub: '${log.length} lượt ôn được lưu trên máy', showBack: true),
          const SizedBox(height: 14),
          Row(children: [
            _stat('$today', 'hôm nay'),
            const SizedBox(width: 8),
            _stat('${week.length}', '7 ngày'),
            const SizedBox(width: 8),
            _stat('$retention%', 'nhớ đúng (7 ngày)'),
            const SizedBox(width: 8),
            _stat('$learned', 'thẻ đã học'),
          ]),
          const SizedBox(height: 14),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Gần đây')),
              ButtonSegment(value: 1, label: Text('Hay quên')),
              ButtonSegment(value: 2, label: Text('Tất cả thẻ')),
            ],
            selected: {_tab},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _tab = v.first),
          ),
          const SizedBox(height: 12),
          ..._body(s, log),
        ]),
      ),
    );
  }

  List<Widget> _body(Store s, List<List<dynamic>> log) {
    if (_tab == 0) {
      if (log.isEmpty) return [_empty('Chưa có lượt ôn nào. Vào Thẻ từ để bắt đầu.')];
      final out = <Widget>[];
      String? lastDay;
      for (final e in log.reversed.take(300)) {
        final ms = e[2] as int;
        final day = _day(ms);
        if (day != lastDay) {
          out.add(Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Text(day, style: const TextStyle(fontWeight: FontWeight.w700, color: C.muted)),
          ));
          lastDay = day;
        }
        final c = s.cardById('${e[0]}');
        final g = e[1] as int;
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            onTap: c == null ? null : () => _cardDetail(c),
            child: Row(children: [
              Text(_time(ms), style: const TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${c?.term ?? e[0]}  ${c?.vi ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              _chip(g),
            ]),
          ),
        ));
      }
      return out;
    }
    final cards = s.cards.where((c) => c.lang == s.lang).toList();
    if (_tab == 1) {
      final hard = cards.where((c) => s.lapsesOf(c.id) > 0).toList()
        ..sort((a, b) => s.lapsesOf(b.id).compareTo(s.lapsesOf(a.id)));
      if (hard.isEmpty) return [_empty('Chưa có thẻ nào bị quên. Giỏi lắm!')];
      return [for (final c in hard.take(100)) _cardRow(c, '${s.lapsesOf(c.id)} lần quên')];
    }
    cards.sort((a, b) => a.due.compareTo(b.due));
    return [for (final c in cards) _cardRow(c, c.reps == 0 && s.historyOf(c.id).isEmpty ? 'mới' : 'ôn ${_dueText(c.due)}')];
  }

  String _dueText(int due) {
    final d = DateTime.fromMillisecondsSinceEpoch(due).difference(DateTime.now());
    if (d.isNegative) return 'ngay';
    if (d.inHours < 24) return 'sau ${d.inHours} giờ';
    return 'sau ${d.inDays} ngày';
  }

  Widget _cardRow(VCard c, String right) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Panel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: () => _cardDetail(c),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.term, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(c.vi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)),
              ]),
            ),
            Text(right, style: const TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ),
      );

  void _cardDetail(VCard c) {
    final s = Store.i;
    final h = s.historyOf(c.id);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), shrinkWrap: true, children: [
            Row(children: [
              Expanded(child: Text(c.term, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700))),
              SpeakButton(c.term, lang: c.lang),
            ]),
            if (c.reading.isNotEmpty) Text(c.reading, style: const TextStyle(color: C.red)),
            Text(c.vi),
            const SizedBox(height: 8),
            Text('Ôn ${h.length} lần · quên ${s.lapsesOf(c.id)} lần · khoảng cách hiện tại ${c.interval} ngày · lần tới: ${_dueText(c.due)}',
                style: const TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(height: 10),
            if (h.isEmpty) const Text('Chưa ôn lần nào.', style: TextStyle(color: C.muted)),
            for (final e in h)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  Text('${_day(e[2] as int)}  ${_time(e[2] as int)}', style: const TextStyle(fontSize: 13)),
                  const Spacer(),
                  _chip(e[1] as int),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _chip(int g) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: _gradeBg[g.clamp(0, 3)], borderRadius: BorderRadius.circular(99)),
        child: Text(_gradeNames[g.clamp(0, 3)], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _gradeFg[g.clamp(0, 3)])),
      );

  Widget _stat(String v, String label) => Expanded(
        child: Panel(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(children: [
            Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: C.muted)),
          ]),
        ),
      );

  Widget _empty(String t) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
      );
}
