// 第四阶段 — 提醒服务（Dart 侧算，Kotlin 侧响）
// 设计：
// 1. 只安排未来 14 天（horizonDays=14，借鉴 class-reminder 的做法），
// 每天打开应用 / 课程改动 / 开机恢复时重算，先取消旧的再安排，保证幂等不重复。
// 2. 每节课提醒时间 = 上课开始 - 提前分钟数（默认 60，可选 5/10/15/30/45/60/90/120，
// 单节课可在 Course 里单独关提醒或单独改分钟数）。
// 3. 通知正文由 Dart 拼好：课程名、时间、班级、教室 + 全部待准备材料
// （含未准备的，未准备的标“未准备”），交给 AlarmScheduler 当 extras 发出去。
// 4. 每晚 20:00 明日汇总：同一套逻辑，requestCode 固定为 999001，内容是明天
// 有几节、每节时间/班级/教室与全部材料；可关闭、可改时间。
// 5. 课程改后重算、删后取消对应提醒：调用方在改/删 Course 后调 rescheduleAll()。
// 6. 当天没课不发课前提醒；明日汇总在明天没课时仍可发一条“明天没有课程”？
// 按用户要求：当天没课不发无意义提醒——汇总只在明天有课时发。
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../core/schedule_logic.dart';
import '../data/app_database.dart';
import '../data/material_service.dart';

class ReminderService {
ReminderService(this.db);
final AppDatabase db;

static const _channel = MethodChannel('teacher_assistant/alarm');
static const horizonDays = 14;
static const dailySummaryRequestCode = 999001;
static const leadMinuteOptions = [5, 10, 15, 30, 45, 60, 90, 120];

/// 全量重排：取消未来 14 天已安排的，再按当前课程与设置重新安排。
/// 应用启动、课程增删改、学期改动、开机恢复后都调它。
Future<void> rescheduleAll() async {
final now = DateTime.now();
final profile = await _profile();
final lead = profile?.defaultReminderMinutes?? 60;

// 先把 Reminder 表里状态为 scheduled 的全部取消（幂等重排）。
final scheduled = await (db.select(db.reminders)
..where((r) => r.status.equals('scheduled')))
.get();
for (final r in scheduled) {
await _channel.invokeMethod('cancelAlarm', {'requestCode': r.alarmRequestCode});
await (db.update(db.reminders)..where((x) => x.id.equals(r.id)))
.write(const RemindersCompanion(status: Value('cancelled')));
}

for (var day = 0; day < horizonDays; day++) {
final date = DateTime(now.year, now.month, now.day).add(Duration(days: day));
final occurrences = await (db.select(db.courseOccurrences)
..where((o) => o.date.equals(date) & o.status.equals('normal')))
.get();
for (final o in occurrences) {
final course = await (db.select(db.courses)
..where((c) => c.id.equals(o.courseId)))
.getSingleOrNull();
if (course == null ||!course.reminderEnabled) continue;
final minutes = course.reminderMinutesOverride?? lead;
final start = DateTime(date.year, date.month, date.day)
.add(Duration(minutes: o.startMinutes - minutes));
if (start.isBefore(now)) continue; // 已过的不补发
final materials = await MaterialService(db).materialsForOccurrence(o.id);
final body = _lessonBody(course, o, materials);
final requestCode = o.id * 10 + 1;
await _channel.invokeMethod('scheduleAlarm', {
'requestCode': requestCode,
'triggerAtMillis': start.millisecondsSinceEpoch,
'title': '',
'body': body,
'occurrenceId': o.id,
'type': 'lesson',
});
await db.into(db.reminders).insert(
RemindersCompanion.insert(
occurrenceId: Value(o.id),
type: 'lesson',
scheduledAt: start,
alarmRequestCode: requestCode,
),
);
}
}

// 每晚明日汇总
if (profile?.dailySummaryEnabled?? true) {
await _scheduleDailySummary(profile);
}
}

Future<void> _scheduleDailySummary(TeacherProfile? profile) async {
final now = DateTime.now();
final time = (profile?.dailySummaryTime?? '20:00').split(':');
final hour = int.tryParse(time[0])?? 20;
final minute = time.length > 1? int.tryParse(time[1])?? 0: 0;
var trigger = DateTime(now.year, now.month, now.day, hour, minute);
if (trigger.isBefore(now)) trigger = trigger.add(const Duration(days: 1));
final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
final occurrences = await (db.select(db.courseOccurrences)
..where((o) => o.date.equals(tomorrow) & o.status.equals('normal')))
.get();
if (occurrences.isEmpty) return; // 明天没课不发汇总
final lines = <String>['明天有 ${occurrences.length} 节课：'];
for (final o in occurrences) {
final course = await (db.select(db.courses)
..where((c) => c.id.equals(o.courseId)))
.getSingleOrNull();
if (course == null) continue;
lines.add(
'${minutesToTime(o.startMinutes)}—${minutesToTime(o.endMinutes)} '
'${course.name} ${course.className} ${o.classroom}',
);
final materials = await MaterialService(db).materialsForOccurrence(o.id);
for (final m in materials) {
lines.add(' · ${m.name}${m.isPrepared? '': '（未准备）'}');
}
}
await _channel.invokeMethod('scheduleAlarm', {
'requestCode': dailySummaryRequestCode,
'triggerAtMillis': trigger.millisecondsSinceEpoch,
'title': '',
'body': lines.join('\n'),
'occurrenceId': -1,
'type': 'daily_summary',
});
await db.into(db.reminders).insert(
RemindersCompanion.insert(
type: 'daily_summary',
scheduledAt: trigger,
alarmRequestCode: dailySummaryRequestCode,
),
);
}

/// v1.0.2 补救：今天这节课提醒时间已过、但课还没上，用户点“现在提醒我”时用。
/// 5 秒后响一次，状态记为 immediate，不会被 rescheduleAll 取消或重复安排。
Future<void> scheduleImmediate(int occurrenceId) async {
final o = await (db.select(db.courseOccurrences)
..where((x) => x.id.equals(occurrenceId)))
.getSingleOrNull();
if (o == null) return;
final course = await (db.select(db.courses)
..where((c) => c.id.equals(o.courseId)))
.getSingleOrNull();
if (course == null) return;
final materials = await MaterialService(db).materialsForOccurrence(o.id);
final body = _lessonBody(course, o, materials);
final trigger = DateTime.now().add(const Duration(seconds: 5));
final requestCode = o.id * 10 + 2;
await _channel.invokeMethod('scheduleAlarm', {
'requestCode': requestCode,
'triggerAtMillis': trigger.millisecondsSinceEpoch,
'title': '',
'body': body,
'occurrenceId': o.id,
'type': 'lesson',
});
await db.into(db.reminders).insert(
RemindersCompanion.insert(
occurrenceId: Value(o.id),
type: 'lesson',
scheduledAt: trigger,
alarmRequestCode: requestCode,
status: const Value('immediate'),
),
);
}

String _lessonBody(Course course, CourseOccurrence o, List<LessonMaterial> materials) {
final lines = <String>[
'距离上课还有 ${course.reminderMinutesOverride?? 60} 分钟。',
'课程：${course.name}',
'时间：${minutesToTime(o.startMinutes)}—${minutesToTime(o.endMinutes)}',
if (course.className.isNotEmpty) '班级：${course.className}',
if (o.classroom.isNotEmpty) '地点：${o.classroom}',
'请准备：',
];
if (materials.isEmpty) {
lines.add('（这节课没有登记材料）');
} else {
for (var i = 0; i < materials.length; i++) {
final m = materials[i];
lines.add('${i + 1}. ${m.name}${m.isPrepared? '': '（未准备）'}');
}
}
return lines.join('\n');
}

Future<TeacherProfile?> _profile() async {
final rows = await db.select(db.teacherProfiles).get();
return rows.isEmpty? null: rows.first;
}
}
