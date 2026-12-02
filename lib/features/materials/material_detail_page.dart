// 某一天某一节的材料清单页：勾选已准备 / 加材料 / 删材料 / 改备注。
// 这里改的只是这一天的清单，不会动模板，也不会动同一门课其他天。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import '../../data/material_service.dart';

class MaterialDetailPage extends ConsumerStatefulWidget {
  const MaterialDetailPage({
    super.key,
    required this.occurrenceId,
    required this.courseId,
    required this.date,
    required this.courseName,
  });
  final int occurrenceId;
  final int courseId;
  final DateTime date;
  final String courseName;

  @override
  ConsumerState<MaterialDetailPage> createState() => _MaterialDetailPageState();
}

class _MaterialDetailPageState extends ConsumerState<MaterialDetailPage> {
  final _name = TextEditingController();
  String _category = '其他';

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final service = MaterialService(db);
    final dateStr = '${widget.date.month}月${widget.date.day}日';
    return Scaffold(
      appBar: AppBar(title: Text('${widget.courseName} · $dateStr')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder(
              stream: service.watchMaterialsForOccurrence(widget.occurrenceId),
              builder: (context, snapshot) {
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return const Center(
                    child: Text('这节课还没有材料，在下方添加。'),
                  );
                }
                final prepared = items.where((m) => m.isPrepared).length;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text('已准备 $prepared / ${items.length}，未完成 ${items.length - prepared}'),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final m = items[i];
                          return CheckboxListTile(
                            value: m.isPrepared,
                            title: Text(m.name),
                            subtitle: Text(
                              '${m.category}${m.note.isNotEmpty ? ' · ${m.note}' : ''}',
                            ),
                            secondary: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => service.deleteMaterial(m.id),
                            ),
                            onChanged: (v) =>
                                service.setPrepared(m.id, v ?? false),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: '加一份材料（只影响这一天）',
                      hintText: '如 测试卷',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _category,
                  items: MaterialService.categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _category = v ?? '其他'),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle),
                  onPressed: () async {
                    if (_name.text.trim().isEmpty) return;
                    await service.addMaterialToOccurrence(
                      occurrenceId: widget.occurrenceId,
                      courseId: widget.courseId,
                      date: widget.date,
                      name: _name.text.trim(),
                      category: _category,
                    );
                    _name.clear();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
