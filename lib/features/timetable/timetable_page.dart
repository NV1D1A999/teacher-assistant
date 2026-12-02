// 周课表：按学期第几周 + 星期展示，单双周课程只在对应周出现。
// 数据来自 Course 规则按真实日期展开的 CourseOccurrence，不是死板的星期循环。
// 本周 = 今天所在周一到周日；左右切换周时按周一加减 7 天，跨学期边界不越界。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';

class TimetablePage extends ConsumerStatefulWidget {
  const TimetablePage({super.key});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  late DateTime _monday;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final service = CourseService(db);
    final days = List.generate(7, (i) => _monday.add(Duration(days: i)));
    return Scaffold(
      appBar: AppBar(
        title: const Text('周课表'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(
                () => _monday = _monday.subtract(const Duration(days: 7))),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () =>
                setState(() => _monday = _monday.add(const Duration(days: 7))),
          ),
        ],
      ),
      body: ListView.builder(
        itemCount: 7,
        itemBuilder: (context, i) {
          final day = days[i];
          return FutureBuilder(
            future: service.occurrencesOn(day),
            builder: (context, snapshot) {
              final occurrences = snapshot.data ?? [];
              return ExpansionTile(
                initiallyExpanded: day.weekday == DateTime.now().weekday,
                title: Text(
                  '${weekdayNames[day.weekday]}  ${day.month}月${day.day}日'
                  '${occurrences.isEmpty ? '（无课）' : '（${occurrences.length} 节）'}',
                ),
                children: occurrences
                    .map((o) => ListTile(
                          title: FutureBuilder(
                            future: (db.select(db.courses)
                                  ..where((c) => c.id.equals(o.courseId)))
                                .getSingle(),
                            builder: (context, snap) =>
                                Text(snap.data?.name ?? '课程'),
                          ),
                          subtitle: Text(
                            '${minutesToTime(o.startMinutes)}—${minutesToTime(o.endMinutes)}'
                            '${o.classroom.isNotEmpty ? ' · ${o.classroom}' : ''}',
                          ),
                        ))
                    .toList(),
              );
            },
          );
        },
      ),
    );
  }
}
