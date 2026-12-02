// 第一阶段单元测试：学期周数 / 单双周 / 指定周数 / 时间解析
// 跑：flutter test（云端 Actions 也会跑）
import 'package:flutter_test/flutter_test.dart';
import 'package:teacher_assistant/core/schedule_logic.dart';

void main() {
  test('weekNumberOf：第一周周一是第 1 周，下周一是第 2 周', () {
    final firstMonday = DateTime(2026, 9, 7); // 假设 2026-09-07 是第一周周一
    expect(weekNumberOf(DateTime(2026, 9, 7), firstMonday), 1);
    expect(weekNumberOf(DateTime(2026, 9, 13), firstMonday), 1);
    expect(weekNumberOf(DateTime(2026, 9, 14), firstMonday), 2);
    expect(weekNumberOf(DateTime(2026, 9, 6), firstMonday), 0);
  });

  test('courseAppliesInWeek：单周只在奇数周，双周只在偶数周', () {
    expect(courseAppliesInWeek(weekType: 'odd', weeks: '', weekNumber: 1), true);
    expect(courseAppliesInWeek(weekType: 'odd', weeks: '', weekNumber: 2), false);
    expect(courseAppliesInWeek(weekType: 'even', weeks: '', weekNumber: 2), true);
    expect(courseAppliesInWeek(weekType: 'even', weeks: '', weekNumber: 3), false);
  });

  test('parseWeeks：1-16 与 1,3,5-8', () {
    expect(parseWeeks('1-16').length, 16);
    expect(parseWeeks('1,3,5-8'), {1, 3, 5, 6, 7, 8});
    expect(courseAppliesInWeek(weekType: 'custom', weeks: '1-16', weekNumber: 17), false);
  });

  test('timeToMinutes：解析失败返回 null，不猜', () {
    expect(timeToMinutes('09:00'), 540);
    expect(timeToMinutes('9:40'), 580);
    expect(timeToMinutes('九点'), null);
    expect(timeToMinutes('25:00'), null);
    expect(minutesToTime(540), '09:00');
  });
}
