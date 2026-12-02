// 第三阶段 — 教学材料系统（最有价值的功能，用户钉死）
// 核心规则：
//  1. 材料清单挂在 CourseOccurrence（具体日期）上，不是 Course 上。
//     勾了周一的课本，周三同一门课的清单不受影响。
//  2. 模板（MaterialTemplate）只管“新建实例时默认带什么”，
//     如 三年级数学默认带 课本/练习册/教案；周三那节多加一张测试卷，
//     只往那一天的 LessonMaterial 里加一行，不改模板、不改其他天。
//  3. 提醒拼通知时，读的是那一天那一节的 LessonMaterial，不是模板。
import 'package:drift/drift.dart';

import 'app_database.dart';

class MaterialService {
  MaterialService(this.db);
  final AppDatabase db;

  static const categories = ['课本', '练习册', '教案', 'PPT', '试卷', '教具', '其他'];

  /// 某一天某一节的材料清单（按 sortOrder 排）
  Future<List<LessonMaterial>> materialsForOccurrence(int occurrenceId) {
    return (db.select(db.lessonMaterials)
          ..where((m) => m.occurrenceId.equals(occurrenceId))
          ..orderBy([(m) => OrderingTerm.asc(m.sortOrder)]))
        .get();
  }

  Stream<List<LessonMaterial>> watchMaterialsForOccurrence(int occurrenceId) {
    return (db.select(db.lessonMaterials)
          ..where((m) => m.occurrenceId.equals(occurrenceId))
          ..orderBy([(m) => OrderingTerm.asc(m.sortOrder)]))
        .watch();
  }

  /// 已准备 / 未准备数量（首页与提醒共用）
  Future<(int prepared, int total)> countsForOccurrence(int occurrenceId) async {
    final items = await materialsForOccurrence(occurrenceId);
    return (items.where((m) => m.isPrepared).length, items.length);
  }

  /// 只给这一天加一份材料（不影响模板、不影响其他天）
  Future<int> addMaterialToOccurrence({
    required int occurrenceId,
    required int courseId,
    required DateTime date,
    required String name,
    String category = '其他',
    String note = '',
  }) {
    return db.into(db.lessonMaterials).insert(
          LessonMaterialsCompanion.insert(
            occurrenceId: occurrenceId,
            courseId: courseId,
            date: date,
            name: name,
            category: Value(category),
            note: Value(note),
          ),
        );
  }

  /// 勾选 / 取消勾选已准备（只改这一行）
  Future<void> setPrepared(int materialId, bool prepared) {
    return (db.update(db.lessonMaterials)..where((m) => m.id.equals(materialId)))
        .write(LessonMaterialsCompanion(isPrepared: Value(prepared)));
  }

  Future<void> deleteMaterial(int materialId) async {
    await (db.delete(db.lessonMaterials)..where((m) => m.id.equals(materialId))).go();
  }

  Future<void> updateMaterialNote(int materialId, String note) {
    return (db.update(db.lessonMaterials)..where((m) => m.id.equals(materialId)))
        .write(LessonMaterialsCompanion(note: Value(note)));
  }

  // ---- 模板（按课程）----

  Future<List<MaterialTemplate>> templatesForCourse(int courseId) {
    return (db.select(db.materialTemplates)
          ..where((t) => t.courseId.equals(courseId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<int> addTemplate({
    required int courseId,
    required String name,
    String category = '其他',
  }) {
    return db.into(db.materialTemplates).insert(
          MaterialTemplatesCompanion.insert(
            courseId: courseId,
            name: name,
            category: Value(category),
          ),
        );
  }

  Future<void> deleteTemplate(int templateId) async {
    await (db.delete(db.materialTemplates)..where((t) => t.id.equals(templateId))).go();
  }

  /// 明天全部课程需要准备的材料（每晚 20:00 汇总用）：
  /// 按 occurrence 分组返回，调用方拼通知文本。
  Future<Map<int, List<LessonMaterial>>> materialsForOccurrences(
      List<int> occurrenceIds) async {
    final out = <int, List<LessonMaterial>>{};
    for (final id in occurrenceIds) {
      out[id] = await materialsForOccurrence(id);
    }
    return out;
  }
}
