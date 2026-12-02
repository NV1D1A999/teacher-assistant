// Teacher Assistant — 学期周数与课程实例展开逻辑（纯 Dart，可单元测试）
// 关键规则（来自用户需求）：必须按真实日期计算，不能只按星期循环。
// 周数 = 该日期所在周一 - 第一周周一，相差整周数 + 1。
// 单双周、指定周数、调课/停课都在这里判定，UI 只负责展示结果。

/// 解析 weeks 字段，如 "1-16"、"1,3,5-8"、"2,4,6" -> {1,2,3,...}
Set<int> parseWeeks(String weeks) {
  final result = <int>{};
  for (final part in weeks.split(',')) {
    final p = part.trim();
    if (p.isEmpty) continue;
    if (p.contains('-')) {
      final seg = p.split('-');
      if (seg.length != 2) continue;
      final a = int.tryParse(seg[0].trim());
      final b = int.tryParse(seg[1].trim());
      if (a == null || b == null) continue;
      for (var i = a; i <= b; i++) {
        result.add(i);
      }
    } else {
      final n = int.tryParse(p);
      if (n != null) result.add(n);
    }
  }
  return result;
}

/// 该日期是学期第几周（第一周周一 = firstWeekMonday）。
/// 返回 0 或负数表示学期开始前，> totalWeeks 表示学期结束后。
int weekNumberOf(DateTime date, DateTime firstWeekMonday) {
  final d = DateTime(date.year, date.month, date.day);
  final start = DateTime(firstWeekMonday.year, firstWeekMonday.month, firstWeekMonday.day);
  final diffDays = d.difference(start).inDays;
  if (diffDays < 0) return 0; // 学期开始前的日期不属于任何一周
  return diffDays ~/ 7 + 1;
}

/// 该课程规则在指定周数是否上课。
bool courseAppliesInWeek({
  required String weekType, // all / odd / even / custom
  required String weeks,
  required int weekNumber,
}) {
  switch (weekType) {
    case 'odd':
      return weekNumber.isOdd;
    case 'even':
      return weekNumber.isEven;
    case 'custom':
      if (weeks.trim().isEmpty) return true;
      return parseWeeks(weeks).contains(weekNumber);
    case 'all':
    default:
      return true;
  }
}

/// 分钟数 -> "09:00"
String minutesToTime(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

/// "09:00" -> 540；解析失败返回 null（导入核对页用它标“待确认”，不猜）
int? timeToMinutes(String s) {
  final m = RegExp(r'^(\d{1,2})[:：](\d{2})$').firstMatch(s.trim());
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h < 0 || h > 23 || min < 0 || min > 59) return null;
  return h * 60 + min;
}

const weekdayNames = ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'];
