// Teacher Assistant — Drift 数据库定义（第一阶段）
// 规则与实例分离是本项目的核心设计：
//   Course = 每周固定规则（星期几、几点、单双周、哪几周）
//   CourseOccurrence = 具体某一天的实例（日期 + 时间 + 教室 + 状态）
// 改某一天只改它的 Occurrence，绝不改 Course 规则，也就不会波及整学期。
// LessonMaterial 同样挂在 Occurrence（+ 日期）上，不是挂在 Course 上：
//   勾了周一的课本，周三的同一门课不会自动变已准备。
import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// 教师个人设置（单人使用，无登录、无账号）
class TeacherProfiles extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withDefault(const Constant(''))();
  // 默认提前提醒分钟数：5/10/15/30/45/60/90/120，默认 60
  IntColumn get defaultReminderMinutes => integer().withDefault(const Constant(60))();
  BoolColumn get dailySummaryEnabled => boolean().withDefault(const Constant(true))();
  // 每晚明日汇总时间，默认 20:00（存 "20:00"）
  TextColumn get dailySummaryTime => text().withDefault(const Constant('20:00'))();
  BoolColumn get soundEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get vibrationEnabled => boolean().withDefault(const Constant(true))();
}

/// 学期信息：真实日期算周，不能只按星期循环
class Semesters extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()(); // 如 2026-2027 学年第一学期
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();
  DateTimeColumn get firstWeekMonday => dateTime()(); // 第一周周一日期
  IntColumn get totalWeeks => integer()(); // 如 18
  BoolColumn get isCurrent => boolean().withDefault(const Constant(false))();
}

/// 课程基础信息 = 每周固定规则
class Courses extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get semesterId => integer().references(Semesters, #id)();
  TextColumn get name => text()(); // 课程名称
  TextColumn get className => text().withDefault(const Constant(''))(); // 班级，如 三年级（2）班
  TextColumn get teacher => text().withDefault(const Constant(''))(); // 任课教师
  TextColumn get classroom => text().withDefault(const Constant(''))(); // 教室
  IntColumn get weekday => integer()(); // 1=周一 … 7=周日
  IntColumn get startMinutes => integer()(); // 从 00:00 起的分钟数，如 9:00 -> 540
  IntColumn get endMinutes => integer()();
  // 周类型：all 每周 / odd 单周 / even 双周 / custom 指定周数
  TextColumn get weekType => text().withDefault(const Constant('all'))();
  // 指定周数，如 "1-16" 或 "1,3,5-8"，weekType=custom 时用
  TextColumn get weeks => text().withDefault(const Constant(''))();
  BoolColumn get reminderEnabled => boolean().withDefault(const Constant(true))();
  // null = 跟随教师默认提前分钟数；有值 = 这节课单独设置
  IntColumn get reminderMinutesOverride => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// 具体日期的课程实例：由 Course 规则 + Semester 展开生成，调课/停课只改这里
class CourseOccurrences extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId => integer().references(Courses, #id)();
  IntColumn get semesterId => integer().references(Semesters, #id)();
  DateTimeColumn get date => dateTime()(); // 具体日期（只取年月日）
  IntColumn get weekNumber => integer()(); // 该日期是学期第几周
  IntColumn get startMinutes => integer()();
  IntColumn get endMinutes => integer()();
  TextColumn get classroom => text().withDefault(const Constant(''))();
  // 状态：normal 正常 / moved 已调课 / cancelled 已停课 / makeup 补课 / holiday 节假日
  TextColumn get status => text().withDefault(const Constant('normal'))();
  IntColumn get exceptionId => integer().nullable().references(ScheduleExceptions, #id)();
  // 补课实例没有固定 Course 规则时，courseId 仍指向原课程，isMakeup 标记
  BoolColumn get isMakeup => boolean().withDefault(const Constant(false))();
}

/// 教学材料模板：按课程建默认清单，如 三年级数学 -> 课本/练习册/教案
class MaterialTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId => integer().references(Courses, #id)();
  TextColumn get name => text()(); // 如 数学课本
  // 类别：课本 / 练习册 / 教案 / PPT / 试卷 / 教具 / 其他
  TextColumn get category => text().withDefault(const Constant('其他'))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// 每节课的实际材料清单：挂在 Occurrence 上，按日期独立
class LessonMaterials extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get occurrenceId => integer().references(CourseOccurrences, #id)();
  IntColumn get courseId => integer().references(Courses, #id)();
  DateTimeColumn get date => dateTime()();
  TextColumn get name => text()();
  TextColumn get category => text().withDefault(const Constant('其他'))();
  BoolColumn get isPrepared => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get templateId => integer().nullable().references(MaterialTemplates, #id)();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// 提醒记录：用于去重（同一课程不重复通知）与恢复后核对
class Reminders extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get occurrenceId => integer().nullable().references(CourseOccurrences, #id)();
  // 类型：lesson 课前提醒 / daily_summary 每晚明日汇总
  TextColumn get type => text()();
  DateTimeColumn get scheduledAt => dateTime()();
  IntColumn get alarmRequestCode => integer()(); // Android AlarmManager 的 requestCode，取消时用
  // 状态：scheduled 已安排 / fired 已触发 / cancelled 已取消
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 调课、停课、补课、节假日、临时换教室记录
class ScheduleExceptions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get courseId => integer().references(Courses, #id)();
  DateTimeColumn get originalDate => dateTime()();
  DateTimeColumn get newDate => dateTime().nullable()();
  // 类型：moved 调课 / cancelled 停课 / makeup 补课 / holiday 节假日 / room_change 换教室
  TextColumn get type => text()();
  TextColumn get newClassroom => text().nullable()();
  IntColumn get newStartMinutes => integer().nullable()();
  IntColumn get newEndMinutes => integer().nullable()();
  TextColumn get reason => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// 导入记录：OCR / Excel / CSV 每次导入留痕，用于重复检测与回滚
class ImportHistories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sourceType => text()(); // ocr / excel / csv
  TextColumn get fileName => text().withDefault(const Constant(''))();
  DateTimeColumn get importedAt => dateTime().withDefault(currentDateAndTime)();
  IntColumn get totalRows => integer().withDefault(const Constant(0))();
  IntColumn get successRows => integer().withDefault(const Constant(0))();
  IntColumn get duplicateRows => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('done'))();
  TextColumn get fileHash => text().withDefault(const Constant(''))(); // 同一文件重复导入检测
}

@DriftDatabase(tables: [
  TeacherProfiles,
  Semesters,
  Courses,
  CourseOccurrences,
  MaterialTemplates,
  LessonMaterials,
  Reminders,
  ScheduleExceptions,
  ImportHistories,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => await m.createAll(),
        // v1 只有 onCreate；后续升级一律写 onUpgrade，绝不删库重建丢数据。
        onUpgrade: (m, from, to) async {},
      );
}
