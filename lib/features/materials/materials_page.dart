// 教学材料：今天全部课程的材料准备情况，点进去管那一天那一节的清单。
// 每个清单独立：周一勾了的，周三不会自动变已准备。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';
import '../../data/material_service.dart';
import 'material_detail_page.dart';

class MaterialsPage extends ConsumerWidget {
  const MaterialsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('教学材料')),
      body: FutureBuilder(
        future: CourseService(db).occurrencesOn(now),
        builder: (context, snapshot) {
          final occurrences = snapshot.data ?? [];
          if (occurrences.isEmpty) {
            return const Center(child: Text('今天没有课程，也就没有要准备的材料。'));
          }
          return ListView.builder(
            itemCount: occurrences.length,
            itemBuilder: (context, i) {
              final o = occurrences[i];
              return FutureBuilder(
                future: Future.wait([
                  (db.select(db.courses)..where((c) => c.id.equals(o.courseId))).getSingle(),
                  MaterialService(db).countsForOccurrence(o.id),
                ]),
                builder: (context, snap) {
                  if (!snap.hasData) return const ListTile(title: Text('加载中…'));
                  final course = snap.data![0] as dynamic;
                  final counts = snap.data![1] as (int, int);
                  return ListTile(
                    title: Text(course.name as String),
                    subtitle: Text(
                      '${minutesToTime(o.startMinutes)}—${minutesToTime(o.endMinutes)}'
                      ' · 已准备 ${counts.$1} / ${counts.$2}，未完成 ${counts.$2 - counts.$1}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => MaterialDetailPage(
                          occurrenceId: o.id,
                          courseId: o.courseId,
                          date: o.date,
                          courseName: course.name as String,
                        ),
                      ));
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
