// 课程服务：CRUD + 按学期展开实例 + 复制上一周/上一天
// 展开规则：从第一周周一开始，每周的指定星期那天，若周数在学期内且
// weekType（每周/单周/双周/指定周数）命中，就生成一条 CourseOccurrence。
// 调课/停课不删规则，只改/删对应的 Occurrence（或记一条 ScheduleException）。
import 'package:drift/drift.dart';

import '../core/schedule_logic.dart';
import 'app_database.dart';

class CourseService {
  CourseService(this.db);
  final AppDatabase db;

  /// 新增课程规则，并立即按学期展开生成全部实例。
  /// 返回新课程 id。展开失败不静默吞掉：调用方须把异常展示给用户。
  Future<int> addCourseAndExpand({
    required int semesterId,
    required String name,
    required String className,
    required String teacher,
    required String classroom,
    required int weekday,
    required int startMinutes,
    required int endMinutes,
    required String weekType,
    required String weeks,
    required List<String> defaultMaterials,
  }) async {
    final semester = await (db.select(db.semesters)
          ..where((s) => s.id.equals(semesterId)))
        .getSingle();
    final courseId = await db.into(db.courses).insert(
          CoursesCompanion.insert(
            semesterId: semesterId,
            name: name,
            className: Value(className),
            teacher: Value(teacher),
            classroom: Value(classroom),
            weekday: weekday,
            startMinutes: startMinutes,
            endMinutes: endMinutes,
            weekType: Value(weekType),
            weeks: Value(weeks),
          ),
        );
    for (final m in defaultMaterials) {
      if (m.trim().isEmpty) continue;
      await db.into(db.materialTemplates).insert(
            MaterialTemplatesCompanion.insert(
              courseId: courseId,
              name: m.trim(),
            ),
          );
    }
    await expandCourse(courseId, semester);
    return courseId;
  }

  /// 按学期展开一门课：先删该课旧的正常实例（调课/停课的实例保留，
  /// 它们带 exceptionId 或 status != normal），再按规则重建。
  Future<void> expandCourse(int courseId, Semester semester) async {
    final course = await (db.select(db.courses)
          ..where((c) => c.id.equals(courseId)))
        .getSingle();
    await (db.delete(db.courseOccurrences)
          ..where((o) =>
              o.courseId.equals(courseId) &
              o.status.equals('normal') &
              o.isMakeup.equals(false)))
        .go();

    final firstMonday = semester.firstWeekMonday;
    for (var week = 1; week <= semester.totalWeeks; week++) {
      if (!courseAppliesInWeek(
          weekType: course.weekType, weeks: course.weeks, weekNumber: week)) {
        continue;
      }
      // 本周该星期几的日期 = 第一周周一 + (week-1)*7 + (weekday-1)
      final date = DateTime(firstMonday.year, firstMonday.month, firstMonday.day)
          .add(Duration(days: (week - 1) * 7 + (course.weekday - 1)));
      if (date.isBefore(semester.startDate) || date.isAfter(semester.endDate)) {
        continue;
      }
      final occurrenceId = await db.into(db.courseOccurrences).insert(
            CourseOccurrencesCompanion.insert(
              courseId: courseId,
              semesterId: semester.id,
              date: date,
              weekNumber: week,
              startMinutes: course.startMinutes,
              endMinutes: course.endMinutes,
              classroom: Value(course.classroom),
            ),
          );
      // 按模板给这一天生成独立材料清单（复制一份，不是共用同一行）。
      final templates = await (db.select(db.materialTemplates)
            ..where((t) => t.courseId.equals(courseId)))
          .get();
      for (final t in templates) {
        await db.into(db.lessonMaterials).insert(
              LessonMaterialsCompanion.insert(
                occurrenceId: occurrenceId,
                courseId: courseId,
                date: date,
                name: t.name,
                category: Value(t.category),
                templateId: Value(t.id),
              ),
            );
      }
    }
  }

  /// 删课程：规则、实例、当天材料一并删；提醒记录由 Phase 4 在删前先取消闹钟。
  Future<void> deleteCourse(int courseId) async {
    await (db.delete(db.lessonMaterials)
          ..where((m) => m.courseId.equals(courseId)))
        .go();
    await (db.delete(db.courseOccurrences)
          ..where((o) => o.courseId.equals(courseId)))
        .go();
    await (db.delete(db.materialTemplates)
          ..where((t) => t.courseId.equals(courseId)))
        .go();
    await (db.delete(db.courses)..where((c) => c.id.equals(courseId))).go();
  }

  /// 查某一天的全部实例（按开始时间排），首页与周课表共用。
  Future<List<CourseOccurrence>> occurrencesOn(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return (db.select(db.courseOccurrences)
          ..where((o) => o.date.equals(d) & o.status.equals('normal'))
          ..orderBy([(o) => OrderingTerm.asc(o.startMinutes)]))
        .get();
  }

  /// 复制上一周的同一门课：本质是新建一条规则（weekday 与时间相同，
  /// weekType 改为 custom 且 weeks 只含目标周），不碰原规则。
  Future<int> copyCourseToWeek(int courseId, int targetWeek) async {
    final course = await (db.select(db.courses)
          ..where((c) => c.id.equals(courseId)))
        .getSingle();
    return addCourseAndExpand(
      semesterId: course.semesterId,
      name: course.name,
      className: course.className,
      teacher: course.teacher,
      classroom: course.classroom,
      weekday: course.weekday,
      startMinutes: course.startMinutes,
      endMinutes: course.endMinutes,
      weekType: 'custom',
      weeks: '$targetWeek',
      defaultMaterials: [],
    );
  }
}
