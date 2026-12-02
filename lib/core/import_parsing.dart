// 第二阶段 — 导入解析（纯 Dart，可单元测试，不依赖 OCR/Excel 库）
// 设计原则（用户钉死）：识别不清楚的标“待确认”，不擅自猜测、不直接写入正式课表。
// 每一行解析结果都带 confidence 与 needsReview 原因，核对页逐行展示。

/// 一行候选课程（OCR 或 Excel/CSV 解析后，未入库前都长这样）
class CandidateCourse {
  CandidateCourse({
    required this.name,
    required this.className,
    required this.classroom,
    required this.teacher,
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
    required this.weekType,
    required this.weeks,
    required this.materials,
    required this.confidence,
    required this.reviewReasons,
  });

  final String name;
  final String className;
  final String classroom;
  final String teacher;
  final int? weekday; // 1-7，null = 未识别
  final int? startMinutes;
  final int? endMinutes;
  final String weekType; // all / odd / even / custom
  final String weeks;
  final List<String> materials;
  final double confidence; // 0-1
  final List<String> reviewReasons; // 为空 = 可直接确认；非空 = 待确认

  bool get needsReview => reviewReasons.isNotEmpty || weekday == null ||
      startMinutes == null || endMinutes == null || name.trim().isEmpty;

  /// 与已有课程是否重复：同名 + 同星期 + 同开始时间即算重复（导入前检测用）
  String get dedupKey =>
      '${name.trim()}|${weekday ?? ''}|${startMinutes ?? ''}';
}

const _weekdayWords = {
  '周一': 1, '星期一': 1, '一': 1,
  '周二': 2, '星期二': 2, '二': 2,
  '周三': 3, '星期三': 3, '三': 3,
  '周四': 4, '星期四': 4, '四': 4,
  '周五': 5, '星期五': 5, '五': 5,
  '周六': 6, '星期六': 6, '六': 6,
  '周日': 7, '星期日': 7, '周天': 7, '日': 7,
};

int? parseWeekday(String s) {
  final t = s.trim();
  for (final e in _weekdayWords.entries) {
    if (t.contains(e.key)) return e.value;
  }
  return null;
}

/// 解析 "09:00-09:40" / "09:00—09:40" / "9:00~9:40"，失败返回 null
(int, int)? parseTimeRange(String s) {
  final m = RegExp(r'(\d{1,2})[:：](\d{2})\s*[—\-~～至到]\s*(\d{1,2})[:：](\d{2})')
      .firstMatch(s);
  if (m == null) return null;
  final a = int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  final b = int.parse(m.group(3)!) * 60 + int.parse(m.group(4)!);
  if (a < 0 || a > 1439 || b < 0 || b > 1439 || b <= a) return null;
  return (a, b);
}

String detectWeekType(String s) {
  if (s.contains('单周')) return 'odd';
  if (s.contains('双周')) return 'even';
  final m = RegExp(r'(\d+)\s*[-~]\s*(\d+)\s*周').firstMatch(s);
  if (m != null) return 'custom';
  return 'all';
}

String extractWeeks(String s) {
  final m = RegExp(r'(\d+\s*[-~]\s*\d+|\d+(?:\s*[,，、]\s*\d+)+)\s*周')
      .firstMatch(s);
  return m?.group(1)?.replaceAll('，', ',').replaceAll('、', ',') ?? '';
}

/// 把 OCR 整段文本按行解析：每行尽量抽出课程名、星期、时间、教室、班级。
/// 抽不出的字段留 null 并记 reviewReasons，绝不编一个填上去。
List<CandidateCourse> parseOcrText(String text) {
  final out = <CandidateCourse>[];
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final weekday = parseWeekday(line);
    final range = parseTimeRange(line);
    // 教室：如 302、教学楼302、3-201 这类
    final roomMatch =
        RegExp(r'(教学楼|实验楼|综合楼)?\s*\d{1,2}[-]?\d{2,3}').firstMatch(line);
    // 课程名：去掉时间、星期、教室、单双周后的剩余文字，取最长一段
    var name = line;
    name = name.replaceAll(RegExp(r'\d{1,2}[:：]\d{2}\s*[—\-~～至到]\s*\d{1,2}[:：]\d{2}'), '');
    name = name.replaceAll(RegExp(r'周[一二三四五六日]|星期[一二三四五六日天]'), '');
    name = name.replaceAll(RegExp(r'(教学楼|实验楼|综合楼)?\s*\d{1,2}[-]?\d{2,3}'), '');
    name = name.replaceAll(RegExp(r'单周|双周|\d+\s*[-~]\s*\d+\s*周'), '');
    name = name.replaceAll(RegExp(r'[，,、\s]+'), ' ').trim();

    final reasons = <String>[];
    if (name.isEmpty) reasons.add('课程名称未识别');
    if (weekday == null) reasons.add('星期未识别');
    if (range == null) reasons.add('上课时间未识别');
    if (roomMatch == null) reasons.add('教室未识别');

    out.add(CandidateCourse(
      name: name,
      className: '',
      classroom: roomMatch?.group(0)?.trim() ?? '',
      teacher: '',
      weekday: weekday,
      startMinutes: range?.$1,
      endMinutes: range?.$2,
      weekType: detectWeekType(line),
      weeks: extractWeeks(line),
      materials: const [],
      confidence: reasons.isEmpty ? 0.9 : 0.5,
      reviewReasons: reasons,
    ));
  }
  return out;
}

/// CSV/Excel 行解析：表头见 assets/templates/schedule_template.csv。
/// 字段缺失同样标待确认；时间解析失败不猜。
CandidateCourse parseTableRow(Map<String, String> row) {
  String get(String k) => (row[k] ?? '').trim();
  final reasons = <String>[];
  final name = get('课程名称');
  if (name.isEmpty) reasons.add('课程名称为空');
  final weekday = parseWeekday(get('星期'));
  if (weekday == null) reasons.add('星期无法识别：${get('星期')}');
  final start = _parseSingleTime(get('开始时间'));
  final end = _parseSingleTime(get('结束时间'));
  if (start == null) reasons.add('开始时间无法识别：${get('开始时间')}');
  if (end == null) reasons.add('结束时间无法识别：${get('结束时间')}');
  if (start != null && end != null && end <= start) {
    reasons.add('结束时间不晚于开始时间');
  }
  final weekRaw = get('单双周');
  return CandidateCourse(
    name: name,
    className: get('班级'),
    classroom: get('教室'),
    teacher: get('任课教师'),
    weekday: weekday,
    startMinutes: start,
    endMinutes: end,
    weekType: weekRaw.contains('单') ? 'odd' : weekRaw.contains('双') ? 'even' : weekRaw.contains('指定') ? 'custom' : 'all',
    weeks: get('周数'),
    materials: get('教材材料')
        .split(RegExp(r'[；;,\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(),
    confidence: reasons.isEmpty ? 0.95 : 0.5,
    reviewReasons: reasons,
  );
}

int? _parseSingleTime(String s) {
  final m = RegExp(r'^(\d{1,2})[:：](\d{2})$').firstMatch(s.trim());
  if (m == null) return null;
  final v = int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  return (v >= 0 && v < 1440) ? v : null;
}

/// 重复检测：候选与已有课程 dedupKey 相同即重复；同文件内重复也检出。
List<CandidateCourse> findDuplicates(
    List<CandidateCourse> candidates, Set<String> existingKeys) {
  final seen = <String>{};
  final dups = <CandidateCourse>[];
  for (final c in candidates) {
    if (existingKeys.contains(c.dedupKey) || !seen.add(c.dedupKey)) {
      dups.add(c);
    }
  }
  return dups;
}
