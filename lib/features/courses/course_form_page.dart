// 添加 / 编辑课程表单（第一阶段核心录入页）
// 字段：课程名称、班级、教室、任课教师、星期、开始/结束时间、
// 单双周（每周/单周/双周/指定周数）、默认教材材料（逗号或换行分隔）。
// 时间用 TimePicker 选，不手输，避免 "九点" 这类解析失败；
// 若以后从 OCR/Excel 进来，解析失败的字段进核对页标“待确认”，不猜。
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/schedule_logic.dart';
import '../../data/course_service.dart';
import '../../data/database_provider.dart';
import '../../reminder/reminder_service.dart';

class CourseFormPage extends ConsumerStatefulWidget {
  const CourseFormPage({super.key, this.courseId});
  final int? courseId; // null = 新增，有值 = 编辑（编辑后重展开实例）

  @override
  ConsumerState<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends ConsumerState<CourseFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _className = TextEditingController();
  final _teacher = TextEditingController();
  final _classroom = TextEditingController();
  final _weeks = TextEditingController();
  final _materials = TextEditingController();
  int _weekday = 1;
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 9, minute: 40);
  String _weekType = 'all';
  bool _saving = false;

  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_toMinutes(_end) <= _toMinutes(_start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('结束时间必须晚于开始时间')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      // 第一阶段：若无学期，先用当前学期占位——设置页建学期后，
      // 这里改为下拉选学期。无学期时明确报错，不静默建一条假学期。
      final semesters = await db.select(db.semesters).get();
      if (semesters.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('请先在设置里添加学期（开始日期与第一周日期）')),
        );
        return;
      }
      final semester = semesters.firstWhere(
        (s) => s.isCurrent,
        orElse: () => semesters.first,
      );
      final service = CourseService(db);
      final materials = _materials.text
          .split(RegExp(r'[,，\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      int courseId;
      if (widget.courseId == null) {
        courseId = await service.addCourseAndExpand(
          semesterId: semester.id,
          name: _name.text.trim(),
          className: _className.text.trim(),
          teacher: _teacher.text.trim(),
          classroom: _classroom.text.trim(),
          weekday: _weekday,
          startMinutes: _toMinutes(_start),
          endMinutes: _toMinutes(_end),
          weekType: _weekType,
          weeks: _weeks.text.trim(),
          defaultMaterials: materials,
        );
      } else {
        // 编辑：先删旧规则重建（实例随之重展开；已调课/停课的实例保留）。
        // 简化处理：删除后按新值新增，id 会变——Phase 1.1 改为原位更新。
        await service.deleteCourse(widget.courseId!);
        courseId = await service.addCourseAndExpand(
          semesterId: semester.id,
          name: _name.text.trim(),
          className: _className.text.trim(),
          teacher: _teacher.text.trim(),
          classroom: _classroom.text.trim(),
          weekday: _weekday,
          startMinutes: _toMinutes(_start),
          endMinutes: _toMinutes(_end),
          weekType: _weekType,
          weeks: _weeks.text.trim(),
          defaultMaterials: materials,
        );
      }
      // v1.0.1 修复：保存后立即重排提醒。之前只在应用启动时重排，
      // 运行中新增/编辑的课不会安排闹钟（2026-12-02 真机测试：20:40 应响未响）。
      try {
        await ReminderService(db).rescheduleAll();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('课程已保存，但提醒安排失败，重新打开应用后会自动补排')),
          );
        }
      }
      // v1.0.2：若今天这节课提醒时间已过（课还没上），别静默跳过——
      // 明确告诉用户这次不会提醒，并给“现在提醒我”补救（第二次真机测试的教训）。
      if (mounted) {
        final now = DateTime.now();
        final profiles = await db.select(db.teacherProfiles).get();
        final lead = profiles.isEmpty ? 60 : profiles.first.defaultReminderMinutes;
        final nowMinutes = now.hour * 60 + now.minute;
        final todayOcc = await (db.select(db.courseOccurrences)
              ..where((o) =>
                  o.courseId.equals(courseId) &
                  o.date.equals(DateTime(now.year, now.month, now.day))))
            .get();
        final missed = todayOcc
            .where((o) =>
                o.startMinutes > nowMinutes &&
                o.startMinutes - lead <= nowMinutes)
            .toList();
        if (missed.isNotEmpty) {
          // lint 要求：跨 async 空隙用 context 前必须先验 mounted。
          if (!mounted) return;
          final wantNow = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('提醒时间已过'),
              content: Text(
                  '今天这节课 ${minutesToTime(missed.first.startMinutes)} 上课，提前 $lead 分钟的提醒时间已经过了，这次不会自动提醒。要现在马上提醒一次吗？'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('不用了'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('现在提醒我'),
                ),
              ],
            ),
          );
          if (wantNow == true) {
            try {
              await ReminderService(db).scheduleImmediate(missed.first.id);
            } catch (_) {}
          }
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.courseId == null ? '添加课程' : '编辑课程')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: '课程名称 *'),
              validator: (v) => (v == null || v.trim().isEmpty) ? '请填写课程名称' : null,
            ),
            TextFormField(
              controller: _className,
              decoration: const InputDecoration(labelText: '班级（如 三年级（2）班）'),
            ),
            TextFormField(
              controller: _teacher,
              decoration: const InputDecoration(labelText: '任课教师'),
            ),
            TextFormField(
              controller: _classroom,
              decoration: const InputDecoration(labelText: '教室（如 教学楼302）'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _weekday,
              decoration: const InputDecoration(labelText: '星期'),
              items: List.generate(7, (i) => DropdownMenuItem(
                    value: i + 1,
                    child: Text(weekdayNames[i + 1]),
                  )),
              onChanged: (v) => setState(() => _weekday = v ?? 1),
            ),
            ListTile(
              title: Text('开始时间 ${_start.format(context)}'),
              trailing: const Icon(Icons.schedule),
              onTap: () => _pickTime(true),
            ),
            ListTile(
              title: Text('结束时间 ${_end.format(context)}'),
              trailing: const Icon(Icons.schedule),
              onTap: () => _pickTime(false),
            ),
            DropdownButtonFormField<String>(
              value: _weekType,
              decoration: const InputDecoration(labelText: '单双周'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('每周')),
                DropdownMenuItem(value: 'odd', child: Text('单周')),
                DropdownMenuItem(value: 'even', child: Text('双周')),
                DropdownMenuItem(value: 'custom', child: Text('指定周数')),
              ],
              onChanged: (v) => setState(() => _weekType = v ?? 'all'),
            ),
            if (_weekType == 'custom')
              TextFormField(
                controller: _weeks,
                decoration: const InputDecoration(
                  labelText: '指定周数（如 1-16 或 1,3,5-8）',
                ),
              ),
            TextFormField(
              controller: _materials,
              decoration: const InputDecoration(
                labelText: '默认教材材料（逗号分隔）',
                hintText: '数学课本，数学练习册，教案',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ],
        ),
      ),
    );
  }
}
