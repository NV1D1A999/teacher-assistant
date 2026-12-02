// 第二阶段单元测试：OCR 行解析 / 表格行解析 / 重复检测
import 'package:flutter_test/flutter_test.dart';
import 'package:teacher_assistant/core/import_parsing.dart';

void main() {
  test('parseTimeRange：中文破折号与波浪号都能解析', () {
    expect(parseTimeRange('09:00—09:40'), (540, 580));
    expect(parseTimeRange('9:00~9:40'), (540, 580));
    expect(parseTimeRange('九点到九点四十'), null);
  });

  test('parseOcrText：缺字段标待确认，不编数据', () {
    final rows = parseOcrText('三年级数学 周一 09:00—09:40 教学楼302\n语文 09:00—09:40');
    expect(rows.length, 2);
    expect(rows[0].needsReview, false);
    expect(rows[0].name, contains('三年级数学'));
    expect(rows[1].needsReview, true);
    expect(rows[1].reviewReasons, contains('星期未识别'));
    expect(rows[1].weekday, null);
  });

  test('parseTableRow：时间解析失败标待确认', () {
    final c = parseTableRow({
      '课程名称': '数学', '班级': '三年级（2）班', '星期': '周一',
      '开始时间': '九点', '结束时间': '09:40', '教室': '302',
      '任课教师': '', '单双周': '每周', '周数': '', '教材材料': '课本',
    });
    expect(c.needsReview, true);
    expect(c.startMinutes, null);
  });

  test('findDuplicates：同名同星期同时间算重复', () {
    final a = parseTableRow({
      '课程名称': '数学', '班级': '', '星期': '周一',
      '开始时间': '09:00', '结束时间': '09:40', '教室': '',
      '任课教师': '', '单双周': '每周', '周数': '', '教材材料': '',
    });
    expect(findDuplicates([a, a], {}).length, 1);
    expect(findDuplicates([a], {a.dedupKey}).length, 1);
  });
}
