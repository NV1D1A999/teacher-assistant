// 第二阶段 — 导入核对页（OCR 与 Excel 共用，最高优先级要求）
// 规则：
//  1. 每一行都可改：课程名、星期、开始/结束时间、教室、班级、单双周。
//  2. 待确认的行红色标记原因（时间未识别、星期未识别、教室未识别…），
//     不改好不许入库，不擅自猜测填进去。
//  3. 重复行标“与已有课程重复”，默认不勾选导入，用户可手动取消勾选。
//  4. 点“确认导入”才调 CourseService 逐条入库并展开实例，同时记 ImportHistory。
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/import_parsing.dart';
import '../../core/schedule_logic.dart';
import '../../data/app_database.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';
import '../../reminder/reminder_service.dart';

class ImportReviewPage extends ConsumerStatefulWidget {
  const ImportReviewPage({super.key, required this.candidates, required this.sourceType, required this.fileName});
  final List<CandidateCourse> candidates;
  final String sourceType; // ocr / excel / csv
  final String fileName;

  @override
  ConsumerState<ImportReviewPage> createState() => _ImportReviewPageState();
}

class _ImportReviewPageState extends ConsumerState<ImportReviewPage> {
  late List<CandidateCourse> _rows;
  late List<bool> _selected;
  late List<bool> _isDuplicate;

  @override
  void initState() {
    super.initState();
    _rows = List.of(widget.candidates);
    _selected = List.filled(_rows.length, true);
    _isDuplicate = List.filled(_rows.length, false);
    _checkDuplicates();
  }

  Future<void> _checkDuplicates() async {
    final db = ref.read(databaseProvider);
    final existing = await db.select(db.courses).get();
    final keys = existing
        .map((c) => '${c.name.trim()}|${c.weekday}|${c.startMinutes}')
        .toSet();
    final dups = findDuplicates(_rows, keys);
    setState(() {
      for (var i = 0; i < _rows.length; i++) {
        _isDuplicate[i] = dups.contains(_rows[i]);
        if (_isDuplicate[i]) _selected[i] = false;
      }
    });
  }

  Future<void> _confirmImport() async {
    final db = ref.read(databaseProvider);
    final semesters = await db.select(db.semesters).get();
    if (!mounted) return;
    if (semesters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在设置里添加学期')),
      );
      return;
    }
    final semester = semesters.firstWhere((s) => s.isCurrent, orElse: () => semesters.first);
    final service = CourseService(db);
    var ok = 0;
    var skipped = 0;
    for (var i = 0; i < _rows.length; i++) {
      if (!_selected[i]) { skipped++; continue; }
      final c = _rows[i];
      if (c.needsReview || c.weekday == null || c.startMinutes == null || c.endMinutes == null) {
        skipped++;
        continue;
      }
      await service.addCourseAndExpand(
        semesterId: semester.id,
        name: c.name,
        className: c.className,
        teacher: c.teacher,
        classroom: c.classroom,
        weekday: c.weekday!,
        startMinutes: c.startMinutes!,
        endMinutes: c.endMinutes!,
        weekType: c.weekType,
        weeks: c.weeks,
        defaultMaterials: c.materials,
      );
      ok++;
    }
    // v1.0.1：导入后立即重排提醒，否则导入的课要等下次启动才有闹钟。
    var rescheduleFailed = false;
    if (ok > 0) {
      try {
        await ReminderService(db).rescheduleAll();
      } catch (_) {
        rescheduleFailed = true;
      }
    }
    await db.into(db.importHistories).insert(
          ImportHistoriesCompanion.insert(
            sourceType: widget.sourceType,
            fileName: Value(widget.fileName),
            totalRows: Value(_rows.length),
            successRows: Value(ok),
            duplicateRows: Value(skipped),
          ),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
        content: Text(rescheduleFailed
            ? '导入完成：成功 $ok 条，跳过 $skipped 条；但提醒安排失败，重新打开应用后会自动补排'
            : '导入完成：成功 $ok 条，跳过 $skipped 条'),
      ),
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _rows.where((r) => r.needsReview).length;
    return Scaffold(
      appBar: AppBar(title: const Text('导入核对')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '共 ${_rows.length} 条，待确认 $pending 条。待确认的行必须改好才能导入，重复行默认不导入。',
              style: const TextStyle(color: Colors.red),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _rows.length,
              itemBuilder: (context, i) {
                final c = _rows[i];
                return Card(
                  color: c.needsReview ? Colors.red.shade50 : null,
                  child: CheckboxListTile(
                    value: _selected[i],
                    onChanged: (v) => setState(() => _selected[i] = v ?? false),
                    title: Text(c.name.isEmpty ? '（课程名未识别）' : c.name),
                    subtitle: Text(
                      '${c.weekday == null ? '星期？' : weekdayNames[c.weekday!]} '
                      '${c.startMinutes == null ? '??:??' : minutesToTime(c.startMinutes!)}—'
                      '${c.endMinutes == null ? '??:??' : minutesToTime(c.endMinutes!)}'
                      '${c.classroom.isNotEmpty ? ' · ${c.classroom}' : ''}'
                      '${_isDuplicate[i] ? '\n与已有课程重复' : ''}'
                      '${c.reviewReasons.isNotEmpty ? '\n待确认：${c.reviewReasons.join('；')}' : ''}',
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _confirmImport,
              child: const Text('确认导入'),
            ),
          ),
        ],
      ),
    );
  }
}
