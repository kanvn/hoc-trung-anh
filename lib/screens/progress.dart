import 'package:flutter/material.dart';
import '../data.dart';
import '../widgets.dart';

/// Mục tiêu hôm nay + đếm ngược ngày thi + lịch hoạt động 15 tuần.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key});

  static String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Color _shade(int n, int goal) {
    if (n == 0) return const Color(0xFFEDEBE4);
    final r = n / (goal == 0 ? 1 : goal);
    if (r < .34) return const Color(0xFFF2C9C5);
    if (r < .67) return const Color(0xFFE38A80);
    if (r < 1) return const Color(0xFFD45A4D);
    return C.red;
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final goal = s.dailyGoal;
    final done = s.todayCount;
    final days = s.daysToExam;
    const weeks = 15;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // cột cuối là tuần hiện tại, hàng 0 = thứ 2
    final start = today.subtract(Duration(days: (weeks - 1) * 7 + today.weekday - 1));
    var total = 0;
    for (var i = 0; i < weeks * 7; i++) {
      total += s.activity[_key(start.add(Duration(days: i)))] ?? 0;
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(
                value: (done / (goal == 0 ? 1 : goal)).clamp(0.0, 1.0).toDouble(),
                strokeWidth: 6,
                color: C.red,
                backgroundColor: const Color(0xFFEDEBE4),
              ),
              Text('$done', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(done >= goal ? 'Đạt mục tiêu hôm nay!' : 'Hôm nay: $done / $goal lượt',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('$total lượt trong $weeks tuần qua', style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          if (days != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: C.blueBg, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                Text(days >= 0 ? '$days' : 'Đã thi', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Color(0xFF1D4AA8))),
                Text(days >= 0 ? 'ngày tới thi' : '', style: const TextStyle(fontSize: 10, color: Color(0xFF1D4AA8))),
              ]),
            ),
        ]),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final cell = ((c.maxWidth - (weeks - 1) * 3) / weeks).clamp(6.0, 18.0).toDouble();
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var w = 0; w < weeks; w++)
              Column(children: [
                for (var d = 0; d < 7; d++)
                  Builder(builder: (_) {
                    final day = start.add(Duration(days: w * 7 + d));
                    final n = day.isAfter(today) ? -1 : (s.activity[_key(day)] ?? 0);
                    return Tooltip(
                      message: '${day.day}/${day.month}: ${n < 0 ? 0 : n} lượt',
                      child: Container(
                        width: cell,
                        height: cell,
                        margin: const EdgeInsets.only(bottom: 3),
                        decoration: BoxDecoration(
                          color: n < 0 ? Colors.transparent : _shade(n, goal),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }),
              ]),
          ]);
        }),
        const SizedBox(height: 4),
        const Text('Mỗi ô là 1 ngày · càng đỏ càng học nhiều', style: TextStyle(fontSize: 11, color: C.muted)),
      ]),
    );
  }
}
