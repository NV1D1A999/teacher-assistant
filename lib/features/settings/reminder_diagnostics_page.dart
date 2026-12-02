// v1.0.2 — 提醒诊断页：两次真机测试“没有提醒”都是黑盒排错，
// 这一页把三件事摊开给用户看：精确闹钟是否可用、已安排的提醒、今天有没有课。
// 若“已安排的提醒”为空，先看“今天的课”：没有实例就是学期日期没覆盖今天；
// 有实例但提醒时间已过，就是建课太晚，提醒时间已过（保存时会弹提示）。
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/app_database.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';

class ReminderDiagnosticsPage extends ConsumerStatefulWidget {
  const ReminderDiagnosticsPage({super.key});

  @override
  ConsumerState<ReminderDiagnosticsPage> createState() =>
      _ReminderDiagnosticsPageState();
}

class _Row {
  _Row(this.at, this.label);
  final DateTime at;
  final String label;
}

class _TodayRow {
  _TodayRow(this.name, this.startMinutes, this.remindAt, this.remindPassed);
  final String name;
  final int startMinutes;
  final DateTime remindAt;
  final bool remindPassed;
}

class _ReminderDiagnosticsPageState
    extends ConsumerState<ReminderDiagnosticsPage> {
  static const _channel = MethodChannel('teacher_assistant/alarm');
  bool? _canExact;
  List<_Row> _upcoming = [];
  List<_TodayRow> _today = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  String _fmt(DateTime t) =>
      '${t.month}月${t.day}日 ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final db = ref.read(databaseProvider);
    bool? can;
    try {
      can = await _channel.invokeMethod<bool>('canScheduleExactAlarms');
    } catch (_) {
      can = null;
    }
    final now = DateTime.now();
    final rems = await (db.select(db.reminders)
          ..where((r) =>
              (r.status.equals('scheduled') |
                      r.status.equals('immediate')) &
                  r.scheduledAt.isBiggerThanValue(now))
          ..orderBy([(r) => OrderingTerm.asc(r.scheduledAt)])
          ..limit(5))
        .get();
    final rows = <_Row>[];
    for (final r in rems) {
      var label = r.type == 'daily_summary' ? '明日汇总' : '上课提醒';
      if (r.occurrenceId != null) {
        final o = await (db.select(db.courseOccurrences)
              ..where((x) => x.id.equals(r.occurrenceId!)))
            .getSingleOrNull();
        if (o != null) {
          final c = await (db.select(db.courses)
                ..where((x) => x.id.equals(o.courseId)))
              .getSingleOrNull();
          if (c != null) label = '${c.name} ${c.className}';
        }
      }
      rows.add(_Row(r.scheduledAt, label));
    }
    final today = <_TodayRow>[];
    final occs = await CourseService(db).occurrencesOn(now);
    final profiles = await db.select(db.teacherProfiles).get();
    final lead = profiles.isEmpty ? 60 : profiles.first.defaultReminderMinutes;
    for (final o in occs) {
      final c = await (db.select(db.courses)
            ..where((x) => x.id.equals(o.courseId)))
          .getSingleOrNull();
      final remindAt = DateTime(now.year, now.month, now.day).add(
          Duration(minutes: o.startMinutes - (c?.reminderMinutesOverride ?? lead)));
      today.add(_TodayRow(
          c?.name ?? '未知课程', o.startMinutes, remindAt, remindAt.isBefore(now)));
    }
    if (mounted) {
      setState(() {
        _canExact = can;
        _upcoming = rows;
        _today = today;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('提醒诊断'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    title: const Text('精确闹钟'),
                    subtitle: Text(_canExact == null
                        ? '未知（原生通道异常）'
                        : _canExact!
                            ? '可用（系统已授予）'
                            : '不可用（将用 15 分钟窗口闹钟兜底，可能晚几分钟）'),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('已安排的提醒（未来 5 条）',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                if (_upcoming.isEmpty)
                  const Card(
                    child: ListTile(
                      title: Text('当前没有已安排的提醒'),
                      subtitle: Text('可能今天没课、提醒时间已过，或学期日期没覆盖今天'),
                    ),
                  )
                else
                  for (final r in _upcoming)
                    Card(
                      child: ListTile(
                        title: Text(r.label),
                        subtitle: Text('提醒时间：${_fmt(r.at)}'),
                      ),
                    ),
                const SizedBox(height: 12),
                const Text('今天的课',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                if (_today.isEmpty)
                  const Card(
                    child: ListTile(
                      title: Text('今天没有课程实例'),
                      subtitle: Text('检查学期开始日期与第一周日期是否覆盖今天'),
                    ),
                  )
                else
                  for (final t in _today)
                    Card(
                      child: ListTile(
                        title: Text(t.name),
                        subtitle: Text(
                            '上课 ${minutesToTime(t.startMinutes)}，提醒 ${_fmt(t.remindAt)}${t.remindPassed ? '（已过）' : ''}'),
                      ),
                    ),
              ],
            ),
    );
  }
}
