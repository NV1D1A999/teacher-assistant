// 第二阶段 — Excel/CSV 导入导出
// 导入：XLSX（excel 包）/ CSV（csv 包）；XLS（老格式）暂不支持直接解析，
// 遇到 .xls 明确提示“请在 Excel/WPS 里另存为 .xlsx 或 .csv 后再导入”，不静默失败。
// 导出：完整课表 + 教学材料清单，导出为 XLSX；模板见 assets/templates/。
// 导入前一律先算文件哈希（ImportHistory.fileHash）做重复导入检测。
import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

import '../../core/import_parsing.dart';

class ExcelService {
  static const headers = [
    '课程名称', '班级', '星期', '开始时间', '结束时间',
    '教室', '任课教师', '单双周', '周数', '教材材料',
  ];

  /// 按扩展名读表，返回候选课程（未入库，须进核对页）。
  Future<List<CandidateCourse>> readFile(File file) async {
    final name = file.path.toLowerCase();
    if (name.endsWith('.csv')) {
      final text = await file.readAsString(encoding: utf8);
      final rows = const CsvToListConverter().convert(text, eol: '\n');
      return _rowsToCandidates(rows.map((r) => r.map((e) => '$e').toList()).toList());
    }
    if (name.endsWith('.xlsx')) {
      final bytes = await file.readAsBytes();
      final excel = Excel.decodeBytes(bytes);
      final sheet = excel.tables.values.first;
      final rows = sheet.rows
          .map((r) => r.map((c) => c?.value?.toString() ?? '').toList())
          .toList();
      return _rowsToCandidates(rows);
    }
    if (name.endsWith('.xls')) {
      throw UnsupportedError('不支持 .xls 老格式：请另存为 .xlsx 或 .csv 后再导入。');
    }
    throw UnsupportedError('不支持的文件格式：仅支持 .xlsx 与 .csv。');
  }

  List<CandidateCourse> _rowsToCandidates(List<List<String>> rows) {
    if (rows.isEmpty) return [];
    final header = rows.first.map((e) => e.trim()).toList();
    final out = <CandidateCourse>[];
    for (final row in rows.skip(1)) {
      if (row.every((e) => e.trim().isEmpty)) continue;
      final map = <String, String>{};
      for (var i = 0; i < header.length && i < row.length; i++) {
        map[header[i]] = row[i];
      }
      out.add(parseTableRow(map));
    }
    return out;
  }

  /// 导出完整课表为 XLSX 字节（调用方负责保存/分享）。
  List<int> exportSchedule(List<Map<String, String>> rows) {
    final excel = Excel.createExcel();
    final sheet = excel['课表'];
    sheet.appendRow([for (final h in headers) TextCellValue(h)]);
    for (final r in rows) {
      sheet.appendRow([for (final h in headers) TextCellValue(r[h] ?? '')]);
    }
    return excel.encode()!;
  }
}
