// 学期设置：开始日期、结束日期、总周数、第一周周一日期。
// 周数按真实日期算：weekNumberOf(日期, 第一周周一)，不是按星期循环。
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';

class SemesterFormPage extends ConsumerStatefulWidget {
  const SemesterFormPage({super.key});

  @override
  ConsumerState<SemesterFormPage> createState() => _SemesterFormPageState();
}

class _SemesterFormPageState extends ConsumerState<SemesterFormPage> {
  final _name = TextEditingController(text: '2026-2027 学年第一学期');
  DateTime _start = DateTime(2026, 9, 7);
  DateTime _end = DateTime(2027, 1, 15);
  DateTime _firstMonday = DateTime(2026, 9, 7);
  int _totalWeeks = 18;

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
      );

  String _fmt(DateTime d) => '${d.year}年${d.month}月${d.day}日';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('学期设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: '学期名称'),
          ),
          ListTile(
            title: Text('开始日期 ${_fmt(_start)}'),
            onTap: () async {
              final v = await _pick(_start);
              if (v != null) setState(() => _start = v);
            },
          ),
          ListTile(
            title: Text('结束日期 ${_fmt(_end)}'),
            onTap: () async {
              final v = await _pick(_end);
              if (v != null) setState(() => _end = v);
            },
          ),
          ListTile(
            title: Text('第一周周一 ${_fmt(_firstMonday)}'),
            subtitle: const Text('周数从这一天开始算'),
            onTap: () async {
              final v = await _pick(_firstMonday);
              if (v != null) setState(() => _firstMonday = v);
            },
          ),
          ListTile(
            title: Text('总周数 $_totalWeeks 周'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: () => setState(
                      () => _totalWeeks = (_totalWeeks - 1).clamp(1, 30)),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: () => setState(
                      () => _totalWeeks = (_totalWeeks + 1).clamp(1, 30)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              final db = ref.read(databaseProvider);
              // 新学期设为当前学期，旧学期取消当前标记（一次只有一个当前学期）。
              await (db.update(db.semesters)
                    ..where((s) => s.isCurrent.equals(true)))
                  .write(const SemestersCompanion(isCurrent: Value(false)));
              await db.into(db.semesters).insert(
                    SemestersCompanion.insert(
                      name: _name.text.trim(),
                      startDate: _start,
                      endDate: _end,
                      firstWeekMonday: _firstMonday,
                      totalWeeks: _totalWeeks,
                      isCurrent: const Value(true),
                    ),
                  );
              if (context.mounted) Navigator.of(context).pop(true);
            },
            child: const Text('保存学期'),
          ),
        ],
      ),
    );
  }
}
