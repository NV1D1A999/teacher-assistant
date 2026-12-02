// 按课程的材料模板页：给一门课设默认清单。
// 如 三年级数学默认带 数学课本、数学练习册、教案。
// 改模板只影响以后新生成的每天实例，不改已经生成的某一天（那天的清单已独立）。
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import '../../data/material_service.dart';

class MaterialTemplatesPage extends ConsumerStatefulWidget {
  const MaterialTemplatesPage({super.key, required this.courseId, required this.courseName});
  final int courseId;
  final String courseName;

  @override
  ConsumerState<MaterialTemplatesPage> createState() => _MaterialTemplatesPageState();
}

class _MaterialTemplatesPageState extends ConsumerState<MaterialTemplatesPage> {
  final _name = TextEditingController();
  String _category = '课本';

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final service = MaterialService(db);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.courseName} · 默认材料')),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder(
              future: service.templatesForCourse(widget.courseId),
              builder: (context, snapshot) {
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return const Center(child: Text('还没有默认材料，在下方添加。'));
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final t = items[i];
                    return ListTile(
                      title: Text(t.name),
                      subtitle: Text(t.category),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await service.deleteTemplate(t.id);
                          setState(() {});
                        },
                      ),
                    );
                  },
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
                    decoration: const InputDecoration(labelText: '默认材料名称'),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _category,
                  items: MaterialService.categories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _category = v ?? '课本'),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle),
                  onPressed: () async {
                    if (_name.text.trim().isEmpty) return;
                    await service.addTemplate(
                      courseId: widget.courseId,
                      name: _name.text.trim(),
                      category: _category,
                    );
                    _name.clear();
                    setState(() {});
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
