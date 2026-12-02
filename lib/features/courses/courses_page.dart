// 课程管理：列表 + 添加 / 编辑 / 删除。
// 删除前弹确认；删除会同步删该课的实例与当天材料（CourseService 内处理），
// Phase 4 还会在删前先取消这门课已安排的闹钟。
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/app_database.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';
import '../../reminder/reminder_service.dart';
import '../import/import_page.dart';
import '../materials/material_templates_page.dart';
import 'course_form_page.dart';

class CoursesPage extends ConsumerWidget {
  const CoursesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('课程管理'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: '导入课表（拍照 / Excel）',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ImportPage()),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<Course>>(
        stream: (db.select(db.courses)
              ..orderBy([
                (c) => OrderingTerm.asc(c.weekday),
                (c) => OrderingTerm.asc(c.startMinutes),
              ]))
            .watch(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final courses = snapshot.data ?? [];
          if (courses.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('还没有课程。点右下角添加第一门课，\n或在第二阶段用拍照识别 / Excel 导入批量录入。'),
              ),
            );
          }
          return ListView.builder(
            itemCount: courses.length,
            itemBuilder: (context, i) {
              final c = courses[i];
              return ListTile(
                title: Text(c.name),
                subtitle: Text(
                  '${weekdayNames[c.weekday]} ${minutesToTime(c.startMinutes)}—${minutesToTime(c.endMinutes)}'
                  '${c.className.isNotEmpty ? ' · ${c.className}' : ''}'
                  '${c.classroom.isNotEmpty ? ' · ${c.classroom}' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.inventory_2_outlined),
                      tooltip: '默认材料模板',
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => MaterialTemplatesPage(
                            courseId: c.id,
                            courseName: c.name,
                          ),
                        ));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('删除课程？'),
                        content: Text('将删除「${c.name}」整学期的规则与已生成的每天实例，提醒也会一并取消。'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('删除'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await CourseService(db).deleteCourse(c.id);
                      // v1.0.1：删课后立即重排，取消该课已安排的闹钟。
                      try {
                        await ReminderService(db).rescheduleAll();
                      } catch (_) {}
                    }
                      },
                    ),
                  ],
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CourseFormPage(courseId: c.id),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CourseFormPage()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('添加课程'),
      ),
    );
  }
}
