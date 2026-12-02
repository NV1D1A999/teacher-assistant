// 第五阶段 — JSON 备份与恢复（本地，不联网）
// 规则：
//  1. 备份 = 全部 9 张表导出为一个 JSON 文件（含 app 标识与版本号）。
//  2. 恢复前先校验格式：必须是本应用的备份、版本可识别、关键表齐全，
//     否则拒绝并告诉用户哪一项不对，不静默覆盖。
//  3. 恢复默认不直接覆盖：调用方须先让用户确认“恢复会替换现有数据”，
//     确认后先整库备份当前数据到另一份 JSON，再写入恢复的数据。
import 'dart:convert';

import 'app_database.dart';

class BackupService {
  BackupService(this.db);
  final AppDatabase db;

  static const backupKind = 'teacher_assistant_backup';
  static const backupVersion = 1;

  Future<String> exportJson() async {
    final data = <String, dynamic>{
      'kind': backupKind,
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'teacherProfiles': await db.select(db.teacherProfiles).get().then(
            (rows) => rows.map((r) => _profile(r)).toList(),
          ),
      'semesters': await db.select(db.semesters).get().then(
            (rows) => rows.map((r) => {
                  'name': r.name, 'startDate': r.startDate.toIso8601String(),
                  'endDate': r.endDate.toIso8601String(),
                  'firstWeekMonday': r.firstWeekMonday.toIso8601String(),
                  'totalWeeks': r.totalWeeks, 'isCurrent': r.isCurrent,
                }).toList(),
          ),
      'courses': await db.select(db.courses).get().then(
            (rows) => rows.map((r) => {
                  'semesterId': r.semesterId, 'name': r.name,
                  'className': r.className, 'teacher': r.teacher,
                  'classroom': r.classroom, 'weekday': r.weekday,
                  'startMinutes': r.startMinutes, 'endMinutes': r.endMinutes,
                  'weekType': r.weekType, 'weeks': r.weeks,
                  'reminderEnabled': r.reminderEnabled,
                  'reminderMinutesOverride': r.reminderMinutesOverride,
                }).toList(),
          ),
      // Occurrence / LessonMaterial / Reminder 等实例表随课程规则重建，
// 备份时只存规则与模板，恢复后按学期重新展开，避免实例与规则不一致。
      'materialTemplates': await db.select(db.materialTemplates).get().then(
            (rows) => rows.map((r) => {
                  'courseId': r.courseId, 'name': r.name,
                  'category': r.category, 'note': r.note,
                }).toList(),
          ),
    };
    return jsonEncode(data);
  }

  Map<String, dynamic> _profile(TeacherProfile r) => {
        'name': r.name,
        'defaultReminderMinutes': r.defaultReminderMinutes,
        'dailySummaryEnabled': r.dailySummaryEnabled,
        'dailySummaryTime': r.dailySummaryTime,
        'soundEnabled': r.soundEnabled,
        'vibrationEnabled': r.vibrationEnabled,
      };

  /// 校验备份文件：返回 null 表示通过，否则返回拒绝原因。
  static String? validateBackup(String jsonText) {
    late Map<String, dynamic> data;
    try {
      data = jsonDecode(jsonText) as Map<String, dynamic>;
    } catch (_) {
      return '不是有效的 JSON 文件。';
    }
    if (data['kind'] != backupKind) return '不是教师助手导出的备份文件。';
    if (data['version'] != backupVersion) {
      return '备份版本不受支持（version=${data['version']}，本应用只认 version=$backupVersion）。';
    }
    for (final key in ['semesters', 'courses', 'materialTemplates']) {
      if (data[key] is! List) return '备份缺少 $key 一项，文件可能损坏。';
    }
    return null;
  }
}
